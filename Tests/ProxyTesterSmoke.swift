import Foundation

@main
struct ProxyTesterSmoke {
    static func main() async {
        let tester = ProxyTester()
        let reachable = await tester.test(ProxyProfile(host: "127.0.0.1", port: 18765))
        let unreachable = await tester.test(ProxyProfile(host: "127.0.0.1", port: 18766), timeout: 0.3)
        print(reachable.label)
        print(unreachable.label)
        guard case .reachable = reachable, unreachable == .failed else {
            exit(1)
        }
    }
}
