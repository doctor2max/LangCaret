import Foundation
import AppKit

final class CaretOverlayPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 80, height: 60),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        self.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.statusWindow)))
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = false
        self.ignoresMouseEvents = true
        self.isReleasedWhenClosed = false
        self.hidesOnDeactivate = false
    }
}

final class CaretIndicatorView: NSView {
    var language: LanguageInfo = InputSourceMonitor.detectCurrentLanguage() {
        didSet { needsDisplay = true }
    }
    var displayMode: DisplayMode = .caretAndBubble {
        didSet { needsDisplay = true }
    }
    var badgePosition: BadgePosition = .above {
        didSet { needsDisplay = true }
    }
    /// Local rect of the caret within this view's bounds
    var localCaretRect: CGRect = .zero {
        didSet { needsDisplay = true }
    }
    var isToastOnly: Bool = false {
        didSet { needsDisplay = true }
    }

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(bounds)

        if isToastOnly {
            drawGlassBubble(in: bounds.insetBy(dx: 6, dy: 6), showEmoji: true)
            return
        }

        switch displayMode {
        case .coloredCaret:
            drawColoredCaret(in: localCaretRect)

        case .caretAndBubble:
            drawColoredCaret(in: localCaretRect)
            let bubbleRect = badgeRect(size: CGSize(width: 30, height: 18))
            drawGlassBubble(in: bubbleRect, showEmoji: false)

        case .glassBubble:
            let bubbleRect = badgeRect(size: CGSize(width: 34, height: 20))
            drawGlassBubble(in: bubbleRect, showEmoji: false)

        case .emoji:
            let emojiRect = badgeRect(size: CGSize(width: 24, height: 22))
            drawEmojiBadge(in: emojiRect)
        }
    }

    private func badgeRect(size: CGSize) -> CGRect {
        switch badgePosition {
        case .above:
            let x = localCaretRect.midX - size.width / 2.0
            let y = localCaretRect.maxY + 4.0
            return CGRect(x: x, y: y, width: size.width, height: size.height)
        case .beside:
            let x = language.isRTL ? (localCaretRect.minX - size.width - 5.0) : (localCaretRect.maxX + 5.0)
            let y = localCaretRect.midY - size.height / 2.0
            return CGRect(x: x, y: y, width: size.width, height: size.height)
        }
    }

    private func drawColoredCaret(in rect: CGRect) {
        guard rect.height > 2 else { return }
        NSGraphicsContext.saveGraphicsState()

        let barRect = CGRect(
            x: rect.midX - 1.5,
            y: rect.origin.y - 1.0,
            width: 3.0,
            height: rect.height + 2.0
        )

        // Soft colored glow
        let glow = NSShadow()
        glow.shadowColor = language.accentColor.withAlphaComponent(0.75)
        glow.shadowBlurRadius = 5.0
        glow.shadowOffset = .zero
        glow.set()

        let path = NSBezierPath(roundedRect: barRect, xRadius: 1.5, yRadius: 1.5)
        language.accentColor.withAlphaComponent(0.96).setFill()
        path.fill()

        // Crisp inner bright highlight line
        let innerRect = barRect.insetBy(dx: 0.75, dy: 1.0)
        if innerRect.width > 0.5 && innerRect.height > 2 {
            let innerPath = NSBezierPath(roundedRect: innerRect, xRadius: 0.75, yRadius: 0.75)
            NSColor.white.withAlphaComponent(0.35).setFill()
            innerPath.fill()
        }

        NSGraphicsContext.restoreGraphicsState()
    }

    private func drawGlassBubble(in rect: CGRect, showEmoji: Bool) {
        NSGraphicsContext.saveGraphicsState()

        let radius = rect.height / 2.0
        let pillPath = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)

        // Soft elevation shadow
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.22)
        shadow.shadowBlurRadius = 6.0
        shadow.shadowOffset = NSSize(width: 0, height: -1.5)
        shadow.set()

        // Semi-transparent tinted glass fill
        language.accentColor.withAlphaComponent(0.78).setFill()
        pillPath.fill()

        NSGraphicsContext.restoreGraphicsState()

        // Crisp subtle glass border
        NSGraphicsContext.saveGraphicsState()
        NSColor.white.withAlphaComponent(0.45).setStroke()
        pillPath.lineWidth = 1.0
        pillPath.stroke()

        // Centered label
        let text = showEmoji ? "\(language.emoji) \(language.code)" : language.code
        let fontSize: CGFloat = showEmoji ? 12.0 : (language.category == .arabic ? 12.0 : 10.5)
        let font = NSFont.systemFont(ofSize: fontSize, weight: .bold)

        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center

        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.white,
            .paragraphStyle: paragraph
        ]

        let attrStr = NSAttributedString(string: text, attributes: attrs)
        let textSize = attrStr.size()
        let textY = rect.origin.y + (rect.height - textSize.height) / 2.0 + (language.category == .arabic ? 0.5 : 0.0)
        let textRect = CGRect(x: rect.origin.x, y: textY, width: rect.width, height: textSize.height)
        attrStr.draw(in: textRect)

        NSGraphicsContext.restoreGraphicsState()
    }

    private func drawEmojiBadge(in rect: CGRect) {
        NSGraphicsContext.saveGraphicsState()

        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
        shadow.shadowBlurRadius = 4.0
        shadow.shadowOffset = NSSize(width: 0, height: -1.0)
        shadow.set()

        let font = NSFont.systemFont(ofSize: 15.0)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .paragraphStyle: paragraph
        ]

        let attrStr = NSAttributedString(string: language.emoji, attributes: attrs)
        let size = attrStr.size()
        let drawRect = CGRect(
            x: rect.origin.x,
            y: rect.origin.y + (rect.height - size.height) / 2.0,
            width: rect.width,
            height: size.height
        )
        attrStr.draw(in: drawRect)

        NSGraphicsContext.restoreGraphicsState()
    }
}

final class OverlayController {
    private let panel: CaretOverlayPanel
    private let indicatorView: CaretIndicatorView
    private var hideTimer: Timer?
    private var isVisible = false

    init() {
        self.panel = CaretOverlayPanel()
        self.indicatorView = CaretIndicatorView(frame: panel.contentView?.bounds ?? .zero)
        self.indicatorView.autoresizingMask = [.width, .height]
        self.panel.contentView = indicatorView
    }

    func showAtCaret(_ caretRect: CGRect, language: LanguageInfo, settings: AppSettings, autoHideAfter: TimeInterval? = nil) {
        hideTimer?.invalidate()
        hideTimer = nil

        let paddingX: CGFloat = 46.0
        let paddingTop: CGFloat = 34.0
        let paddingBottom: CGFloat = 12.0

        let panelFrame = CGRect(
            x: caretRect.origin.x - paddingX,
            y: caretRect.origin.y - paddingBottom,
            width: caretRect.width + paddingX * 2.0,
            height: caretRect.height + paddingTop + paddingBottom
        )

        indicatorView.isToastOnly = false
        indicatorView.language = language
        indicatorView.displayMode = settings.displayMode
        indicatorView.badgePosition = settings.badgePosition
        indicatorView.localCaretRect = CGRect(
            x: paddingX,
            y: paddingBottom,
            width: caretRect.width,
            height: caretRect.height
        )

        panel.setFrame(panelFrame, display: true)
        if !isVisible {
            panel.alphaValue = 1.0
            panel.orderFrontRegardless()
            isVisible = true
        } else {
            panel.alphaValue = 1.0
        }

        if let delay = autoHideAfter {
            hideTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
                self?.hide(animated: true)
            }
        }
    }

    func showToastNearMouse(language: LanguageInfo) {
        hideTimer?.invalidate()
        hideTimer = nil

        let mouseLoc = NSEvent.mouseLocation
        let toastWidth: CGFloat = 76.0
        let toastHeight: CGFloat = 36.0

        let panelFrame = CGRect(
            x: mouseLoc.x + 14.0,
            y: mouseLoc.y + 14.0,
            width: toastWidth,
            height: toastHeight
        )

        indicatorView.isToastOnly = true
        indicatorView.language = language
        panel.setFrame(panelFrame, display: true)
        panel.alphaValue = 1.0
        panel.orderFrontRegardless()
        isVisible = true

        hideTimer = Timer.scheduledTimer(withTimeInterval: 1.1, repeats: false) { [weak self] _ in
            self?.hide(animated: true)
        }
    }

    func hide(animated: Bool = false) {
        hideTimer?.invalidate()
        hideTimer = nil
        guard isVisible else { return }
        isVisible = false

        if animated {
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.18
                panel.animator().alphaValue = 0.0
            }, completionHandler: { [weak self] in
                if self?.isVisible == false {
                    self?.panel.orderOut(nil)
                }
            })
        } else {
            panel.orderOut(nil)
        }
    }
}
