import Foundation
import AppKit
import Carbon

enum LanguageCategory: Equatable {
    case english
    case arabic
    case other
}

struct LanguageInfo: Equatable {
    let sourceID: String
    let code: String
    let localizedName: String
    let emoji: String
    let category: LanguageCategory
    let isRTL: Bool

    var accentColor: NSColor {
        AppSettings.shared.color(for: self)
    }

    var hexSummary: String {
        accentColor.hexString
    }
}

final class InputSourceMonitor {
    private(set) var currentLanguage: LanguageInfo
    var onLanguageChanged: ((LanguageInfo) -> Void)?

    init() {
        self.currentLanguage = Self.detectCurrentLanguage()
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(inputSourceDidChange),
            name: Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil
        )
    }

    deinit {
        DistributedNotificationCenter.default().removeObserver(self)
    }

    @objc private func inputSourceDidChange(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            self?.refresh(forceNotify: true)
        }
    }

    func refresh(forceNotify: Bool = false) {
        let detected = Self.detectCurrentLanguage()
        if forceNotify || detected != currentLanguage {
            currentLanguage = detected
            onLanguageChanged?(detected)
        }
    }

    static func detectCurrentLanguage() -> LanguageInfo {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else {
            return LanguageInfo(
                sourceID: "unknown",
                code: "EN",
                localizedName: "English",
                emoji: "🇺🇸",
                category: .english,
                isRTL: false
            )
        }
        return parseInputSource(source)
    }

    /// Lists all enabled keyboard input sources currently configured in macOS System Settings
    static func listEnabledKeyboardInputSources() -> [LanguageInfo] {
        let filter: NSDictionary = [
            kTISPropertyInputSourceCategory as String: kTISCategoryKeyboardInputSource as Any,
            kTISPropertyInputSourceIsSelectCapable as String: kCFBooleanTrue as Any,
            kTISPropertyInputSourceIsEnabled as String: kCFBooleanTrue as Any
        ]
        guard let cfList = TISCreateInputSourceList(filter, false)?.takeRetainedValue() else {
            return [detectCurrentLanguage()]
        }
        let array = cfList as NSArray
        var seen = Set<String>()
        var results: [LanguageInfo] = []
        for item in array {
            let src = item as! TISInputSource
            let info = parseInputSource(src)
            if !info.sourceID.isEmpty && !seen.contains(info.sourceID) {
                seen.insert(info.sourceID)
                results.append(info)
            }
        }
        return results.isEmpty ? [detectCurrentLanguage()] : results
    }

    private static func parseInputSource(_ source: TISInputSource) -> LanguageInfo {
        let sourceID = stringProperty(source, key: kTISPropertyInputSourceID) ?? ""
        let localizedName = stringProperty(source, key: kTISPropertyLocalizedName) ?? sourceID
        let languages = arrayProperty(source, key: kTISPropertyInputSourceLanguages)
        let primaryLang = (languages.first ?? "").lowercased()

        let lowerID = sourceID.lowercased()
        let lowerName = localizedName.lowercased()

        // Arabic detection
        if primaryLang.hasPrefix("ar") || lowerID.contains("arabic") || lowerName.contains("arabic") || lowerName.contains("عرب") {
            return LanguageInfo(
                sourceID: sourceID,
                code: "ع",
                localizedName: localizedName,
                emoji: "🇵🇸",
                category: .arabic,
                isRTL: true
            )
        }

        // English detection
        if primaryLang.hasPrefix("en") || lowerID.contains("keylayout.abc") || lowerID.contains("keylayout.us") || lowerID.contains("british") || lowerName.contains("english") || lowerName == "abc" || lowerName == "u.s." {
            let flag = (lowerID.contains("british") || lowerID.contains("uk")) ? "🇬🇧" : "🇺🇸"
            return LanguageInfo(
                sourceID: sourceID,
                code: "EN",
                localizedName: localizedName,
                emoji: flag,
                category: .english,
                isRTL: false
            )
        }

        // Other languages
        let (code, emoji, isRTL) = mapOtherLanguage(primaryLang: primaryLang, sourceID: lowerID, name: lowerName)
        return LanguageInfo(
            sourceID: sourceID,
            code: code,
            localizedName: localizedName,
            emoji: emoji,
            category: .other,
            isRTL: isRTL
        )
    }

    private static func mapOtherLanguage(primaryLang: String, sourceID: String, name: String) -> (String, String, Bool) {
        let lang = primaryLang.split(separator: "-").first.map(String.init) ?? primaryLang
        switch lang {
        case "ru": return ("RU", "🇷🇺", false)
        case "fr": return ("FR", "🇫🇷", false)
        case "de": return ("DE", "🇩🇪", false)
        case "es": return ("ES", "🇪🇸", false)
        case "it": return ("IT", "🇮🇹", false)
        case "tr": return ("TR", "🇹🇷", false)
        case "he", "iw": return ("HE", "🔤", true)
        case "fa": return ("FA", "🇮🇷", true)
        case "ur": return ("UR", "🇵🇰", true)
        case "zh": return ("中", "🇨🇳", false)
        case "ja": return ("日", "🇯🇵", false)
        case "ko": return ("한", "🇰🇷", false)
        case "pt": return ("PT", "🇵🇹", false)
        case "nl": return ("NL", "🇳🇱", false)
        case "sv": return ("SV", "🇸🇪", false)
        case "pl": return ("PL", "🇵🇱", false)
        case "uk": return ("UK", "🇺🇦", false)
        case "el": return ("EL", "🇬🇷", false)
        case "hi": return ("HI", "🇮🇳", false)
        default:
            let shortCode: String
            if !lang.isEmpty {
                shortCode = String(lang.prefix(2)).uppercased()
            } else {
                shortCode = String(name.prefix(2)).uppercased()
            }
            return (shortCode.isEmpty ? "🌐" : shortCode, "🌐", false)
        }
    }

    private static func stringProperty(_ source: TISInputSource, key: CFString) -> String? {
        guard let ptr = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<CFString>.fromOpaque(ptr).takeUnretainedValue() as String
    }

    private static func arrayProperty(_ source: TISInputSource, key: CFString) -> [String] {
        guard let ptr = TISGetInputSourceProperty(source, key) else { return [] }
        let arr = Unmanaged<CFArray>.fromOpaque(ptr).takeUnretainedValue() as NSArray
        return arr.compactMap { $0 as? String }
    }
}
