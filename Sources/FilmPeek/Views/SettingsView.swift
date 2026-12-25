import SwiftUI
import FilmCore
import SafariServices
import ServiceManagement

struct SettingsView: View {
    private enum Pane: String, CaseIterable {
        case general = "通用", lookup = "查询", data = "数据与隐私"
    }

    @ViewState private var pane = Pane.general
    @ObservedObject private var hotKey = GlobalHotKey.shared
    @AppStorage("showMenuBarIcon") private var showMenuBarIcon = false
    @ViewState private var loginEnabled = SMAppService.mainApp.status == .enabled
    @ViewState private var loginMessage = ""
    private let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String

    var body: some View {
        VStack(spacing: 0) {
            Picker("设置分类", selection: $pane) {
                ForEach(Pane.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .labelsHidden().pickerStyle(.segmented)
            .frame(maxWidth: 330).padding(.vertical, 14)

            Group {
                switch pane {
                case .general: general
                case .lookup: LookupSettings()
                case .data: DataSettings()
                }
            }
            .formStyle(.grouped)

            Divider()
            HStack(spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable().frame(width: 26, height: 26).accessibilityHidden(true)
                Text("影分快查").fontWeight(.medium)
                if let version { Text(version).foregroundStyle(.secondary) }
                Spacer()
                Button("退出影分快查") { NSApp.terminate(nil) }
                    .help("完全退出后，将无法使用全局快捷键。")
            }
            .padding(.horizontal, 20).padding(.vertical, 11)
        }
        .onChange(of: pane) { _, _ in hotKey.cancelRecording() }
        .onDisappear { hotKey.cancelRecording() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            hotKey.retryRegistration()
            refreshLoginStatus()
        }
    }

    private var general: some View {
        Form {
            Section("菜单栏与启动") {
                Toggle(isOn: $showMenuBarIcon) {
                    Text("显示菜单栏图标")
                    Text("隐藏后，从“应用程序”打开影分快查，点齿轮或按 ⌘ 加逗号进入设置。")
                }
                .onChange(of: showMenuBarIcon) { _, _ in
                    AppControls.shared.applyIconPreference()
                    Standby.shared.iconChanged()
                }
                Toggle("登录时启动", isOn: Binding(get: { loginEnabled }, set: setLoginEnabled))
                if !loginMessage.isEmpty { Text(loginMessage).font(.callout) }
            }

            Section("快捷键") {
                Toggle("全局快捷键", isOn: Binding(get: { hotKey.isEnabled }, set: { hotKey.setEnabled($0) }))
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("打开查询")
                        Spacer()
                        Button { hotKey.beginRecording() } label: {
                            Text(shortcutLabel)
                                .font(.system(.body, design: .rounded).weight(.semibold))
                                .frame(minWidth: 86)
                        }
                        .help("点按后录入新的快捷键")
                        .accessibilityLabel("自定义查询快捷键")
                        .accessibilityValue(shortcutLabel)
                        Button(hotKey.isRecording ? "取消" : "恢复默认") {
                            if hotKey.isRecording { hotKey.cancelRecording() } else { hotKey.restoreDefault() }
                        }
                    }
                    .disabled(!hotKey.isEnabled)
                    Text(shortcutHint).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                if hotKey.needsModifierPermission {
                    HStack {
                        Button("打开输入监控设置") { hotKey.requestModifierPermission() }
                        Button("重新检测") { hotKey.retryRegistration() }
                    }
                }
            }
            if !showMenuBarIcon && hotKey.isEnabled && hotKey.isListening {
                Label("关闭所有窗口约 5 秒后进入轻量待机。完全退出会停用快捷键。", systemImage: "moon")
                    .font(.callout).foregroundStyle(.secondary)
                    .listRowBackground(Color.clear)
            }
        }
        .onAppear { refreshLoginStatus() }
    }

    private var shortcutLabel: String {
        guard hotKey.isRecording else { return hotKey.shortcut.label }
        return hotKey.recordingLabel.isEmpty ? "按下组合键…" : hotKey.recordingLabel
    }

    private var shortcutHint: String {
        if !hotKey.isEnabled { return "开启后可从任意应用调出查询框，也可以自定义组合键。" }
        if !hotKey.message.isEmpty && hotKey.message != "已保存" { return hotKey.message }
        if hotKey.shortcut == .standard { return "同时按下 Control 和 Option，全部松开即可输入片名。点按组合键可修改。" }
        return hotKey.shortcut.isModifierOnly
            ? "按下组合键并全部松开即可查询。点按组合键可修改。"
            : "在任意应用按下组合键即可查询。点按组合键可修改。"
    }

    private func refreshLoginStatus() {
        let status = SMAppService.mainApp.status
        loginEnabled = status == .enabled
        loginMessage = status == .requiresApproval ? "请在系统设置的登录项中允许影分快查。" : ""
    }

    private func setLoginEnabled(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            refreshLoginStatus()
            if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        } catch {
            refreshLoginStatus()
            loginMessage = "未能修改登录项。\(error.localizedDescription)"
        }
    }
}

private struct LookupSettings: View {
    @AppStorage("autoReadDouban") private var autoReadDouban = true
    @AppStorage("autoOpenDoubanDetails") private var autoOpenDoubanDetails = true
    @ViewState private var safariError = false
    private let extensionID = Bundle.main.builtInPlugInsURL
        .flatMap { Bundle(url: $0.appendingPathComponent("FilmPeekSafari.appex"))?.bundleIdentifier }

    var body: some View {
        Form {
            Section("Safari 右键入口") {
                if let extensionID {
                    LabeledContent {
                        Button("打开 Safari 扩展设置") {
                            SFSafariApplication.showPreferencesForExtension(withIdentifier: extensionID) { error in
                                DispatchQueue.main.async { safariError = error != nil }
                            }
                        }
                    } label: {
                        Text("影分快查扩展")
                        Text("启用后，选中片名并右键选择“影分快查”。")
                    }
                    if safariError { Text("请在 Safari 的“设置 → 扩展”中手动启用影分快查。").font(.callout) }
                } else {
                    Text("此版本未包含 Safari 扩展。可用下方的系统服务或全局快捷键查询。")
                        .font(.callout).fixedSize(horizontal: false, vertical: true)
                }
                LabeledContent {
                    Button("打开键盘设置") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension")!)
                    }
                } label: {
                    Text("macOS 系统服务")
                    Text("选中片名，右键选择“服务 → 查看影视评分”。")
                }
            }
            Section("豆瓣") {
                Toggle(isOn: $autoOpenDoubanDetails) {
                    Text("查询后自动打开豆瓣详情")
                    Text("在独立小窗浏览简介和影评。关闭后仍可右键点击豆瓣评分打开详情。")
                }
                Toggle(isOn: $autoReadDouban) {
                    Text("豆瓣网页备用读取")
                    Text("仅当摘要未提供评分时，在后台加载豆瓣网页。")
                }
            }
        }
    }
}

private struct DataSettings: View {
    @ViewState private var updatedAt: Date?
    @ViewState private var indexError = ""
    @ViewState private var updating = false
    @ViewState private var cacheStatus = ""
    @ViewState private var confirmClear = false
    @ViewState private var key = ""
    @ViewState private var hasKey = false
    @ViewState private var keyStatus = ""
    @ViewState private var confirmRemoval = false

    var body: some View {
        Form {
            Section("本机数据") {
                LabeledContent {
                    Button(updating ? "正在更新…" : "更新 IMDb 评分", action: updateIndex)
                        .disabled(updating)
                } label: {
                    Text("IMDb 评分索引")
                    Text(updatedAt.map { "更新于 \($0.formatted())" } ?? "首次查询时按需下载。")
                }
                if !indexError.isEmpty { Text(indexError).font(.callout) }
                LabeledContent {
                    Button("清除查询缓存") { confirmClear = true }
                        .alert("清除查询缓存？", isPresented: $confirmClear) {
                            Button("取消", role: .cancel) {}
                            Button("清除", role: .destructive, action: clearCache)
                        } message: {
                            Text("会清除本机保存的片名、条目链接和评分，保留 IMDb 索引与设置。")
                        }
                } label: {
                    Text("查询缓存")
                    Text(cacheStatus.isEmpty ? "包含片名、链接和上次评分。" : cacheStatus)
                }
            }
            Section("MDBList（可选）") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        SecureField(hasKey ? "已存入钥匙串，输入新密钥可替换" : "MDBList API Key", text: $key)
                            .labelsHidden().textFieldStyle(.roundedBorder)
                            .accessibilityLabel("MDBList API Key")
                        Button("保存密钥") { saveKey(key) }
                            .disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        if hasKey {
                            Button("移除") { confirmRemoval = true }
                                .alert("从钥匙串移除 MDBList 密钥？", isPresented: $confirmRemoval) {
                                    Button("取消", role: .cancel) {}
                                    Button("移除", role: .destructive) { saveKey("") }
                                }
                        }
                    }
                    HStack {
                        Text("保存后会将 IMDb 编号和密钥发给 MDBList 查询国际评分。")
                        Link("申请密钥", destination: URL(string: "https://mdblist.com/preferences/#api")!)
                    }.font(.callout).foregroundStyle(.secondary)
                    if !keyStatus.isEmpty { Text(keyStatus).font(.callout) }
                }
            }
            Section("来源与使用条件") {
                VStack(alignment: .leading, spacing: 5) {
                    Text("查片时会将片名发送至 [Wikidata](https://www.wikidata.org/)（CC0）、豆瓣等服务。评分来自各站公开数据或 MDBList，更新可能有延迟。")
                    Text("[IMDb 数据](https://help.imdb.com/article/imdb/general-information/can-i-use-imdb-data-in-my-software/G5JTRESSHJBBHTGX)仅限个人非商业使用。")
                    Text(verbatim: "Information courtesy of IMDb (https://www.imdb.com). Used with permission.")
                }.font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .task {
            do { hasKey = try CredentialStore.hasKey() }
            catch { keyStatus = error.localizedDescription }
            updatedAt = await IMDbRatingsStore.shared.updatedAt
        }
    }

    private func updateIndex() {
        updating = true
        indexError = ""
        Standby.shared.beginMaintenance()
        Task {
            defer { Standby.shared.endMaintenance() }
            do {
                try await IMDbRatingsStore.shared.update()
                updatedAt = await IMDbRatingsStore.shared.updatedAt
            } catch { indexError = error.localizedDescription }
            updating = false
        }
    }

    private func clearCache() {
        Task {
            do {
                try await LookupStore.shared.clearCache()
                cacheStatus = "已清除缓存，IMDb 索引已保留。"
            } catch { cacheStatus = error.localizedDescription }
        }
    }

    private func saveKey(_ value: String) {
        do {
            try CredentialStore.save(value)
            hasKey = !value.isEmpty
            key = ""
            keyStatus = hasKey ? "已保存到 Mac 钥匙串。" : "已移除密钥。"
        } catch { keyStatus = error.localizedDescription }
    }
}
