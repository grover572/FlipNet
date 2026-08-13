import Foundation
import Network

private final class TestContinuation: @unchecked Sendable {
    private let lock = NSLock()
    private var completed = false
    private let continuation: CheckedContinuation<Bool, Never>

    init(_ continuation: CheckedContinuation<Bool, Never>) {
        self.continuation = continuation
    }

    func resume(returning value: Bool) {
        lock.lock()
        guard !completed else {
            lock.unlock()
            return
        }
        completed = true
        lock.unlock()
        continuation.resume(returning: value)
    }
}

enum ProxyTestResult: Equatable {
    case testing
    case reachable(milliseconds: Int)
    case failed

    var label: String {
        switch self {
        case .testing: return "测试中"
        case .reachable(let milliseconds): return "\(milliseconds) ms"
        case .failed: return "不可用"
        }
    }
}

actor ProxyTester {
    func test(_ profile: ProxyProfile, timeout: TimeInterval = 4) async -> ProxyTestResult {
        let startedAt = ContinuousClock.now
        let reachable: Bool

        switch profile.kind {
        case .web, .socks:
            reachable = await connect(host: profile.host, port: profile.port, timeout: timeout)
        case .pac:
            reachable = await fetch(urlString: profile.pacURL, timeout: timeout)
        }

        guard reachable else { return .failed }
        let duration = ContinuousClock.now - startedAt
        let milliseconds = max(1, Int(duration.components.seconds * 1_000)
            + Int(duration.components.attoseconds / 1_000_000_000_000_000))
        return .reachable(milliseconds: milliseconds)
    }

    private func connect(host: String, port: Int, timeout: TimeInterval) async -> Bool {
        guard let endpointPort = NWEndpoint.Port(rawValue: UInt16(port)) else { return false }

        return await withCheckedContinuation { continuation in
            let connection = NWConnection(host: NWEndpoint.Host(host), port: endpointPort, using: .tcp)
            let queue = DispatchQueue(label: "app.flipnet.proxy-test.\(UUID().uuidString)")
            let completion = TestContinuation(continuation)

            let finish: @Sendable (Bool) -> Void = { value in
                connection.cancel()
                completion.resume(returning: value)
            }

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready: finish(true)
                case .failed, .cancelled: finish(false)
                default: break
                }
            }
            connection.start(queue: queue)
            queue.asyncAfter(deadline: .now() + timeout) { finish(false) }
        }
    }

    private func fetch(urlString: String, timeout: TimeInterval) async -> Bool {
        guard let url = URL(string: urlString) else { return false }
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = "HEAD"
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let response = response as? HTTPURLResponse else { return false }
            return (200..<400).contains(response.statusCode)
        } catch {
            return false
        }
    }
}
