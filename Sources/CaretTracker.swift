import Foundation
import AppKit
import ApplicationServices

struct CaretResult: Equatable {
    /// Caret rectangle in Cocoa screen coordinates (bottom-left origin)
    let rect: CGRect
    /// Whether this was a precise AX caret or a text-field fallback
    let isExact: Bool
}

final class CaretTracker {
    private var enhancedAppsPIDs = Set<pid_t>()

    static func isAccessibilityTrusted(prompt: Bool = false) -> Bool {
        let options: NSDictionary = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt]
        return AXIsProcessTrustedWithOptions(options)
    }

    /// Enable enhanced accessibility for Chromium/Electron apps (Chrome, VS Code, Arc, Brave, Cursor, etc.)
    func enableEnhancedUIForFrontmostApp() {
        guard Self.isAccessibilityTrusted(prompt: false),
              let frontApp = NSWorkspace.shared.frontmostApplication else { return }

        let pid = frontApp.processIdentifier
        if enhancedAppsPIDs.contains(pid) { return }

        let bundleID = frontApp.bundleIdentifier?.lowercased() ?? ""
        let needsEnhanced = bundleID.contains("chrome")
            || bundleID.contains("chromium")
            || bundleID.contains("brave")
            || bundleID.contains("arc")
            || bundleID.contains("edge")
            || bundleID.contains("vscode")
            || bundleID.contains("cursor")
            || bundleID.contains("electron")
            || bundleID.contains("slack")
            || bundleID.contains("discord")
            || bundleID.contains("notion")
            || bundleID.contains("obsidian")

        if needsEnhanced {
            let appElement = AXUIElementCreateApplication(pid)
            AXUIElementSetAttributeValue(appElement, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
            AXUIElementSetAttributeValue(appElement, "AXManualAccessibility" as CFString, kCFBooleanTrue)
            enhancedAppsPIDs.insert(pid)
        }
    }

    func getFocusedCaretRect(isRTL: Bool) -> CaretResult? {
        guard Self.isAccessibilityTrusted(prompt: false) else { return nil }

        let systemWide = AXUIElementCreateSystemWide()
        var focusedRef: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focusedRef)
        guard err == .success, let focusedRef else { return nil }

        let element = focusedRef as! AXUIElement

        // Check role to make sure we only attach to text-capable elements
        let role = copyStringAttribute(element, attribute: kAXRoleAttribute) ?? ""
        let subrole = copyStringAttribute(element, attribute: kAXSubroleAttribute) ?? ""

        let textRoles: Set<String> = [
            kAXTextFieldRole as String,
            kAXTextAreaRole as String,
            kAXComboBoxRole as String,
            "AXSearchField",
            "AXWebArea"
        ]

        let hasSelectedRange = hasAttribute(element, attribute: kAXSelectedTextRangeAttribute)
        let isEditableText = textRoles.contains(role)
            || subrole == (kAXSearchFieldSubrole as String)
            || subrole == "AXSecureTextField"
            || (hasSelectedRange && isElementEditable(element, role: role))

        guard isEditableText else { return nil }

        // 1. Try exact caret bounds from AXSelectedTextRange
        if let selectedRange = copyCFRangeAttribute(element, attribute: kAXSelectedTextRangeAttribute) {
            let caretLocation = selectedRange.location + selectedRange.length

            // Primary attempt: zero-length range at caret position
            if let axRect = boundsForRange(element, range: CFRange(location: caretLocation, length: 0)),
               isValidCaretRect(axRect) {
                let normalized = normalizeCaretWidth(axRect)
                if let cocoaRect = convertAXToCocoa(normalized) {
                    return CaretResult(rect: cocoaRect, isExact: true)
                }
            }

            // Secondary attempt: 1-char range before caret (fixes end-of-line in some apps)
            if caretLocation > 0,
               let prevRect = boundsForRange(element, range: CFRange(location: caretLocation - 1, length: 1)),
               isValidCaretRect(prevRect) {
                let edgeX = isRTL ? prevRect.minX : prevRect.maxX
                let caretAX = CGRect(x: edgeX, y: prevRect.origin.y, width: 2.5, height: prevRect.height)
                if let cocoaRect = convertAXToCocoa(caretAX) {
                    return CaretResult(rect: cocoaRect, isExact: true)
                }
            }

            // Tertiary attempt: 1-char range at caret location
            if let nextRect = boundsForRange(element, range: CFRange(location: caretLocation, length: 1)),
               isValidCaretRect(nextRect) {
                let edgeX = isRTL ? nextRect.maxX : nextRect.minX
                let caretAX = CGRect(x: edgeX, y: nextRect.origin.y, width: 2.5, height: nextRect.height)
                if let cocoaRect = convertAXToCocoa(caretAX) {
                    return CaretResult(rect: cocoaRect, isExact: true)
                }
            }
        }

        // 2. Fallback for empty single-line text fields / password fields / search fields
        if role == (kAXTextFieldRole as String) || role == (kAXComboBoxRole as String) || subrole == "AXSecureTextField" || subrole == (kAXSearchFieldSubrole as String) {
            if let frameAX = copyElementFrameAX(element),
               frameAX.width > 10, frameAX.height > 10, frameAX.height < 120 {
                let caretHeight = min(max(frameAX.height - 8, 14), 24)
                let caretY = frameAX.origin.y + (frameAX.height - caretHeight) / 2.0
                let caretX = isRTL ? (frameAX.maxX - 10) : (frameAX.minX + 10)
                let fallbackAX = CGRect(x: caretX, y: caretY, width: 2.5, height: caretHeight)
                if let cocoaRect = convertAXToCocoa(fallbackAX) {
                    return CaretResult(rect: cocoaRect, isExact: false)
                }
            }
        }

        return nil
    }

    // MARK: - AX Helpers

    private func isElementEditable(_ element: AXUIElement, role: String) -> Bool {
        if role == (kAXTextFieldRole as String) || role == (kAXTextAreaRole as String) || role == (kAXComboBoxRole as String) {
            return true
        }
        var settable = DarwinBoolean(false)
        if AXUIElementIsAttributeSettable(element, kAXValueAttribute as CFString, &settable) == .success {
            return settable.boolValue
        }
        return false
    }

    private func hasAttribute(_ element: AXUIElement, attribute: String) -> Bool {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success && value != nil
    }

    private func copyStringAttribute(_ element: AXUIElement, attribute: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value as? String
    }

    private func copyCFRangeAttribute(_ element: AXUIElement, attribute: String) -> CFRange? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
              let axValue = value else { return nil }
        var range = CFRange(location: 0, length: 0)
        guard AXValueGetValue(axValue as! AXValue, .cfRange, &range) else { return nil }
        return range
    }

    private func boundsForRange(_ element: AXUIElement, range: CFRange) -> CGRect? {
        var mutableRange = range
        guard let rangeValue = AXValueCreate(.cfRange, &mutableRange) else { return nil }
        var boundsRef: CFTypeRef?
        let err = AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXBoundsForRangeParameterizedAttribute as CFString,
            rangeValue,
            &boundsRef
        )
        guard err == .success, let boundsRef else { return nil }
        var rect = CGRect.zero
        guard AXValueGetValue(boundsRef as! AXValue, .cgRect, &rect) else { return nil }
        return rect
    }

    private func copyElementFrameAX(_ element: AXUIElement) -> CGRect? {
        var posRef: CFTypeRef?
        var sizeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &posRef) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeRef) == .success,
              let posRef, let sizeRef else { return nil }
        var pos = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(posRef as! AXValue, .cgPoint, &pos),
              AXValueGetValue(sizeRef as! AXValue, .cgSize, &size) else { return nil }
        return CGRect(origin: pos, size: size)
    }

    private func isValidCaretRect(_ rect: CGRect) -> Bool {
        guard !rect.origin.x.isNaN, !rect.origin.y.isNaN,
              !rect.size.width.isNaN, !rect.size.height.isNaN,
              rect.origin.x.isFinite, rect.origin.y.isFinite else { return false }
        // Reject zero/empty rects or absurdly tall rects
        if rect.origin == .zero && rect.size == .zero { return false }
        if rect.height < 4 || rect.height > 180 { return false }
        return true
    }

    private func normalizeCaretWidth(_ rect: CGRect) -> CGRect {
        let w = max(rect.width, 2.5)
        return CGRect(x: rect.origin.x, y: rect.origin.y, width: min(w, 4.0), height: rect.height)
    }

    private func convertAXToCocoa(_ axRect: CGRect) -> CGRect? {
        guard let primaryScreen = NSScreen.screens.first else { return nil }
        let primaryHeight = primaryScreen.frame.height
        let cocoaY = primaryHeight - axRect.origin.y - axRect.size.height
        let cocoaRect = CGRect(x: axRect.origin.x, y: cocoaY, width: axRect.size.width, height: axRect.size.height)

        // Ensure rect intersects at least one active display
        let isOnSomeScreen = NSScreen.screens.contains { $0.frame.insetBy(dx: -40, dy: -40).intersects(cocoaRect) }
        return isOnSomeScreen ? cocoaRect : nil
    }
}
