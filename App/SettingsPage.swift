import ServiceManagement
import SwiftUI

struct SettingsPage: View {
    @Bindable var preferences: AppPreferences
    let updater: AppUpdater
    let model: AccountsModel
    @Environment(\.appLanguage) private var language
    @Environment(\.appearsActive) private var appearsActive
    @State private var loginItemStatus = SMAppService.mainApp.status
    @State private var loginItemError: String?
    @State private var showingQuotaRiskAlert = false

    var body: some View {
        Form {
            Section(language.text("通用")) {
                Picker(language.text("语言"), selection: $preferences.language) {
                    ForEach(AppLanguage.allCases, id: \.self) { option in
                        Text(verbatim: option.name).tag(option)
                    }
                }
                Picker(language.text("外观"), selection: $preferences.appearance) {
                    ForEach(AppPreferences.Appearance.allCases, id: \.self) { option in
                        Text(language.text(option.title)).tag(option)
                    }
                }
                Picker(language.text("关闭窗口时"), selection: $preferences.windowCloseBehavior) {
                    ForEach(AppPreferences.WindowCloseBehavior.allCases, id: \.self) { option in
                        Text(language.text(option.title)).tag(option)
                    }
                }
                Toggle(isOn: Binding(get: {
                    loginItemStatus == .enabled || loginItemStatus == .requiresApproval
                }, set: { enabled in
                    setLaunchAtLogin(enabled)
                })) {
                    Text(language.text("登录时启动"))
                    Text(language.text("登录 macOS 后驻留菜单栏，账号管理窗口按需打开。"))
                }
                if loginItemStatus == .requiresApproval {
                    Button(language.text("在系统设置中允许登录启动")) {
                        SMAppService.openSystemSettingsLoginItems()
                    }
                }
                if let loginItemError {
                    Label(language.text("无法更新登录项。\(loginItemError)"), systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
            Section(language.text("配额刷新")) {
                Toggle(isOn: Binding(
                    get: { preferences.showQuota },
                    set: { enabled in
                        if enabled {
                            showingQuotaRiskAlert = true
                        } else {
                            preferences.showQuota = false
                        }
                    }
                )) {
                    Text(language.text("显示并查询配额"))
                    Text(language.text("通过 OAuth 信息查询额度存在封号风险，默认关闭。开启后需手动刷新。"))
                }
                Toggle(isOn: $preferences.automaticallyRefreshQuota) {
                    Text(language.text("自动刷新配额"))
                    Text(language.text("打开账号管理或菜单栏弹窗时，按设定间隔检查并刷新配额。"))
                }
                .disabled(!preferences.showQuota)
                Picker(language.text("刷新间隔"), selection: $preferences.quotaRefreshInterval) {
                    ForEach(QuotaRefreshInterval.allCases, id: \.self) { interval in
                        let duration = Duration.seconds(interval.seconds)
                        Text(duration.formatted(.units(allowed: [.minutes], width: .wide).locale(language.locale)))
                            .tag(interval)
                    }
                }
                .disabled(!preferences.showQuota || !preferences.automaticallyRefreshQuota)
            }
            AccountTransferSettings(model: model)
            if updater.enabled {
                UpdateSettings(updater: updater)
            }
        }
        .formStyle(.grouped)
        .onChange(of: appearsActive, initial: true) { _, active in
            if active { loginItemStatus = SMAppService.mainApp.status }
        }
        .alert(language.text("确认开启配额查询？"), isPresented: $showingQuotaRiskAlert) {
            Button(language.text("取消"), role: .cancel) {}
            Button(language.text("仍然开启"), role: .destructive) {
                preferences.showQuota = true
            }
        } message: {
            Text(language.text("通过 OAuth 凭据信息查询账号额度可能会导致账号被封禁（封号）。建议仅在需要时手动刷新，相关风险由您自行承担。"))
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        let service = SMAppService.mainApp
        loginItemError = nil
        defer { loginItemStatus = service.status }

        let registered = service.status == .enabled || service.status == .requiresApproval
        guard enabled != registered else { return }
        do {
            if enabled {
                try service.register()
            } else {
                try service.unregister()
            }
        } catch {
            if !enabled || service.status != .requiresApproval {
                loginItemError = error.localizedDescription
            }
        }
    }
}
