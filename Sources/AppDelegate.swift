import Foundation
import AppKit
import ApplicationServices

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let inputMonitor = InputSourceMonitor()
    private let caretTracker = CaretTracker()
    private let overlay = OverlayController()
    private let settings = AppSettings.shared
    private lazy var settingsWindowController = SettingsWindowController()

    private var pollTimer: Timer?
    private var keyMonitor: Any?
    private var mouseMonitor: Any?
    private var lastSwitchTimestamp: Date = .distantPast
    private var lastCaretResult: CaretResult?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        setupObservers()

        // Prompt for Accessibility permission on first launch if not granted
        if !CaretTracker.isAccessibilityTrusted(prompt: true) {
            updateMenu()
        }

        startTracking()
    }

    func applicationWillTerminate(_ notification: Notification) {
        pollTimer?.invalidate()
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
    }

    // MARK: - Menu Bar Setup

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        updateStatusButton()
        updateMenu()
    }

    private func updateStatusButton() {
        guard let button = statusItem.button else { return }
        let lang = inputMonitor.currentLanguage

        let title = NSAttributedString(
            string: " \(lang.code)",
            attributes: [
                .font: NSFont.systemFont(ofSize: 12, weight: .semibold),
                .foregroundColor: settings.isEnabled ? NSColor.labelColor : NSColor.tertiaryLabelColor
            ]
        )

        // Draw colored dot icon
        let dotSize: CGFloat = 9.0
        let image = NSImage(size: NSSize(width: dotSize, height: dotSize), flipped: false) { rect in
            let color = self.settings.isEnabled ? lang.accentColor : NSColor.systemGray
            color.setFill()
            NSBezierPath(ovalIn: rect.insetBy(dx: 0.5, dy: 0.5)).fill()
            return true
        }
        image.isTemplate = false

        button.image = image
        button.imagePosition = .imageLeading
        button.attributedTitle = title
        button.toolTip = "LangCaret — \(lang.localizedName) (\(lang.hexSummary))"
    }

    private func updateMenu() {
        let menu = NSMenu()
        let lang = inputMonitor.currentLanguage
        let trusted = CaretTracker.isAccessibilityTrusted(prompt: false)

        // Header status
        let statusTitle = "اللغة الحالية: \(lang.emoji) \(lang.localizedName) (\(lang.hexSummary))"
        let headerItem = NSMenuItem(title: statusTitle, action: nil, keyEquivalent: "")
        headerItem.isEnabled = false
        menu.addItem(headerItem)

        if !trusted {
            let permItem = NSMenuItem(
                title: "⚠️ منح صلاحية إمكانية الوصول (Accessibility)...",
                action: #selector(openAccessibilitySettings),
                keyEquivalent: ""
            )
            permItem.target = self
            menu.addItem(permItem)
        }

        menu.addItem(.separator())

        // Color Settings Window
        let colorSettingsItem = NSMenuItem(
            title: "🎨 الإعدادات وتخصيص ألوان اللغات...",
            action: #selector(openColorSettings),
            keyEquivalent: ","
        )
        colorSettingsItem.target = self
        menu.addItem(colorSettingsItem)

        // Enable / Pause toggle
        let toggleItem = NSMenuItem(
            title: settings.isEnabled ? "إيقاف المؤشر مؤقتاً" : "تفعيل المؤشر",
            action: #selector(toggleEnabled),
            keyEquivalent: "p"
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        menu.addItem(.separator())

        // Display Modes
        let modeHeader = NSMenuItem(title: "نمط العرض:", action: nil, keyEquivalent: "")
        modeHeader.isEnabled = false
        menu.addItem(modeHeader)

        for mode in DisplayMode.allCases {
            let item = NSMenuItem(title: mode.arabicTitle, action: #selector(selectDisplayMode(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode.rawValue
            item.state = (settings.displayMode == mode) ? .on : .off
            menu.addItem(item)
        }

        menu.addItem(.separator())

        // Visibility Modes
        let visHeader = NSMenuItem(title: "توقيت الظهور:", action: nil, keyEquivalent: "")
        visHeader.isEnabled = false
        menu.addItem(visHeader)

        for vis in VisibilityMode.allCases {
            let item = NSMenuItem(title: vis.arabicTitle, action: #selector(selectVisibilityMode(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = vis.rawValue
            item.state = (settings.visibilityMode == vis) ? .on : .off
            menu.addItem(item)
        }

        menu.addItem(.separator())

        // Badge Position
        let posHeader = NSMenuItem(title: "موضع الفقاعة / الإيموجي:", action: nil, keyEquivalent: "")
        posHeader.isEnabled = false
        menu.addItem(posHeader)

        for pos in BadgePosition.allCases {
            let item = NSMenuItem(title: pos.arabicTitle, action: #selector(selectBadgePosition(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = pos.rawValue
            item.state = (settings.badgePosition == pos) ? .on : .off
            menu.addItem(item)
        }

        menu.addItem(.separator())

        // Mouse toast option
        let toastItem = NSMenuItem(
            title: "إظهار فقاعة قرب الماوس عند التبديل خارج حقول الكتابة",
            action: #selector(toggleMouseToast),
            keyEquivalent: ""
        )
        toastItem.target = self
        toastItem.state = settings.showMouseToastWhenNoCaret ? .on : .off
        menu.addItem(toastItem)

        menu.addItem(.separator())

        // Quit
        let quitItem = NSMenuItem(title: "إنهاء LangCaret", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    // MARK: - Observers & Tracking

    private func setupObservers() {
        inputMonitor.onLanguageChanged = { [weak self] lang in
            guard let self else { return }
            self.lastSwitchTimestamp = Date()
            self.updateStatusButton()
            self.updateMenu()

            guard self.settings.isEnabled else { return }

            if let caret = self.caretTracker.getFocusedCaretRect(isRTL: lang.isRTL) {
                let autoHide: TimeInterval? = (self.settings.visibilityMode == .onSwitchOnly) ? 1.5 : nil
                self.overlay.showAtCaret(caret.rect, language: lang, settings: self.settings, autoHideAfter: autoHide)
            } else if self.settings.showMouseToastWhenNoCaret {
                self.overlay.showToastNearMouse(language: lang)
            }
        }

        settings.onSettingsChanged = { [weak self] in
            guard let self else { return }
            self.updateStatusButton()
            self.updateMenu()
            if !self.settings.isEnabled {
                self.overlay.hide(animated: false)
            } else {
                self.tickCaret(force: true)
            }
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(activeAppDidChange),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
    }

    private func startTracking() {
        caretTracker.enableEnhancedUIForFrontmostApp()

        // Smooth responsive polling (45ms) for caret tracking
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.045, repeats: true) { [weak self] _ in
            self?.tickCaret(force: false)
        }
        RunLoop.main.add(pollTimer!, forMode: .common)

        // Immediate update on typing / clicking
        keyMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.015) {
                self?.inputMonitor.refresh(forceNotify: false)
                self?.tickCaret(force: false)
            }
        }

        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseUp, .leftMouseDragged]) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
                self?.tickCaret(force: true)
            }
        }
    }

    @objc private func activeAppDidChange() {
        caretTracker.enableEnhancedUIForFrontmostApp()
        inputMonitor.refresh(forceNotify: false)
        updateStatusButton()
        updateMenu()
        tickCaret(force: true)
    }

    private func tickCaret(force: Bool) {
        guard settings.isEnabled else {
            overlay.hide(animated: false)
            return
        }

        // In "onSwitchOnly" mode, only keep visible within 1.5s of a switch
        if settings.visibilityMode == .onSwitchOnly {
            if Date().timeIntervalSince(lastSwitchTimestamp) > 1.5 {
                return
            }
        }

        let lang = inputMonitor.currentLanguage
        if let result = caretTracker.getFocusedCaretRect(isRTL: lang.isRTL) {
            if force || result != lastCaretResult {
                lastCaretResult = result
                let autoHide: TimeInterval? = (settings.visibilityMode == .onSwitchOnly) ? 1.5 : nil
                overlay.showAtCaret(result.rect, language: lang, settings: settings, autoHideAfter: autoHide)
            }
        } else {
            if lastCaretResult != nil {
                lastCaretResult = nil
                // Don't interrupt a mouse switch toast if just switched
                if Date().timeIntervalSince(lastSwitchTimestamp) > 1.2 {
                    overlay.hide(animated: false)
                }
            }
        }
    }

    // MARK: - Actions

    @objc private func openColorSettings() {
        settingsWindowController.showWindowAndRefresh()
    }

    @objc private func toggleEnabled() {
        settings.isEnabled.toggle()
    }

    @objc private func selectDisplayMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let mode = DisplayMode(rawValue: raw) else { return }
        settings.displayMode = mode
    }

    @objc private func selectVisibilityMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let mode = VisibilityMode(rawValue: raw) else { return }
        settings.visibilityMode = mode
    }

    @objc private func selectBadgePosition(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let pos = BadgePosition(rawValue: raw) else { return }
        settings.badgePosition = pos
    }

    @objc private func toggleMouseToast() {
        settings.showMouseToastWhenNoCaret.toggle()
    }

    @objc private func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}
