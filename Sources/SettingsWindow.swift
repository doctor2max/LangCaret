import Foundation
import AppKit

final class SettingsWindowController: NSWindowController {
    private let settings = AppSettings.shared
    private var languages: [LanguageInfo] = []
    private var colorWellsBySourceID: [String: NSColorWell] = [:]
    private var fallbackColorWell: NSColorWell?
    private var languagesStack: NSStackView?

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 480),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "إعدادات LangCaret — تخصيص ألوان اللغات"
        window.center()
        window.isReleasedWhenClosed = false
        super.init(window: window)
        buildUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func showWindowAndRefresh() {
        rebuildLanguageRows()
        NSApp.activate(ignoringOtherApps: true)
        window?.center()
        window?.makeKeyAndOrderFront(nil)
    }

    private func buildUI() {
        guard let contentView = window?.contentView else { return }

        let root = NSStackView()
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 14
        root.edgeInsets = NSEdgeInsets(top: 20, left: 22, bottom: 18, right: 22)
        root.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(root)

        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: contentView.topAnchor),
            root.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            root.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            root.trailingAnchor.constraint(equalTo: contentView.trailingAnchor)
        ])

        // Header
        let titleLabel = makeLabel("تخصيص لون كل لغة", size: 17, weight: .bold)
        let subtitleLabel = makeLabel("اختر اللون المناسب لكل لغة لوحة مفاتيح مثبّتة على جهازك. التغييرات تُطبّق فوراً.", size: 12, weight: .regular, color: .secondaryLabelColor)
        subtitleLabel.lineBreakMode = .byWordWrapping
        subtitleLabel.maximumNumberOfLines = 2
        root.addArrangedSubview(titleLabel)
        root.addArrangedSubview(subtitleLabel)

        // Scrollable list of installed keyboard languages
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.borderType = .bezelBorder
        scrollView.drawsBackground = true
        scrollView.backgroundColor = NSColor.controlBackgroundColor
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.heightAnchor.constraint(equalToConstant: 230).isActive = true
        scrollView.widthAnchor.constraint(equalToConstant: 416).isActive = true

        let listContainer = NSStackView()
        listContainer.orientation = .vertical
        listContainer.alignment = .leading
        listContainer.spacing = 8
        listContainer.edgeInsets = NSEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        listContainer.translatesAutoresizingMaskIntoConstraints = false

        let clipView = NSClipView()
        clipView.documentView = listContainer
        scrollView.contentView = clipView
        listContainer.widthAnchor.constraint(equalTo: clipView.widthAnchor).isActive = true

        self.languagesStack = listContainer
        root.addArrangedSubview(scrollView)

        // Fallback color for any other language
        let fallbackRow = NSStackView()
        fallbackRow.orientation = .horizontal
        fallbackRow.alignment = .centerY
        fallbackRow.spacing = 10
        fallbackRow.translatesAutoresizingMaskIntoConstraints = false
        fallbackRow.widthAnchor.constraint(equalToConstant: 416).isActive = true

        let fallbackLabel = makeLabel("🌐  لون افتراضي لأي لغة أخرى:", size: 13, weight: .medium)
        let fbWell = NSColorWell()
        fbWell.color = settings.fallbackOtherColor
        fbWell.target = self
        fbWell.action = #selector(fallbackColorChanged(_:))
        fbWell.translatesAutoresizingMaskIntoConstraints = false
        fbWell.widthAnchor.constraint(equalToConstant: 48).isActive = true
        fbWell.heightAnchor.constraint(equalToConstant: 26).isActive = true
        self.fallbackColorWell = fbWell

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        fallbackRow.addArrangedSubview(fallbackLabel)
        fallbackRow.addArrangedSubview(spacer)
        fallbackRow.addArrangedSubview(fbWell)
        root.addArrangedSubview(fallbackRow)

        // Divider
        let sep = NSBox()
        sep.boxType = .separator
        sep.translatesAutoresizingMaskIntoConstraints = false
        sep.widthAnchor.constraint(equalToConstant: 416).isActive = true
        root.addArrangedSubview(sep)

        // Bottom buttons row
        let bottomRow = NSStackView()
        bottomRow.orientation = .horizontal
        bottomRow.alignment = .centerY
        bottomRow.spacing = 10
        bottomRow.translatesAutoresizingMaskIntoConstraints = false
        bottomRow.widthAnchor.constraint(equalToConstant: 416).isActive = true

        let resetBtn = NSButton(title: "استعادة الألوان الافتراضية", target: self, action: #selector(resetDefaults))
        resetBtn.bezelStyle = .rounded

        let refreshBtn = NSButton(title: "تحديث اللغات", target: self, action: #selector(refreshLanguages))
        refreshBtn.bezelStyle = .rounded

        let bottomSpacer = NSView()
        bottomSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let closeBtn = NSButton(title: "تم", target: self, action: #selector(closeSettings))
        closeBtn.bezelStyle = .rounded
        closeBtn.keyEquivalent = "\r"

        bottomRow.addArrangedSubview(resetBtn)
        bottomRow.addArrangedSubview(refreshBtn)
        bottomRow.addArrangedSubview(bottomSpacer)
        bottomRow.addArrangedSubview(closeBtn)
        root.addArrangedSubview(bottomRow)

        rebuildLanguageRows()
    }

    private func rebuildLanguageRows() {
        guard let stack = languagesStack else { return }
        for view in stack.arrangedSubviews {
            stack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        colorWellsBySourceID.removeAll()

        languages = InputSourceMonitor.listEnabledKeyboardInputSources()

        for (index, lang) in languages.enumerated() {
            let row = NSStackView()
            row.orientation = .horizontal
            row.alignment = .centerY
            row.spacing = 10
            row.translatesAutoresizingMaskIntoConstraints = false
            row.widthAnchor.constraint(equalToConstant: 384).isActive = true

            let badge = makeLabel("\(lang.emoji)  \(lang.localizedName)  (\(lang.code))", size: 13, weight: .semibold)
            let spacer = NSView()
            spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

            let well = NSColorWell()
            well.color = settings.color(for: lang)
            well.tag = index
            well.target = self
            well.action = #selector(languageColorChanged(_:))
            well.translatesAutoresizingMaskIntoConstraints = false
            well.widthAnchor.constraint(equalToConstant: 48).isActive = true
            well.heightAnchor.constraint(equalToConstant: 26).isActive = true

            colorWellsBySourceID[lang.sourceID] = well

            row.addArrangedSubview(badge)
            row.addArrangedSubview(spacer)
            row.addArrangedSubview(well)
            stack.addArrangedSubview(row)
        }

        fallbackColorWell?.color = settings.fallbackOtherColor
    }

    private func makeLabel(_ text: String, size: CGFloat, weight: NSFont.Weight, color: NSColor = .labelColor) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = NSFont.systemFont(ofSize: size, weight: weight)
        label.textColor = color
        return label
    }

    // MARK: - Actions

    @objc private func languageColorChanged(_ sender: NSColorWell) {
        let idx = sender.tag
        guard idx >= 0 && idx < languages.count else { return }
        let lang = languages[idx]
        settings.setColor(sender.color, forSourceID: lang.sourceID)
    }

    @objc private func fallbackColorChanged(_ sender: NSColorWell) {
        settings.fallbackOtherColor = sender.color
    }

    @objc private func resetDefaults() {
        settings.resetColorsToDefaults()
        rebuildLanguageRows()
    }

    @objc private func refreshLanguages() {
        rebuildLanguageRows()
    }

    @objc private func closeSettings() {
        NSColorPanel.shared.orderOut(nil)
        window?.orderOut(nil)
    }
}
