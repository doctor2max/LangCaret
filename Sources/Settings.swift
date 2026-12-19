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
        case .coloredCaret:   return "مؤشر ملوّن فقط (أزرق / أحمر / أخضر)"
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

final class AppSettings {
    static let shared = AppSettings()
    private let defaults = UserDefaults.standard

    private enum Keys {
        static let displayMode = "displayMode"
        static let visibilityMode = "visibilityMode"
        static let badgePosition = "badgePosition"
        static let isEnabled = "isEnabled"
        static let showMouseToastWhenNoCaret = "showMouseToastWhenNoCaret"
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
}
