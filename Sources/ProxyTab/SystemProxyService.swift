import Foundation
import Security
import SystemConfiguration

enum ProxyServiceError: LocalizedError {
    case commandFailed(String)

    var errorDescription: String? {
        switch self {
        case .commandFailed(let message):
            return message.isEmpty ? "系统代理命令执行失败" : message
        }
    }
}

actor SystemProxyService {
    private let executable = "/usr/sbin/networksetup"
    private var authorization: AuthorizationRef?

    deinit {
        if let authorization {
            AuthorizationFree(authorization, [])
        }
    }

    func listNetworkServices() throws -> [String] {
        let output = try run(arguments: ["-listallnetworkservices"])
        return output
            .split(separator: "\n")
            .drop(while: { $0.contains("asterisk") })
            .map(String.init)
            .filter { !$0.hasPrefix("*") && !$0.isEmpty }
    }

    func readSnapshot(service: String) throws -> ProxySnapshot {
        let web = try run(arguments: ["-getwebproxy", service])
        let secureWeb = try run(arguments: ["-getsecurewebproxy", service])
        let socks = try run(arguments: ["-getsocksfirewallproxy", service])
        let pac = try run(arguments: ["-getautoproxyurl", service])
        return ProxySnapshot(
            web: endpoint(in: web),
            secureWeb: endpoint(in: secureWeb),
            socks: endpoint(in: socks),
            pacEnabled: enabled(in: pac),
            pacURL: value(named: "URL", in: pac) ?? ""
        )
    }

    func enable(_ profile: ProxyProfile, service: String) throws {
        try updateConfiguration(serviceName: service, profile: profile)
    }

    func disable(service: String) throws {
        try updateConfiguration(serviceName: service, profile: nil)
    }

    private func enabled(in output: String) -> Bool {
        output.split(separator: "\n").contains { line in
            line.trimmingCharacters(in: .whitespacesAndNewlines)
                .caseInsensitiveCompare("Enabled: Yes") == .orderedSame
        }
    }

    private func endpoint(in output: String) -> ProxyEndpoint {
        ProxyEndpoint(
            enabled: enabled(in: output),
            host: value(named: "Server", in: output) ?? "",
            port: Int(value(named: "Port", in: output) ?? "") ?? 0
        )
    }

    private func value(named name: String, in output: String) -> String? {
        let prefix = "\(name):"
        return output
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map(String.init)
            .first(where: { $0.hasPrefix(prefix) })?
            .dropFirst(prefix.count)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    @discardableResult
    private func run(arguments: [String]) throws -> String {
        let process = Process()
        let stdout = Pipe()
        let stderr = Pipe()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = stdout
        process.standardError = stderr

        try process.run()
        process.waitUntilExit()

        let output = String(decoding: stdout.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        let error = String(decoding: stderr.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        guard process.terminationStatus == 0 else {
            throw ProxyServiceError.commandFailed(error.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return output
    }

    private func authorizationReference() throws -> AuthorizationRef {
        if let authorization { return authorization }

        var reference: AuthorizationRef?
        let status = AuthorizationCreate(nil, nil, [], &reference)
        guard status == errAuthorizationSuccess, let reference else {
            throw ProxyServiceError.commandFailed("无法创建管理员授权会话（错误码 \(status)）")
        }
        authorization = reference
        return reference
    }

    private func updateConfiguration(serviceName: String, profile: ProxyProfile?) throws {
        let auth = try authorizationReference()
        guard let preferences = SCPreferencesCreateWithAuthorization(
            nil,
            "FlipNet" as CFString,
            nil,
            auth
        ) else {
            throw systemConfigurationError("无法打开系统网络设置")
        }
        guard let services = SCNetworkServiceCopyAll(preferences) as? [SCNetworkService],
              let service = services.first(where: {
                  (SCNetworkServiceGetName($0) as String?) == serviceName
              }),
              let proxyProtocol = SCNetworkServiceCopyProtocol(service, kSCNetworkProtocolTypeProxies) else {
            throw ProxyServiceError.commandFailed("找不到网络服务“\(serviceName)”的代理设置")
        }

        var config = (SCNetworkProtocolGetConfiguration(proxyProtocol) as? [String: Any]) ?? [:]
        config[kSCPropNetProxiesHTTPEnable as String] = 0
        config[kSCPropNetProxiesHTTPSEnable as String] = 0
        config[kSCPropNetProxiesSOCKSEnable as String] = 0
        config[kSCPropNetProxiesProxyAutoConfigEnable as String] = 0

        if let profile {
            switch profile.kind {
            case .web:
                config[kSCPropNetProxiesHTTPEnable as String] = 1
                config[kSCPropNetProxiesHTTPProxy as String] = profile.host
                config[kSCPropNetProxiesHTTPPort as String] = profile.port
                config[kSCPropNetProxiesHTTPSEnable as String] = 1
                config[kSCPropNetProxiesHTTPSProxy as String] = profile.host
                config[kSCPropNetProxiesHTTPSPort as String] = profile.port
                config[kSCPropNetProxiesExceptionsList as String] = profile.bypassDomains
            case .socks:
                config[kSCPropNetProxiesSOCKSEnable as String] = 1
                config[kSCPropNetProxiesSOCKSProxy as String] = profile.host
                config[kSCPropNetProxiesSOCKSPort as String] = profile.port
                config[kSCPropNetProxiesExceptionsList as String] = profile.bypassDomains
            case .pac:
                config[kSCPropNetProxiesProxyAutoConfigEnable as String] = 1
                config[kSCPropNetProxiesProxyAutoConfigURLString as String] = profile.pacURL
            }
        }

        guard SCPreferencesLock(preferences, true) else {
            throw systemConfigurationError("无法锁定系统网络设置")
        }
        defer { SCPreferencesUnlock(preferences) }

        guard SCNetworkProtocolSetConfiguration(proxyProtocol, config as CFDictionary),
              SCPreferencesCommitChanges(preferences),
              SCPreferencesApplyChanges(preferences) else {
            throw systemConfigurationError("无法保存系统代理设置")
        }
    }

    private func systemConfigurationError(_ fallback: String) -> ProxyServiceError {
        let message = String(cString: SCErrorString(SCError()))
        return .commandFailed(message.isEmpty ? fallback : message)
    }
}
