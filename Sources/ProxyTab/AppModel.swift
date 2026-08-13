import AppKit
import Foundation
import ServiceManagement
import UniformTypeIdentifiers

@MainActor
final class AppModel: ObservableObject {
    @Published var profiles: [ProxyProfile]
    @Published var selectedProfileID: UUID?
    @Published var networkServices: [String] = []
    @Published var selectedService = ""
    @Published var snapshot = ProxySnapshot()
    @Published var isBusy = false
    @Published var errorMessage: String?
    @Published var editorProfile: ProxyProfile?
    @Published var isAddingProfile = false
    @Published var launchAtLoginEnabled = false
    @Published var successMessage: String?
    @Published var testResults: [UUID: ProxyTestResult] = [:]
    @Published var isTestingProfiles = false

    private let store = ProfileStore()
    private let systemService = SystemProxyService()
    private let proxyTester = ProxyTester()

    init() {
        let saved = store.loadProfiles()
        profiles = saved
        selectedProfileID = store.selectedProfileID.flatMap { id in
            saved.contains(where: { $0.id == id }) ? id : nil
        } ?? saved.first?.id
    }

    var selectedProfile: ProxyProfile? {
        profiles.first(where: { $0.id == selectedProfileID })
    }

    var statusText: String {
        if isBusy { return "正在应用…" }
        guard snapshot.isEnabled else { return "系统代理已关闭" }
        return selectedProfile.map(snapshot.matches) == true
            ? "已连接 · \(selectedProfile?.name ?? "")"
            : "已开启其他系统代理"
    }

    var selectedProfileIsActive: Bool {
        selectedProfile.map(snapshot.matches) == true
    }

    var primaryActionTitle: String {
        if selectedProfileIsActive { return "关闭系统代理" }
        return snapshot.isEnabled ? "切换至所选代理" : "开启所选代理"
    }

    func start() {
        launchAtLoginEnabled = SMAppService.mainApp.status == .enabled
        Task { await reloadServices() }
    }

    func reloadServices() async {
        do {
            let services = try await systemService.listNetworkServices()
            networkServices = services
            if let saved = store.selectedService, services.contains(saved) {
                selectedService = saved
            } else {
                selectedService = services.first(where: { $0.localizedCaseInsensitiveContains("Wi-Fi") })
                    ?? services.first
                    ?? ""
            }
            store.selectedService = selectedService
            await refreshStatus()
        } catch {
            show(error)
        }
    }

    func selectService(_ service: String) {
        selectedService = service
        store.selectedService = service
        Task { await refreshStatus() }
    }

    func selectProfile(_ profile: ProxyProfile) {
        selectedProfileID = profile.id
        store.selectedProfileID = profile.id
    }

    func refreshStatus() async {
        guard !selectedService.isEmpty else { return }
        do {
            snapshot = try await systemService.readSnapshot(service: selectedService)
            if let activeProfile = profiles.first(where: { snapshot.matches($0) }),
               selectedProfileID != activeProfile.id {
                selectedProfileID = activeProfile.id
                store.selectedProfileID = activeProfile.id
            }
        } catch {
            show(error)
        }
    }

    func activateProfile(_ profile: ProxyProfile) {
        guard !isBusy, !selectedService.isEmpty else { return }
        selectProfile(profile)
        guard !snapshot.matches(profile) else { return }
        enableSelected()
    }

    func enableSelected() {
        guard let profile = selectedProfile,
              profile.validationError() == nil,
              !selectedService.isEmpty else { return }
        perform {
            try await self.systemService.enable(profile, service: self.selectedService)
        }
    }

    func disable() {
        guard !selectedService.isEmpty else { return }
        perform {
            try await self.systemService.disable(service: self.selectedService)
        }
    }

    func toggle() {
        selectedProfileIsActive ? disable() : enableSelected()
    }

    func beginAdd() {
        isAddingProfile = true
        editorProfile = ProxyProfile(name: "新代理")
    }

    func beginEdit(_ profile: ProxyProfile) {
        isAddingProfile = false
        editorProfile = profile
    }

    func cancelEditing() {
        editorProfile = nil
    }

    func saveEditor(_ profile: ProxyProfile) {
        guard profile.validationError() == nil else { return }
        if let index = profiles.firstIndex(where: { $0.id == profile.id }) {
            profiles[index] = profile
        } else {
            profiles.append(profile)
        }
        persistProfiles()
        selectProfile(profile)
        editorProfile = nil
    }

    func delete(_ profile: ProxyProfile) {
        guard profiles.count > 1 else {
            errorMessage = "至少保留一个代理配置"
            return
        }
        profiles.removeAll { $0.id == profile.id }
        testResults[profile.id] = nil
        if selectedProfileID == profile.id {
            selectedProfileID = profiles.first?.id
            store.selectedProfileID = selectedProfileID
        }
        persistProfiles()
    }

    func testAllProfiles() {
        guard !isTestingProfiles else { return }
        let profilesToTest = profiles
        isTestingProfiles = true
        for profile in profilesToTest {
            testResults[profile.id] = .testing
        }

        Task {
            await withTaskGroup(of: Void.self) { group in
                for profile in profilesToTest {
                    group.addTask {
                        let result = await self.proxyTester.test(profile)
                        await self.recordTestResult(result, for: profile.id)
                    }
                }
            }
            isTestingProfiles = false
        }
    }

    private func recordTestResult(_ result: ProxyTestResult, for id: UUID) {
        testResults[id] = result
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLoginEnabled = SMAppService.mainApp.status == .enabled
        } catch {
            launchAtLoginEnabled = SMAppService.mainApp.status == .enabled
            errorMessage = "登录启动设置失败：\(error.localizedDescription)。请先将 FlipNet.app 放入“应用程序”文件夹。"
        }
    }

    func exportProfiles() {
        let panel = NSSavePanel()
        panel.title = "导出代理配置"
        panel.nameFieldStringValue = "FlipNet-Profiles.json"
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            try encoder.encode(ProfileArchive(profiles: profiles)).write(to: url, options: .atomic)
            successMessage = "已导出 \(profiles.count) 个代理配置"
        } catch {
            show(error)
        }
    }

    func importProfiles() {
        let panel = NSOpenPanel()
        panel.title = "导入代理配置"
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let archive = try decoder.decode(ProfileArchive.self, from: data)
            guard archive.formatVersion == 1, !archive.profiles.isEmpty else {
                throw ProxyServiceError.commandFailed("配置文件格式不受支持或没有配置")
            }
            if let invalid = archive.profiles.compactMap({ $0.validationError() }).first {
                throw ProxyServiceError.commandFailed("配置文件无效：\(invalid)")
            }

            var merged = profiles
            for profile in archive.profiles {
                if let index = merged.firstIndex(where: { $0.id == profile.id }) {
                    merged[index] = profile
                } else {
                    merged.append(profile)
                }
            }
            profiles = merged
            persistProfiles()
            successMessage = "已导入 \(archive.profiles.count) 个代理配置"
        } catch {
            show(error)
        }
    }

    private func persistProfiles() {
        store.saveProfiles(profiles)
    }

    private func perform(_ operation: @escaping () async throws -> Void) {
        guard !isBusy else { return }
        isBusy = true
        errorMessage = nil
        Task {
            defer { isBusy = false }
            do {
                try await operation()
                await refreshStatus()
            } catch {
                show(error)
            }
        }
    }

    private func show(_ error: Error) {
        errorMessage = error.localizedDescription
    }
}
