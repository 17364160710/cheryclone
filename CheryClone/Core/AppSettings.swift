//
//  AppSettings.swift
//  CheryClone
//
//  用户设置。键名与 cherycar 的 AppStorage 键保持一致，便于对照抓包与迁移。
//
//  实现说明：@AppStorage 的属性包装器只在 SwiftUI View 内订阅变化，
//  放在 ObservableObject 里改了不会触发 objectWillChange、界面不刷新。
//  因此这里用 @Published + didSet 手动落 UserDefaults，保证任何 View
//  通过 @EnvironmentObject 订阅都能收到更新。
//

import SwiftUI
import Combine

final class AppSettings: ObservableObject {

    private let defaults = UserDefaults.standard

    // MARK: - 外观
    @Published var backgroundKey: String        { didSet { save("app.bgChoice", backgroundKey) } }
    @Published var backgroundCustomHex: String  { didSet { save("app.bgCustomHex", backgroundCustomHex) } }
    @Published var paintKey: String             { didSet { save("app.paintChoice", paintKey) } }
    @Published var interiorKey: String          { didSet { save("app.interiorTint", interiorKey) } }
    @Published var ambientKey: String           { didSet { save("app.ambientColor", ambientKey) } }
    @Published var rimKey: String               { didSet { save("app.rimColor", rimKey) } }
    @Published var caliperKey: String           { didSet { save("app.caliperColor", caliperKey) } }
    @Published var lightCount: Int              { didSet { save("app.lightCount", lightCount) } }
    @Published var modelScale: Double           { didSet { save("app.modelScale", modelScale) } }

    // MARK: - 车辆显示
    @Published var plateNumber: String          { didSet { save("app.plateNumber", plateNumber) } }
    @Published var customCarName: String        { didSet { save("app.customCarName", customCarName) } }

    // MARK: - 服务
    @Published var amapKey: String              { didSet { save("app.amapKey", amapKey) } }
    @Published var verifyMethodRaw: String      { didSet { save("app.verifyMethod", verifyMethodRaw) } }
    @Published var controlConfirm: Bool         { didSet { save("app.controlConfirm", controlConfirm) } }
    @Published var notifyEnabled: Bool          { didSet { save("notify.enabled.v1", notifyEnabled) } }

    // MARK: - 磁贴与小组件
    @Published var controlTileOrderRaw: String  { didSet { save("app.controlTileOrder", controlTileOrderRaw) } }
    @Published var widgetButtonsRaw: String     { didSet { save("widgetButtons.v1", widgetButtonsRaw) } }
    @Published var widgetDataRaw: String        { didSet { save("widgetDataIDs", widgetDataRaw) } }

    // MARK: - 车模姿态
    @Published var poseYaw: Double              { didSet { save("app.widgetPoseYaw", poseYaw) } }
    @Published var posePitch: Double            { didSet { save("app.widgetPosePitch", posePitch) } }

    // MARK: - 演示模式
    @Published var demoMode: Bool               { didSet { save("app.demoMode", demoMode) } }

    // MARK: - 初始化

    init() {
        backgroundKey       = defaults.string(forKey: "app.bgChoice") ?? "obsidian"
        backgroundCustomHex = defaults.string(forKey: "app.bgCustomHex") ?? ""
        paintKey            = defaults.string(forKey: "app.paintChoice") ?? "pearlWhite"
        interiorKey         = defaults.string(forKey: "app.interiorTint") ?? "cream"
        ambientKey          = defaults.string(forKey: "app.ambientColor") ?? "iceBlue"
        rimKey              = defaults.string(forKey: "app.rimColor") ?? "silver"
        caliperKey          = defaults.string(forKey: "app.caliperColor") ?? "red"
        lightCount          = defaults.object(forKey: "app.lightCount") as? Int ?? 2
        modelScale          = defaults.object(forKey: "app.modelScale") as? Double ?? 1.25

        plateNumber         = defaults.string(forKey: "app.plateNumber") ?? ""
        customCarName       = defaults.string(forKey: "app.customCarName") ?? ""

        amapKey             = defaults.string(forKey: "app.amapKey") ?? ""
        verifyMethodRaw     = defaults.string(forKey: "app.verifyMethod") ?? VerifyMethod.pinAndBiometric.rawValue
        controlConfirm      = defaults.object(forKey: "app.controlConfirm") as? Bool ?? true
        notifyEnabled       = defaults.object(forKey: "notify.enabled.v1") as? Bool ?? false

        controlTileOrderRaw = defaults.string(forKey: "app.controlTileOrder") ?? ""
        widgetButtonsRaw    = defaults.string(forKey: "widgetButtons.v1") ?? ""
        widgetDataRaw       = defaults.string(forKey: "widgetDataIDs") ?? ""

        poseYaw             = defaults.object(forKey: "app.widgetPoseYaw") as? Double ?? 0
        posePitch           = defaults.object(forKey: "app.widgetPosePitch") as? Double ?? 0

        demoMode            = defaults.object(forKey: "app.demoMode") as? Bool ?? false
    }

    private func save(_ key: String, _ value: Any) {
        defaults.set(value, forKey: key)
    }

    // MARK: - 派生

    var background: Theme.Background {
        Theme.Background(rawValue: backgroundKey) ?? .obsidian
    }

    var paintColor: Color {
        if paintKey == "custom",
           let hex = UInt32(backgroundCustomHex.replacingOccurrences(of: "#", with: ""), radix: 16) {
            return Color(hex: hex)
        }
        return Theme.color(forKey: paintKey, in: Theme.paintPalette)
    }

    var interiorColor: Color { Theme.color(forKey: interiorKey, in: Theme.interiorPalette) }
    var ambientColor: Color { Theme.color(forKey: ambientKey, in: Theme.ambientPalette) }
    var rimColor: Color { Theme.color(forKey: rimKey, in: Theme.rimPalette) }
    var caliperColor: Color { Theme.color(forKey: caliperKey, in: Theme.caliperPalette) }

    var isCustomPaint: Bool { paintKey == "custom" }

    var verifyMethod: VerifyMethod {
        get { VerifyMethod(rawValue: verifyMethodRaw) ?? .pinAndBiometric }
        set { verifyMethodRaw = newValue.rawValue }
    }

    /// 磁贴顺序，缺省时用全部
    var tileOrder: [CarControl] {
        guard !controlTileOrderRaw.isEmpty else { return CarControl.allCases }
        let ids = controlTileOrderRaw.split(separator: ",").map(String.init)
        let mapped = ids.compactMap { CarControl(rawValue: $0) }
        let missing = CarControl.allCases.filter { !mapped.contains($0) }
        return mapped + missing
    }

    func setTileOrder(_ order: [CarControl]) {
        controlTileOrderRaw = order.map(\.rawValue).joined(separator: ",")
    }

    /// 车名：自定义优先，留空用真实车名
    func displayCarName(real: String) -> String {
        let t = customCarName.trimmingCharacters(in: .whitespaces)
        return t.isEmpty ? real : t
    }

    /// 牌照：自定义优先，留空用账号车牌
    func displayPlate(real: String) -> String {
        let t = plateNumber.trimmingCharacters(in: .whitespaces)
        return t.isEmpty ? real : t
    }
}

// MARK: - 验证方式

enum VerifyMethod: String, CaseIterable, Identifiable {
    /// 只输 PIN
    case pin
    /// 面容 + 预存 PIN 自动完成
    case biometric
    /// 面容优先，失败可改输 PIN
    case pinAndBiometric

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pin:              return "仅车控密码"
        case .biometric:        return "面容优先"
        case .pinAndBiometric:  return "面容 + 密码"
        }
    }

    var detail: String {
        switch self {
        case .pin:
            return "需要验证时输入车控密码；已在「车控密码」中保存的，自动验证免输入"
        case .biometric:
            return "需要面容验证通过后用已保存的车控密码自动完成；面容失败可改输密码"
        case .pinAndBiometric:
            return "面容模式需要已保存的车控密码：输对一次密码后会自动保存，也可以先在「车控密码」里预存"
        }
    }
}

extension AppSettings {
    var hasSavedPIN: Bool { KeychainStore.loadPIN() != nil }
}
