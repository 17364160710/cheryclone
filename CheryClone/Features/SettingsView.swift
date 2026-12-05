//
//  SettingsView.swift
//  CheryClone
//
//  设置。分节对应 cherycar 的 SettingsView 分组：
//  background / paint / interior / ambient / rim / plate / pin / verifyMethod
//  / amap / notify / carName / shortcuts / modelCache / license
//  文案沿用其 __cstring 原文（车模授权、预存密码、通知说明等）。
//

import SwiftUI

struct SettingsView: View {

    @EnvironmentObject var store: AppStore
    @EnvironmentObject var settings: AppSettings

    @State private var pinInput = ""
    @State private var pinMessage: String?
    @State private var customHex = ""

    var body: some View {
        List {
            appearanceSection
            modelSection
            vehicleSection
            controlSection
            serviceSection
            aboutSection
        }
        .listStyle(.insetGrouped)
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
        .background(Theme.pageBG.ignoresSafeArea())
        .onAppear {
            customHex = settings.backgroundCustomHex
            pinInput = KeychainStore.loadPIN() ?? ""
        }
    }

    // MARK: - 外观

    private var appearanceSection: some View {
        Section {
            // 背景主题
            VStack(alignment: .leading, spacing: 10) {
                settingTitle("车内背景")
                HStack(spacing: 10) {
                    ForEach(Theme.Background.allCases) { bg in
                        Button {
                            settings.backgroundKey = bg.rawValue
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        } label: {
                            VStack(spacing: 5) {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(bg.fallbackColor)
                                    .frame(height: 44)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .stroke(settings.backgroundKey == bg.rawValue
                                                    ? Theme.accent : Theme.separator,
                                                    lineWidth: settings.backgroundKey == bg.rawValue ? 2 : 0.5)
                                    )
                                Text(bg.title)
                                    .font(.system(size: 10))
                                    .foregroundStyle(settings.backgroundKey == bg.rawValue
                                                     ? Theme.accent : Theme.textTertiary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.vertical, 4)

            // 车漆
            paletteRow("车漆", palette: Theme.paintPalette, selected: settings.paintKey) { key in
                settings.paintKey = key
            }

            // 内饰
            paletteRow("内饰染色", palette: Theme.interiorPalette, selected: settings.interiorKey) { key in
                settings.interiorKey = key
            }

            // 氛围灯
            paletteRow("氛围灯", palette: Theme.ambientPalette, selected: settings.ambientKey) { key in
                settings.ambientKey = key
            }

            // 轮毂
            paletteRow("轮毂", palette: Theme.rimPalette, selected: settings.rimKey) { key in
                settings.rimKey = key
            }

            // 卡钳
            paletteRow("卡钳", palette: Theme.caliperPalette, selected: settings.caliperKey) { key in
                settings.caliperKey = key
            }

            // 灯光数量
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    settingTitle("内饰灯数量")
                    Spacer()
                    Text("\(settings.lightCount) 处")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(Theme.textSecondary)
                }
                Slider(value: Binding(
                    get: { Double(settings.lightCount) },
                    set: { settings.lightCount = Int($0) }
                ), in: 0...6, step: 1)
                .tint(Theme.accent)
            }
            .padding(.vertical, 4)
        } header: {
            Text("外观")
        } footer: {
            Text(" range 车漆、内饰与氛围灯会实时应用到首页 3D 车模。")
        }
    }

    // MARK: - 车模

    private var modelSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    settingTitle("车模大小")
                    Spacer()
                    Text(String(format: "%.0f%%", settings.modelScale * 100 / 1.25))
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(Theme.textSecondary)
                }
                Slider(value: $settings.modelScale, in: 0.6...2.0, step: 0.05)
                    .tint(Theme.accent)
                Text("首页 3D 模型的显示大小，125% 为默认")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(.vertical, 4)

            VStack(alignment: .leading, spacing: 6) {
                settingTitle("桌面小组件车图姿态")
                HStack(spacing: 14) {
                    poseSlider("左右", value: $settings.poseYaw, range: -180...180)
                    poseSlider("俯仰", value: $settings.posePitch, range: -20...35)
                }
                Text("左右拖转一圈、上下拖调俯仰。松手即保存，首页车模不受影响。")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(.vertical, 4)
        } header: {
            Text("车模")
        }
    }

    private func poseSlider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(spacing: 3) {
            Text(String(format: "%.0f°", value.wrappedValue))
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Theme.textSecondary)
            Slider(value: value, in: range, step: 1)
                .tint(Theme.accent)
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(Theme.textTertiary)
        }
    }

    // MARK: - 车辆

    private var vehicleSection: some View {
        Section {
            HStack {
                settingTitle("自定义车名")
                Spacer()
                TextField("留空用真实车名", text: $settings.customCarName)
                    .multilineTextAlignment(.trailing)
                    .font(.system(size: 13))
                    .frame(maxWidth: 160)
            }

            HStack {
                settingTitle("自定义牌照")
                Spacer()
                TextField("留空用账号车牌", text: $settings.plateNumber)
                    .multilineTextAlignment(.trailing)
                    .font(.system(size: 13, design: .monospaced))
                    .frame(maxWidth: 160)
            }
        } header: {
            Text("车辆显示")
        } footer: {
            Text("自定义后，首页、详情页与桌面小组件都显示这个名字；留空则恢复车辆真实车名。")
        }
    }

    // MARK: - 车控

    private var controlSection: some View {
        Section {
            Picker("验证方式", selection: Binding(
                get: { settings.verifyMethodRaw },
                set: { settings.verifyMethodRaw = $0 }
            )) {
                ForEach(VerifyMethod.allCases) { m in
                    Text(m.title).tag(m.rawValue)
                }
            }

            Text(currentVerifyDetail)
                .font(.system(size: 11))
                .foregroundStyle(Theme.textTertiary)

            Toggle("执行前确认", isOn: $settings.controlConfirm)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    settingTitle("预存车控密码")
                    Spacer()
                    if KeychainStore.loadPIN() != nil {
                        Text("已保存")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Theme.success)
                    }
                }
                HStack(spacing: 10) {
                    SecureField("PIN 为 4–8 位数字", text: $pinInput)
                        .keyboardType(.numberPad)
                        .font(.system(size: 14, design: .monospaced))
                        .textContentType(.password)

                    Button("保存") {
                        savePIN()
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.accent)

                    if KeychainStore.loadPIN() != nil {
                        Button("清除") {
                            KeychainStore.clearPIN()
                            pinInput = ""
                            pinMessage = "已清除预存密码，下次执行车控时需手动输入"
                        }
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.danger)
                    }
                }
                Text("只存这台手机的钥匙串里，不上传、不出设备；密码若改过，验证失败会自动清除预存并让你重新输入")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)

                if let msg = pinMessage {
                    Text(msg)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.accent)
                }
            }
            .padding(.vertical, 2)
        } header: {
            Text("车控")
        } footer: {
            Text("上锁/解锁需先验证与官方 App 相同的车控 PIN。PIN 只在本机内存中使用，验证后约 10 分钟内免重复输入。")
        }
    }

    private var currentVerifyDetail: String {
        settings.verifyMethod.detail
    }

    private func savePIN() {
        let clean = pinInput.filter(\.isNumber)
        guard clean.count >= 4, clean.count <= 8 else {
            pinMessage = "密码须为 4–8 位数字"
            return
        }
        KeychainStore.savePIN(clean)
        pinInput = clean
        pinMessage = "已保存。下次上锁/解锁会自动验证，不再弹输入框"
    }

    // MARK: - 服务

    private var serviceSection: some View {
        Section {
            NavigationLink {
                CredentialImportView()
                    .environmentObject(store)
            } label: {
                HStack {
                    settingTitle("导入登录凭证")
                    Spacer()
                    Text("绕过短信登录")
                        .font(.system(size: 11))
                        .foregroundStyle(store.isLoggedIn ? Theme.success : Theme.warning)
                }
            }

            HStack {
                settingTitle("高德 Key")
                Spacer()
                TextField("粘贴你的高德 Key", text: $settings.amapKey)
                    .multilineTextAlignment(.trailing)
                    .font(.system(size: 12, design: .monospaced))
                    .frame(maxWidth: 180)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }

            Toggle("执行结果通知", isOn: $settings.notifyEnabled)

            Text("把行程起终点、车辆位置的坐标解析成地名用；只存这台手机，不上传。不填则不解析地名（地图和轨迹不受影响）")
                .font(.system(size: 11))
                .foregroundStyle(Theme.textTertiary)
        } header: {
            Text("服务")
        } footer: {
            Text("系统未允许通知时结果通知发不出来（iOS 规则）；从系统设置回来后本页会自动刷新状态")
        }
    }

    // MARK: - 关于

    private var aboutSection: some View {
        Section {
            HStack {
                settingTitle("版本")
                Spacer()
                Text(appVersion)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Theme.textSecondary)
            }

            NavigationLink(destination: licensePage) {
                HStack {
                    settingTitle("3D 车模来源与授权")
                    Spacer()
                    Text("CC BY 4.0")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textTertiary)
                }
            }

            HStack {
                settingTitle("登录手机号")
                Spacer()
                Text(maskedPhone)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Theme.textSecondary)
            }
        } header: {
            Text("关于")
        }
    }

    private var maskedPhone: String {
        let p = store.credentials.phone
        guard p.count == 11 else { return p.isEmpty ? "—" : p }
        return p.prefix(3) + "****" + p.suffix(4)
    }

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "v\(v) (\(b))"
    }

    private var licensePage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("车模来源")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)

                Text("App 里的 3D 车模参考 Sketchfab 作者 GARAGISTA 的作品《2023 Chery Arrizo 8 290T》，按 CC BY 4.0 授权使用。")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)

                Text("已做改动")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .padding(.top, 4)

                Text("车轮拆分为独立部件；车漆、内饰、轮毂与玻璃材质按 App 外观参数重新染色。车身造型未改。")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)

                Text("当前版本使用程序化几何替代模型，拿到原始资产后可在 CarSceneView.buildBody() 中替换。")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.top, 4)

                Link("Creative Commons Attribution 4.0",
                     destination: URL(string: "https://creativecommons.org/licenses/by/4.0/")!)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 8)

                Link("Sketchfab 原作品页",
                     destination: URL(string: "https://sketchfab.com/3d-models/2023-chery-arrizo-8-290t-56d37b95ec1e4cae982d8d01e97a01b2")!)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.accent)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.pageBG.ignoresSafeArea())
        .navigationTitle("授权说明")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - 通用

    private func settingTitle(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 14))
            .foregroundStyle(Theme.textPrimary)
    }

    private func paletteRow(
        _ title: String,
        palette: [PaletteItem],
        selected: String,
        onSelect: @escaping (String) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                settingTitle(title)
                Spacer()
                Text(palette.first { $0.key == selected }?.label ?? "自定义")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 9) {
                    ForEach(palette) { item in
                        Button {
                            onSelect(item.key)
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        } label: {
                            Circle()
                                .fill(Color(hex: item.hex))
                                .frame(width: 28, height: 28)
                                .overlay(
                                    Circle()
                                        .stroke(selected == item.key ? Theme.accent : Color.black.opacity(0.08),
                                                lineWidth: selected == item.key ? 2.5 : 0.5)
                                )
                                .overlay(
                                    Group {
                                        if selected == item.key {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 10, weight: .bold))
                                                .foregroundStyle(item.hex > 0x888888 ? .black : .white)
                                        }
                                    }
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - 凭证导入

/// 绕过短信登录的直接通道。
/// 短信接口 /api/v1/common/mobile/sms 有服务端滑块校验（slide.verify.failed），
/// 纯 API 无法通过；从官方 App 抓包拿到 token 后，粘到这里即可上车。
struct CredentialImportView: View {

    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var text: String = ""
    @State private var message: String?
    @State private var isError = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("说明")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)

                Text("短信登录接口前面有服务端滑块校验，纯 API 过不去。用抓包工具在官方 App 登录一次，"
                     + "把响应里的 accessToken / refreshToken / vin 粘到下面，即可跳过登录直接使用车控。")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 10) {
                    Button("填入模板") {
                        text = AppStore.credentialTemplate
                        message = nil
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.accent)

                    Button("从剪贴板粘贴") {
                        if let s = UIPasteboard.general.string {
                            text = s
                            message = nil
                        }
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.accent)

                    Spacer()
                }

                TextEditor(text: $text)
                    .font(.system(size: 12, design: .monospaced))
                    .frame(minHeight: 200)
                    .padding(8)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Theme.cardBG)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Theme.separator, lineWidth: 0.5)
                    )
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)

                if let m = message {
                    HStack(spacing: 6) {
                        Image(systemName: isError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                            .font(.system(size: 12))
                        Text(m)
                            .font(.system(size: 12))
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(isError ? Theme.danger : Theme.success)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill((isError ? Theme.danger : Theme.success).opacity(0.10))
                    )
                }

                Button {
                    if let err = store.importCredentials(json: text) {
                        message = err
                        isError = true
                    } else {
                        message = "导入成功，已切换为登录状态"
                        isError = false
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { dismiss() }
                    }
                } label: {
                    Text("导入并登录")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(Theme.accent)
                        )
                }
                .buttonStyle(.plain)

                Text("凭证只写本机钥匙串，退出登录即清除。")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(20)
        }
        .background(Theme.pageBG.ignoresSafeArea())
        .navigationTitle("导入凭证")
        .navigationBarTitleDisplayMode(.inline)
    }
}
