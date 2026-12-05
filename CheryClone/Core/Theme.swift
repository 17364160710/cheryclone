//
//  Theme.swift
//  CheryClone
//
//  视觉常量。取值来自 cherycar-173.ipa 的字符串与配置键：
//  车漆色板 42 项、四套内饰底图（cream/brown/wine/obsidian）、车控磁贴 ID。
//  仅支持 iOS 16.3+ API。
//

import SwiftUI

enum Theme {

    // MARK: - 基础尺寸
    static let cornerRadius: CGFloat = 16
    static let cardRadius: CGFloat = 20
    static let tileRadius: CGFloat = 14
    static let hPadding: CGFloat = 16
    static let vSpacing: CGFloat = 14

    // MARK: - 主色
    /// 车友版主色偏深墨绿/青，用于强调与开关激活态
    static let accent = Color(red: 0.10, green: 0.42, blue: 0.40)
    static let accentSoft = Color(red: 0.10, green: 0.42, blue: 0.40).opacity(0.12)

    /// 卡片底色（浅色主题，官方包 UIUserInterfaceStyle=Light）
    static let cardBG = Color(white: 1.0)
    static let pageBG = Color(red: 0.96, green: 0.96, blue: 0.97)
    static let groupedBG = Color(red: 0.95, green: 0.95, blue: 0.96)

    static let textPrimary = Color(white: 0.11)
    static let textSecondary = Color(white: 0.45)
    static let textTertiary = Color(white: 0.62)
    static let separator = Color(white: 0.90)

    // MARK: - 状态色
    static let danger = Color(red: 0.85, green: 0.22, blue: 0.20)
    static let warning = Color(red: 0.95, green: 0.62, blue: 0.11)
    static let success = Color(red: 0.16, green: 0.62, blue: 0.34)
    static let inactive = Color(white: 0.55)

    // MARK: - 背景主题（对应 InteriorMap1-*.jpg 四套）
    enum Background: String, CaseIterable, Identifiable {
        case cream, brown, wine, obsidian
        var id: String { rawValue }
        var title: String {
            switch self {
            case .cream: return "米白"
            case .brown: return "棕褐"
            case .wine: return "酒红"
            case .obsidian: return "曜黑"
            }
        }
        /// 包内文件名，缺失时用纯色兜底
        var imageName: String { "InteriorMap1-\(rawValue)" }
        var fallbackColor: Color {
            switch self {
            case .cream:   return Color(red: 0.94, green: 0.92, blue: 0.88)
            case .brown:   return Color(red: 0.45, green: 0.35, blue: 0.28)
            case .wine:    return Color(red: 0.38, green: 0.14, blue: 0.18)
            case .obsidian: return Color(red: 0.10, green: 0.10, blue: 0.12)
            }
        }
        /// 深色底需要浅色文字
        var isDark: Bool { self == .obsidian || self == .wine }
    }

    // MARK: - 车漆色板
    /// 名称与 cherycar 的 paintChoices 完全一致（顺序按逆向出的 reflstr 出现序）
    static let paintPalette: [(key: String, hex: UInt32, label: String)] = [
        ("pearlWhite",    0xF2F2F0, "珠光白"),
        ("crystalGrey",   0xB9BEC4, "水晶灰"),
        ("silver",        0xC8CCD0, "银"),
        ("graphiteBlack", 0x1C1C1E, "石墨黑"),
        ("graphite",      0x3A3A3C, "石墨"),
        ("gunmetal",      0x53565A, "枪灰"),
        ("stone",         0x8A8D8F, "石灰"),
        ("obsidian",      0x0B0B0D, "曜石黑"),
        ("emerald",       0x0F5132, "翡翠绿"),
        ("agateRed",      0x9B1B1B, "玛瑙红"),
        ("cherryRed",     0xB22222, "樱桃红"),
        ("navy",          0x1B2A4A, "藏青"),
        ("forest",        0x24402C, "森林绿"),
        ("wine",          0x5B1F2A, "酒红"),
        ("plum",          0x4A2439, "梅子"),
        ("espresso",      0x3B2A20, "咖啡"),
        ("brown",         0x6B4A32, "棕"),
        ("cream",         0xEDE3D0, "奶油"),
        ("beige",         0xD9C9A8, "米色"),
        ("sand",          0xCBB899, "沙"),
        ("apricot",       0xE8B48A, "杏"),
        ("pink",          0xE8A8B8, "粉"),
        ("violet",        0x6A4C93, "紫"),
        ("iceBlue",       0xAFD3E2, "冰蓝"),
        ("sky",           0x8EC5E8, "天蓝"),
        ("blue",          0x1E5AA8, "蓝"),
        ("cyan",          0x2BB3C0, "青"),
        ("sage",          0xA8BFA3, "鼠尾草"),
        ("mist",          0xD6DEE2, "雾"),
        ("orange",        0xE8722C, "橙"),
        ("yellow",        0xE8B923, "黄"),
        ("red",           0xD42A2A, "红"),
        ("white",         0xFFFFFF, "白"),
        ("custom",        0x808080, "自定义"),
    ]

    /// 内饰染色（对应 _interiorTint）
    static let interiorPalette: [(key: String, hex: UInt32, label: String)] = [
        ("cream",    0xE8DFC8, "米"),
        ("brown",    0x6B4A32, "棕"),
        ("wine",     0x5B1F2A, "酒红"),
        ("obsidian", 0x1A1A1C, "黑"),
        ("graphite", 0x3A3A3C, "石墨"),
        ("beige",    0xD9C9A8, "米色"),
        ("navy",     0x1B2A4A, "藏青"),
    ]

    /// 轮毂（_rimColor）
    static let rimPalette: [(key: String, hex: UInt32, label: String)] = [
        ("silver",   0xC8CCD0, "银"),
        ("gunmetal", 0x53565A, "枪灰"),
        ("graphiteBlack", 0x1C1C1E, "黑"),
        ("pearlWhite", 0xF2F2F0, "珍珠白"),
    ]

    /// 卡钳（_caliperColor）
    static let caliperPalette: [(key: String, hex: UInt32, label: String)] = [
        ("red",    0xD42A2A, "红"),
        ("yellow", 0xE8B923, "黄"),
        ("blue",   0x1E5AA8, "蓝"),
        ("silver", 0xC8CCD0, "银"),
    ]

    /// 氛围灯（_ambientColor）
    static let ambientPalette: [(key: String, hex: UInt32, label: String)] = [
        ("iceBlue", 0xAFD3E2, "冰蓝"),
        ("violet",  0x6A4C93, "紫"),
        ("orange",  0xE8722C, "橙"),
        ("cyan",    0x2BB3C0, "青"),
        ("sage",    0xA8BFA3, "鼠尾草"),
        ("pink",    0xE8A8B8, "粉"),
        ("red",     0xD42A2A, "红"),
        ("off",     0x000000, "关"),
    ]
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}

extension Theme {
    static func color(forKey key: String, in palette: [(key: String, hex: UInt32, label: String)]) -> Color {
        palette.first { $0.key == key }.map { Color(hex: $0.hex) } ?? .gray
    }
}
