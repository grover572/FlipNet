import Foundation

enum ProxyKind: String, Codable, CaseIterable, Identifiable {
    case web
    case socks
    case pac

    var id: String { rawValue }

    var title: String {
        switch self {
        case .web: return "HTTP / HTTPS"
        case .socks: return "SOCKS5"
        case .pac: return "PAC"
        }
    }

    var shortTitle: String {
        switch self {
        case .web: return "WEB"
        case .socks: return "SOCKS"
        case .pac: return "PAC"
        }
    }
}

struct ProxyProfile: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = "本地代理"
    var kind: ProxyKind = .web
    var host = "127.0.0.1"
    var port = 7890
    var pacURL = ""
    var bypassText = "localhost, 127.0.0.1, *.local"

    var endpoint: String {
        kind == .pac ? pacURL : "\(host):\(port)"
    }

    var bypassDomains: [String] {
        bypassText
            .split(whereSeparator: { $0 == "," || $0 == "\n" })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    func validationError() -> String? {
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "请输入配置名称"
        }

        if kind == .pac {
            guard let url = URL(string: pacURL),
                  let scheme = url.scheme?.lowercased(),
                  ["http", "https", "file"].contains(scheme) else {
                return "请输入有效的 PAC URL"
            }
        } else {
            if host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return "请输入代理主机"
            }
            if !(1...65535).contains(port) {
                return "端口必须在 1–65535 之间"
            }
        }

        return nil
    }
}

struct ProxyEndpoint: Equatable {
    var enabled = false
    var host = ""
    var port = 0
}

struct ProxySnapshot: Equatable {
    var web = ProxyEndpoint()
    var secureWeb = ProxyEndpoint()
    var socks = ProxyEndpoint()
    var pacEnabled = false
    var pacURL = ""

    var isEnabled: Bool {
        web.enabled || secureWeb.enabled || socks.enabled || pacEnabled
    }

    func matches(_ profile: ProxyProfile) -> Bool {
        switch profile.kind {
        case .web:
            return web.enabled && secureWeb.enabled
                && web.host == profile.host && secureWeb.host == profile.host
                && web.port == profile.port && secureWeb.port == profile.port
                && !socks.enabled && !pacEnabled
        case .socks:
            return socks.enabled && socks.host == profile.host && socks.port == profile.port
                && !web.enabled && !secureWeb.enabled && !pacEnabled
        case .pac:
            return pacEnabled && pacURL == profile.pacURL
                && !web.enabled && !secureWeb.enabled && !socks.enabled
        }
    }
}

struct ProfileArchive: Codable {
    let formatVersion: Int
    let exportedAt: Date
    let profiles: [ProxyProfile]

    init(profiles: [ProxyProfile]) {
        formatVersion = 1
        exportedAt = Date()
        self.profiles = profiles
    }
}
