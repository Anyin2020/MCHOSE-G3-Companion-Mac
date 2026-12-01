import Foundation

struct G3ButtonCode: Equatable, Hashable, Codable {
    var b0: UInt8
    var b1: UInt8
    var b2: UInt8
    var b3: UInt8

    init(_ b0: UInt8, _ b1: UInt8, _ b2: UInt8, _ b3: UInt8) {
        self.b0 = b0
        self.b1 = b1
        self.b2 = b2
        self.b3 = b3
    }

    init(_ bytes: [UInt8]) {
        self.b0 = bytes.count > 0 ? bytes[0] : 0
        self.b1 = bytes.count > 1 ? bytes[1] : 0
        self.b2 = bytes.count > 2 ? bytes[2] : 0
        self.b3 = bytes.count > 3 ? bytes[3] : 0
    }

    var bytes: [UInt8] { [b0, b1, b2, b3] }

    var hexString: String {
        String(format: "%02X %02X %02X %02X", b0, b1, b2, b3)
    }
}

enum G3PhysicalButton: Int, CaseIterable, Identifiable {
    case left = 0
    case right = 1
    case middle = 2
    case forward = 3
    case back = 4
    case dpi = 5

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .left: return "左键"
        case .right: return "右键"
        case .middle: return "中键"
        case .forward: return "前进侧键"
        case .back: return "后退侧键"
        case .dpi: return "DPI 键"
        }
    }

    var subtitle: String {
        switch self {
        case .left: return "主按键"
        case .right: return "副按键"
        case .middle: return "滚轮按下"
        case .forward: return "上侧键 (默认前进)"
        case .back: return "下侧键 (默认后退)"
        case .dpi: return "顶部按键"
        }
    }

    var defaultCode: G3ButtonCode {
        G3ButtonCatalog.defaultMappings[rawValue]
    }
}

enum G3ButtonCategory: String, CaseIterable, Identifiable {
    case mouse = "鼠标操作"
    case macOS = "macOS 常用"
    case windows = "Windows 常用"
    case media = "多媒体与系统"

    var id: String { rawValue }
}

struct G3ButtonOption: Identifiable, Hashable {
    let category: G3ButtonCategory
    let title: String
    let code: G3ButtonCode

    var id: String { "\(category.rawValue)|\(title)|\(code.hexString)" }
}

struct G3KeyEntry: Identifiable, Hashable {
    let name: String
    let hidCode: UInt8

    var id: UInt8 { hidCode }
}

struct G3ButtonPreset: Identifiable, Equatable {
    let id: String
    let name: String
    let shortName: String
    let buttons: [G3ButtonCode]
}

enum G3ButtonCatalog {
    static let leftClickCode = G3ButtonCode(0x01, 0x01, 0x01, 0x00)

    static let defaultMappings: [G3ButtonCode] = [
        G3ButtonCode(0x01, 0x01, 0x01, 0x00), // Left
        G3ButtonCode(0x01, 0x02, 0x01, 0x00), // Right
        G3ButtonCode(0x01, 0x03, 0x01, 0x00), // Middle
        G3ButtonCode(0x01, 0x04, 0x01, 0x00), // Forward
        G3ButtonCode(0x01, 0x05, 0x01, 0x00), // Back
        G3ButtonCode(0x05, 0x04, 0x00, 0x00)  // DPI Cycle
    ]

    static let macOSPreset = G3ButtonPreset(
        id: "macos",
        name: "macOS 预设 (前进侧键 → ⌘W)",
        shortName: "macOS (⌘W)",
        buttons: [
            defaultMappings[0],
            defaultMappings[1],
            defaultMappings[2],
            G3ButtonCode(0x00, 0x08, 0x1A, 0x00), // ⌘W
            defaultMappings[4],
            defaultMappings[5]
        ]
    )

    static let windowsPreset = G3ButtonPreset(
        id: "windows",
        name: "Windows 预设 (前进侧键 → Ctrl+W)",
        shortName: "Windows (Ctrl+W)",
        buttons: [
            defaultMappings[0],
            defaultMappings[1],
            defaultMappings[2],
            G3ButtonCode(0x00, 0x01, 0x1A, 0x00), // Ctrl+W
            defaultMappings[4],
            defaultMappings[5]
        ]
    )

    static let factoryDefaultPreset = G3ButtonPreset(
        id: "default",
        name: "恢复出厂默认",
        shortName: "默认",
        buttons: defaultMappings
    )

    static let presets: [G3ButtonPreset] = [
        macOSPreset,
        windowsPreset,
        factoryDefaultPreset
    ]

    static let allOptions: [G3ButtonOption] = [
        // 鼠标操作
        G3ButtonOption(category: .mouse, title: "左键", code: G3ButtonCode(0x01, 0x01, 0x01, 0x00)),
        G3ButtonOption(category: .mouse, title: "右键", code: G3ButtonCode(0x01, 0x02, 0x01, 0x00)),
        G3ButtonOption(category: .mouse, title: "中键", code: G3ButtonCode(0x01, 0x03, 0x01, 0x00)),
        G3ButtonOption(category: .mouse, title: "前进", code: G3ButtonCode(0x01, 0x04, 0x01, 0x00)),
        G3ButtonOption(category: .mouse, title: "后退", code: G3ButtonCode(0x01, 0x05, 0x01, 0x00)),
        G3ButtonOption(category: .mouse, title: "滚轮向左", code: G3ButtonCode(0x01, 0x08, 0x01, 0x00)),
        G3ButtonOption(category: .mouse, title: "滚轮向右", code: G3ButtonCode(0x01, 0x09, 0x01, 0x00)),
        G3ButtonOption(category: .mouse, title: "DPI 循环", code: G3ButtonCode(0x05, 0x04, 0x00, 0x00)),
        G3ButtonOption(category: .mouse, title: "DPI +", code: G3ButtonCode(0x05, 0x01, 0x00, 0x00)),
        G3ButtonOption(category: .mouse, title: "DPI -", code: G3ButtonCode(0x05, 0x02, 0x00, 0x00)),
        G3ButtonOption(category: .mouse, title: "禁用按键", code: G3ButtonCode(0x00, 0x00, 0x00, 0x00)),

        // macOS 常用 (USB HID Left GUI 0x08 = ⌘, Left Ctrl 0x01 = ⌃, Left Shift 0x02 = ⇧, Left Alt 0x04 = ⌥)
        G3ButtonOption(category: .macOS, title: "关闭窗口/标签 (⌘W)", code: G3ButtonCode(0x00, 0x08, 0x1A, 0x00)),
        G3ButtonOption(category: .macOS, title: "复制 (⌘C)", code: G3ButtonCode(0x00, 0x08, 0x06, 0x00)),
        G3ButtonOption(category: .macOS, title: "粘贴 (⌘V)", code: G3ButtonCode(0x00, 0x08, 0x19, 0x00)),
        G3ButtonOption(category: .macOS, title: "剪切 (⌘X)", code: G3ButtonCode(0x00, 0x08, 0x1B, 0x00)),
        G3ButtonOption(category: .macOS, title: "撤销 (⌘Z)", code: G3ButtonCode(0x00, 0x08, 0x1D, 0x00)),
        G3ButtonOption(category: .macOS, title: "全选 (⌘A)", code: G3ButtonCode(0x00, 0x08, 0x04, 0x00)),
        G3ButtonOption(category: .macOS, title: "新建标签 (⌘T)", code: G3ButtonCode(0x00, 0x08, 0x17, 0x00)),
        G3ButtonOption(category: .macOS, title: "刷新页面 (⌘R)", code: G3ButtonCode(0x00, 0x08, 0x15, 0x00)),
        G3ButtonOption(category: .macOS, title: "聚焦搜索 (⌘Space)", code: G3ButtonCode(0x00, 0x08, 0x2C, 0x00)),
        G3ButtonOption(category: .macOS, title: "切换应用 (⌘Tab)", code: G3ButtonCode(0x00, 0x08, 0x2B, 0x00)),
        G3ButtonOption(category: .macOS, title: "调度中心 (⌃↑)", code: G3ButtonCode(0x00, 0x01, 0x52, 0x00)),
        G3ButtonOption(category: .macOS, title: "切换左桌面 (⌃←)", code: G3ButtonCode(0x00, 0x01, 0x50, 0x00)),
        G3ButtonOption(category: .macOS, title: "切换右桌面 (⌃→)", code: G3ButtonCode(0x00, 0x01, 0x4F, 0x00)),
        G3ButtonOption(category: .macOS, title: "区域截图 (⌘⇧4)", code: G3ButtonCode(0x00, 0x0A, 0x21, 0x00)),

        // Windows 常用
        G3ButtonOption(category: .windows, title: "关闭窗口/标签 (Ctrl+W)", code: G3ButtonCode(0x00, 0x01, 0x1A, 0x00)),
        G3ButtonOption(category: .windows, title: "复制 (Ctrl+C)", code: G3ButtonCode(0x00, 0x01, 0x06, 0x00)),
        G3ButtonOption(category: .windows, title: "粘贴 (Ctrl+V)", code: G3ButtonCode(0x00, 0x01, 0x19, 0x00)),
        G3ButtonOption(category: .windows, title: "撤销 (Ctrl+Z)", code: G3ButtonCode(0x00, 0x01, 0x1D, 0x00)),
        G3ButtonOption(category: .windows, title: "切换应用 (Alt+Tab)", code: G3ButtonCode(0x00, 0x04, 0x2B, 0x00)),
        G3ButtonOption(category: .windows, title: "关闭程序 (Alt+F4)", code: G3ButtonCode(0x00, 0x04, 0x3D, 0x00)),
        G3ButtonOption(category: .windows, title: "显示桌面 (Win+D)", code: G3ButtonCode(0x00, 0x08, 0x07, 0x00)),

        // 多媒体与系统
        G3ButtonOption(category: .media, title: "播放 / 暂停", code: G3ButtonCode(0x02, 0x00, 0x00, 0xCD)),
        G3ButtonOption(category: .media, title: "静音", code: G3ButtonCode(0x02, 0x00, 0x00, 0xE2)),
        G3ButtonOption(category: .media, title: "音量 +", code: G3ButtonCode(0x02, 0x00, 0x00, 0xE9)),
        G3ButtonOption(category: .media, title: "音量 -", code: G3ButtonCode(0x02, 0x00, 0x00, 0xEA)),
        G3ButtonOption(category: .media, title: "上一曲", code: G3ButtonCode(0x02, 0x00, 0x00, 0xB6)),
        G3ButtonOption(category: .media, title: "下一曲", code: G3ButtonCode(0x02, 0x00, 0x00, 0xB5)),
        G3ButtonOption(category: .media, title: "屏幕亮度 +", code: G3ButtonCode(0x02, 0x00, 0x00, 0x6F)),
        G3ButtonOption(category: .media, title: "屏幕亮度 -", code: G3ButtonCode(0x02, 0x00, 0x00, 0x70))
    ]

    static let selectableKeys: [G3KeyEntry] = {
        var list: [G3KeyEntry] = []
        let letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
        for (i, ch) in letters.enumerated() {
            list.append(G3KeyEntry(name: String(ch), hidCode: UInt8(0x04 + i)))
        }
        let digits: [(String, UInt8)] = [
            ("1", 0x1E), ("2", 0x1F), ("3", 0x20), ("4", 0x21), ("5", 0x22),
            ("6", 0x23), ("7", 0x24), ("8", 0x25), ("9", 0x26), ("0", 0x27)
        ]
        for (n, c) in digits { list.append(G3KeyEntry(name: n, hidCode: c)) }

        let specials: [(String, UInt8)] = [
            ("Enter", 0x28), ("Esc", 0x29), ("Backspace", 0x2A), ("Tab", 0x2B),
            ("Space", 0x2C), ("-", 0x2D), ("=", 0x2E), ("[", 0x2F), ("]", 0x30),
            ("Delete", 0x4C), ("→", 0x4F), ("←", 0x50), ("↓", 0x51), ("↑", 0x52)
        ]
        for (n, c) in specials { list.append(G3KeyEntry(name: n, hidCode: c)) }

        for f in 1...12 {
            list.append(G3KeyEntry(name: "F\(f)", hidCode: UInt8(0x39 + f)))
        }
        return list
    }()

    static func options(for category: G3ButtonCategory) -> [G3ButtonOption] {
        allOptions.filter { $0.category == category }
    }

    static func makeShortcut(modifiers: UInt8, hidKey: UInt8) -> G3ButtonCode {
        if modifiers == 0 {
            return G3ButtonCode(0x00, 0x00, 0x00, hidKey)
        }
        return G3ButtonCode(0x00, modifiers, hidKey, 0x00)
    }

    static func keyName(for hidCode: UInt8) -> String {
        if let entry = selectableKeys.first(where: { $0.hidCode == hidCode }) {
            return entry.name
        }
        return String(format: "0x%02X", hidCode)
    }

    static func formatModifiers(_ mask: UInt8) -> String {
        var s = ""
        if (mask & 0x01) != 0 { s += "⌃" }
        if (mask & 0x04) != 0 { s += "⌥" }
        if (mask & 0x02) != 0 { s += "⇧" }
        if (mask & 0x08) != 0 { s += "⌘" }
        return s
    }

    static func displayName(for code: G3ButtonCode) -> String {
        if let known = allOptions.first(where: { $0.code == code }) {
            return known.title
        }
        if code.b0 == 0x03 {
            return "板载宏 #\(Int(code.b3) + 1)"
        }
        if code.b0 == 0x00 {
            if code.b1 == 0 && code.b2 == 0 && code.b3 == 0 {
                return "禁用按键"
            }
            if code.b1 == 0 && code.b2 == 0 && code.b3 != 0 {
                return "按键 \(keyName(for: code.b3))"
            }
            if code.b1 != 0 && code.b2 != 0 && code.b3 == 0 {
                return "\(formatModifiers(code.b1))\(keyName(for: code.b2))"
            }
        }
        return "自定义 (\(code.hexString))"
    }

    static func matchingPreset(for buttons: [G3ButtonCode]) -> G3ButtonPreset? {
        presets.first { $0.buttons == buttons }
    }
}
