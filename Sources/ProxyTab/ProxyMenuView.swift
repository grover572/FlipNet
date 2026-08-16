import AppKit
import SwiftUI

struct ProxyMenuView: View {
    @EnvironmentObject private var model: AppModel

    static let panelWidth: CGFloat = 336
    private static let profileRowHeight: CGFloat = 54

    static func panelHeight(profileCount: Int, isEditing: Bool) -> CGFloat {
        guard !isEditing else { return 410 }
        let visibleCount = max(1, min(profileCount, 3))
        return 220 + CGFloat(visibleCount) * profileRowHeight
    }

    private var visibleProfileCount: Int {
        max(1, min(model.profiles.count, 3))
    }

    private var profileListHeight: CGFloat {
        CGFloat(visibleProfileCount) * Self.profileRowHeight
    }

    private var panelHeight: CGFloat {
        Self.panelHeight(profileCount: model.profiles.count, isEditing: model.editorProfile != nil)
    }

    var body: some View {
        Group {
            if let editor = model.editorProfile {
                ProfileEditorView(profile: editor)
                    .environmentObject(model)
            } else {
                mainView
            }
        }
        .frame(width: Self.panelWidth, height: panelHeight, alignment: .top)
        .background {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                Circle()
                    .fill(Color.accentColor.opacity(0.10))
                    .frame(width: 220, height: 220)
                    .blur(radius: 55)
                    .offset(x: 130, y: -150)
                Circle()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 180, height: 180)
                    .blur(radius: 45)
                    .offset(x: -145, y: 165)
            }
        }
        .alert("FlipNet", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("好") { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "未知错误")
        }
    }

    private var mainView: some View {
        VStack(spacing: 12) {
            VStack(spacing: 0) {
                proxySwitch
                Divider().opacity(0.5).padding(.leading, 52)
                serviceRow
            }
            .glassPanel(radius: 18)

            profileHeader
                .padding(.bottom, -5)
            profileList
                .glassPanel(radius: 18)
            footer
        }
        .padding(12)
    }

    private var proxySwitch: some View {
        HStack(spacing: 12) {
            Image(systemName: model.snapshot.isEnabled ? "network" : "network.slash")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(model.snapshot.isEnabled ? Color.accentColor : Color.secondary)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text("系统代理")
                    .font(.system(size: 13, weight: .medium))
                Text(statusSubtitle)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            if model.isBusy {
                ProgressView().controlSize(.small)
                    .frame(width: 38)
            } else {
                Toggle("系统代理", isOn: Binding(
                    get: { model.snapshot.isEnabled },
                    set: { enabled in enabled ? model.enableSelected() : model.disable() }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .disabled(model.selectedService.isEmpty || (!model.snapshot.isEnabled && model.selectedProfile == nil))
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 58)
    }

    private var serviceRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "wifi")
                .foregroundStyle(.secondary)
                .frame(width: 28)
            Text("网络服务")
                .font(.system(size: 12))
            Spacer()
            Picker("网络服务", selection: Binding(
                get: { model.selectedService },
                set: { model.selectService($0) }
            )) {
                ForEach(model.networkServices, id: \.self) { service in
                    Text(service).tag(service)
                }
            }
            .labelsHidden()
            .controlSize(.small)
            .frame(width: 122)
        }
        .padding(.horizontal, 14)
        .frame(height: 42)
    }

    private var profileHeader: some View {
        HStack {
            Text("代理配置")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                model.testAllProfiles()
            } label: {
                if model.isTestingProfiles {
                    ProgressView().controlSize(.mini)
                } else {
                    Image(systemName: "speedometer")
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .disabled(model.isTestingProfiles || model.profiles.isEmpty)
            .help("批量测试连接延迟")

            Button {
                model.beginAdd()
            } label: {
                Image(systemName: "plus")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("添加配置")
        }
        .padding(.horizontal, 4)
        .frame(height: 27)
    }

    private var profileList: some View {
        ScrollView(.vertical, showsIndicators: model.profiles.count > 3) {
            LazyVStack(spacing: 0) {
                ForEach(model.profiles) { profile in
                    profileRow(profile)
                }
            }
        }
        .frame(height: profileListHeight)
    }

    private func profileRow(_ profile: ProxyProfile) -> some View {
        let active = model.snapshot.matches(profile)

        return HStack(spacing: 10) {
            Image(systemName: active ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 14))
                .foregroundStyle(active ? Color.accentColor : Color.secondary.opacity(0.45))

            VStack(alignment: .leading, spacing: 1) {
                Text(profile.name)
                    .font(.system(size: 12))
                Text(profile.endpoint)
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            if active {
                Text("已连接")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }

            if let result = model.testResults[profile.id] {
                testResultView(result)
            }

            Menu {
                if !active {
                    Button("切换到此配置") { model.activateProfile(profile) }
                }
                Button("编辑") { model.beginEdit(profile) }
                Button("删除", role: .destructive) { model.delete(profile) }
            } label: {
                Image(systemName: "ellipsis")
                    .frame(width: 20, height: 20)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .padding(.horizontal, 14)
        .frame(height: 50)
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .background(active ? Color.accentColor.opacity(0.10) : Color.clear, in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 5)
        .padding(.vertical, 2)
        .onTapGesture { model.activateProfile(profile) }
    }

    private var footer: some View {
        HStack(spacing: 14) {
            Button {
                Task { await model.refreshStatus() }
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("刷新")

            Spacer()

            settingsMenu
        }
        .padding(.horizontal, 14)
        .frame(height: 36)
        .background(.thinMaterial, in: Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.24), lineWidth: 0.7))
    }

    private var settingsMenu: some View {
        Menu {
            Toggle("登录时启动", isOn: Binding(
                get: { model.launchAtLoginEnabled },
                set: { model.setLaunchAtLogin($0) }
            ))
            Divider()
            Button("导入配置…") { model.importProfiles() }
            Button("导出配置…") { model.exportProfiles() }
            Divider()
            Button("退出 FlipNet") { NSApplication.shared.terminate(nil) }
        } label: {
            Image(systemName: "gearshape")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .foregroundStyle(.secondary)
    }

    private var statusSubtitle: String {
        guard model.snapshot.isEnabled else { return "关闭" }
        if model.selectedProfileIsActive, let profile = model.selectedProfile {
            return profile.name
        }
        return "已开启其他配置"
    }

    @ViewBuilder
    private func testResultView(_ result: ProxyTestResult) -> some View {
        switch result {
        case .testing:
            ProgressView().controlSize(.mini)
        case .reachable(let milliseconds):
            Text("\(milliseconds) ms")
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(milliseconds < 150 ? .green : (milliseconds < 500 ? .orange : .red))
        case .failed:
            Text("不可用")
                .font(.system(size: 9))
                .foregroundStyle(.red)
        }
    }
}

struct ProfileEditorView: View {
    @EnvironmentObject private var model: AppModel
    @State private var draft: ProxyProfile

    init(profile: ProxyProfile) {
        _draft = State(initialValue: profile)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { model.cancelEditing() } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(.plain)
                Text(model.isAddingProfile ? "新建配置" : "编辑配置")
                    .font(.system(size: 13, weight: .medium))
                Spacer()
                Button("保存") { model.saveEditor(draft) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(draft.validationError() != nil)
            }
            .padding(.horizontal, 14)
            .frame(height: 52)

            Divider()

            VStack(spacing: 12) {
                field("名称") { TextField("本地代理", text: $draft.name) }
                field("类型") {
                    Picker("类型", selection: $draft.kind) {
                        ForEach(ProxyKind.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                }

                if draft.kind == .pac {
                    field("PAC URL") { TextField("https://…", text: $draft.pacURL) }
                } else {
                    field("主机") { TextField("127.0.0.1", text: $draft.host) }
                    field("端口") { TextField("7890", value: $draft.port, format: .number) }
                    field("绕过") { TextField("localhost, *.local", text: $draft.bypassText) }
                }

                Spacer()

                if let error = draft.validationError() {
                    Text(error)
                        .font(.system(size: 10))
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(14)
            .glassPanel(radius: 18)
            .padding(12)
        }
    }

    private func field<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(width: 48, alignment: .leading)
            content()
        }
    }
}

private extension View {
    func glassPanel(radius: CGFloat) -> some View {
        self
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.46), Color.white.opacity(0.12)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.8
                    )
            }
            .shadow(color: Color.black.opacity(0.07), radius: 14, y: 7)
    }
}
