import Foundation
import AppKit

enum DisplayMode: String, CaseIterable {
    case caretAndBubble = "caretAndBubble"
    case coloredCaret = "coloredCaret"
    case glassBubble = "glassBubble"
    case emoji = "emoji"

    var arabicTitle: String {
        switch self {
        case .caretAndBubble: return "مؤشر ملوّن + فقاعة شفافة"
        case .coloredCaret:   return "مؤشر ملوّن فقط (حسب لون اللغة)"
        case .glassBubble:    return "فقاعة شبه شفافة برمز اللغة"
        case .emoji:          return "إيموجي صغير بجانب المؤشر"
        }
    }
}

enum VisibilityMode: String, CaseIterable {
    case alwaysWhileTyping = "always"
    case onSwitchOnly = "onSwitch"

    var arabicTitle: String {
        switch self {
        case .alwaysWhileTyping: return "إظهار دائم أثناء الكتابة"
        case .onSwitchOnly:      return "إظهار مؤقت عند تبديل اللغة فقط"
        }
    }
}

enum BadgePosition: String, CaseIterable {
    case above = "above"
    case beside = "beside"

    var arabicTitle: String {
        switch self {
        case .above:  return "فوق المؤشر"
        case .beside: return "بجانب المؤشر"
        }
    }
}

extension NSColor {
    var hexString: String {
        let converted = usingColorSpace(.sRGB) ?? self
        let r = Int(round(converted.redComponent * 255.0))
        let g = Int(round(converted.greenComponent * 255.0))
        let b = Int(round(converted.blueComponent * 255.0))
        return String(format: "#%02X%02X%02X", max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b)))
    }

    convenience init?(hex: String) {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") { cleaned.removeFirst() }
        guard cleaned.count == 6, let val = UInt64(cleaned, radix: 16) else { return nil }
        let r = CGFloat((val & 0xFF0000) >> 16) / 255.0
        let g = CGFloat((val & 0x00FF00) >> 8) / 255.0
        let b = CGFloat(val & 0x0000FF) / 255.0
        self.init(srgbRed: r, green: g, blue: b, alpha: 1.0)
    }
}

final class AppSettings {
    static let shared = AppSettings()
    private let defaults = UserDefaults.standard

    private enum Keys {
        static let displayMode = "displayMode"
        static let visibilityMode = "visibilityMode"
        static let badgePosition = "badgePosition"
        static let isEnabled = "isEnabled"
        static let showMouseToastWhenNoCaret = "showMouseToastWhenNoCaret"
        static let customLanguageColors = "customLanguageColors"
        static let fallbackOtherColor = "fallbackOtherColor"
    }

    var onSettingsChanged: (() -> Void)?

    var displayMode: DisplayMode {
        get {
            guard let raw = defaults.string(forKey: Keys.displayMode),
                  let mode = DisplayMode(rawValue: raw) else {
                return .caretAndBubble
            }
            return mode
        }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.displayMode)
            onSettingsChanged?()
        }
    }

    var visibilityMode: VisibilityMode {
        get {
            guard let raw = defaults.string(forKey: Keys.visibilityMode),
                  let mode = VisibilityMode(rawValue: raw) else {
                return .alwaysWhileTyping
            }
            return mode
        }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.visibilityMode)
            onSettingsChanged?()
        }
    }

    var badgePosition: BadgePosition {
        get {
            guard let raw = defaults.string(forKey: Keys.badgePosition),
                  let pos = BadgePosition(rawValue: raw) else {
                return .above
            }
            return pos
        }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.badgePosition)
            onSettingsChanged?()
        }
    }

    var isEnabled: Bool {
        get {
            if defaults.object(forKey: Keys.isEnabled) == nil { return true }
            return defaults.bool(forKey: Keys.isEnabled)
        }
        set {
            defaults.set(newValue, forKey: Keys.isEnabled)
            onSettingsChanged?()
        }
    }

    var showMouseToastWhenNoCaret: Bool {
        get {
            if defaults.object(forKey: Keys.showMouseToastWhenNoCaret) == nil { return true }
            return defaults.bool(forKey: Keys.showMouseToastWhenNoCaret)
        }
        set {
            defaults.set(newValue, forKey: Keys.showMouseToastWhenNoCaret)
            onSettingsChanged?()
        }
    }

    // MARK: - Per-Language Custom Colors

    private var customColorsMap: [String: String] {
        get { defaults.dictionary(forKey: Keys.customLanguageColors) as? [String: String] ?? [:] }
        set {
            defaults.set(newValue, forKey: Keys.customLanguageColors)
            onSettingsChanged?()
        }
    }

    var fallbackOtherColor: NSColor {
        get {
            if let hex = defaults.string(forKey: Keys.fallbackOtherColor),
               let c = NSColor(hex: hex) {
                return c
            }
            return NSColor(srgbRed: 0.18, green: 0.78, blue: 0.35, alpha: 1.0) // Default Green
        }
        set {
            defaults.set(newValue.hexString, forKey: Keys.fallbackOtherColor)
            onSettingsChanged?()
        }
    }

    func defaultColor(for category: LanguageCategory) -> NSColor {
        switch category {
        case .english:
            return NSColor(srgbRed: 0.04, green: 0.52, blue: 1.0, alpha: 1.0) // Vivid Blue
        case .arabic:
            return NSColor(srgbRed: 1.0, green: 0.23, blue: 0.19, alpha: 1.0) // Vivid Red
        case .other:
            return fallbackOtherColor
        }
    }

    func color(for language: LanguageInfo) -> NSColor {
        if let hex = customColorsMap[language.sourceID], let custom = NSColor(hex: hex) {
            return custom
        }
        return defaultColor(for: language.category)
    }

    func setColor(_ color: NSColor, forSourceID sourceID: String) {
        var map = customColorsMap
        map[sourceID] = color.hexString
        customColorsMap = map
    }

    func resetColorsToDefaults() {
        defaults.removeObject(forKey: Keys.customLanguageColors)
        defaults.removeObject(forKey: Keys.fallbackOtherColor)
        onSettingsChanged?()
    }
}
