# LangCaret

**macOS 13.0+** · **Native Swift & AppKit** · **Zero Dependencies** · **MIT License**

A lightweight, native macOS menu bar app that displays your current keyboard input language **right at the text cursor (caret)** — using a color-coded caret bar, a semi-transparent glass bubble, or a compact emoji badge.

<p align="center">
  <img src="assets/preview.svg" alt="LangCaret Preview" width="820"/>
</p>

## Features

- **Instant Color-Coded Caret**:
  - **English** → Vivid Blue (`EN` / 🇺🇸 / 🇬🇧)
  - **Arabic** → Vivid Red (`ع` / 🇵🇸) with RTL-aware positioning
  - **Other Languages** → Vivid Green (`FR`, `DE`, `RU`, `ES`, `TR`, `ZH`, `JA`, `KO`, and more)
- **4 Switchable Display Modes** (from the Menu Bar):
  1. **Colored Caret + Glass Bubble** *(default)*
  2. **Colored Caret Only** (glowing vertical bar over the insertion point)
  3. **Semi-Transparent Glass Bubble Only** (compact language code pill)
  4. **Small Emoji Badge** (flag/symbol beside or above the caret)
- **Flexible Visibility**: Keep it visible continuously while typing, or show it briefly only when switching languages.
- **Broad App Support**: Uses macOS Accessibility API (`AXUIElement`) and automatically enables `AXEnhancedUserInterface` for Chromium and Electron apps (Chrome, Arc, Brave, VS Code, Cursor, Slack, Obsidian, Notion).
- **Zero Dependencies & Tiny Footprint**: Pure Swift + AppKit + Carbon `TIS` APIs, running cleanly in the menu bar (`LSUIElement = true`) with no Dock icon.

## Build & Run

Requires **macOS 13.0+** and **Xcode Command Line Tools** (`swiftc`).

```bash
chmod +x build.sh
./build.sh
open LangCaret.app
```

To package a `.zip` archive ready for GitHub Releases:

```bash
./build.sh --zip
```

### Granting Accessibility Permission

Because LangCaret tracks the active text caret across apps, macOS requires Accessibility permission:

1. Launch `LangCaret.app`.
2. Open **System Settings → Privacy & Security → Accessibility** (or click the prompt directly from the LangCaret menu bar icon).
3. Enable **LangCaret**.

## Project Structure

```text
LangCaret/
├── Sources/
│   ├── main.swift               # App entry point (menu bar accessory policy)
│   ├── AppDelegate.swift        # Menu bar UI, event monitors & caret polling loop
│   ├── InputSourceMonitor.swift # Carbon TIS keyboard layout observer & language mapping
│   ├── CaretTracker.swift       # AXUIElement caret bounds & AX-to-Cocoa coordinate mapping
│   ├── OverlayWindow.swift      # Click-through NSPanel & custom CoreGraphics rendering
│   └── Settings.swift           # UserDefaults-backed display & behavior preferences
├── assets/
│   └── preview.svg              # Visual showcase for README
├── .github/workflows/
│   └── build.yml                # Automated macOS CI build
├── build.sh                     # One-command Swift compiler & .app bundler
├── CONTRIBUTING.md
└── LICENSE
```

## العربية — نبذة سريعة

**LangCaret** هو تطبيق ماك خفيف ومجاني يعمل من شريط القوائم العلوي، يضيف لمؤشر الكتابة (المسطرة العمودية) إشارة فورية للغة الكتابة الحالية حتى لا تكتب بلغة خاطئة أبداً:

- **الإنجليزية**: مؤشر **أزرق** (`EN` / 🇺🇸).
- **العربية**: مؤشر **أحمر** (`ع` / 🇵🇸) مع دعم اتجاه الكتابة من اليمين لليسار (RTL).
- **أي لغة أخرى**: مؤشر **أخضر** مع رمز اللغة وعلمها تلقائياً.
- **4 أنماط عرض**: مؤشر ملوّن + فقاعة شفافة، مؤشر ملوّن فقط، فقاعة شبه شفافة فقط، أو إيموجي صغير فوق المؤشر أو بجانبه.

### التثبيت والتشغيل السريع

```bash
chmod +x build.sh
./build.sh
open LangCaret.app
```

بعد التشغيل الأول، امنح التطبيق صلاحية **إمكانية الوصول (Accessibility)** من:
**System Settings ← Privacy & Security ← Accessibility**.

## License

Released under the [MIT License](LICENSE).
