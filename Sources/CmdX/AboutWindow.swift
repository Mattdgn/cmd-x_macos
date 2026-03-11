import Cocoa

final class AboutWindow: NSWindow {

    init() {
        let width: CGFloat = 280
        let height: CGFloat = 200

        super.init(
            contentRect: NSRect(x: 0, y: 0, width: width, height: height),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        titlebarAppearsTransparent = true
        titleVisibility = .hidden
        isMovableByWindowBackground = true
        center()
        isReleasedWhenClosed = false

        contentView = buildContent(width: width, height: height)
    }

    private func buildContent(width: CGFloat, height: CGFloat) -> NSView {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: width, height: height))

        // ── Icon ────────────────────────────────────────────────────
        let iconSize: CGFloat = 40
        let iconConfig = NSImage.SymbolConfiguration(
            pointSize: iconSize, weight: .light
        ).applying(
            NSImage.SymbolConfiguration(paletteColors: [.labelColor])
        )
        let iconView = NSImageView(frame: NSRect(
            x: (width - iconSize) / 2, y: height - 72,
            width: iconSize, height: iconSize
        ))
        if let img = NSImage(
            systemSymbolName: "scissors",
            accessibilityDescription: nil
        )?.withSymbolConfiguration(iconConfig) {
            iconView.image = img
        }
        root.addSubview(iconView)

        // ── Title ───────────────────────────────────────────────────
        let title = NSTextField(labelWithString: "CmdX")
        title.font = .systemFont(ofSize: 18, weight: .bold)
        title.textColor = .labelColor
        title.alignment = .center
        title.frame = NSRect(x: 0, y: height - 108, width: width, height: 24)
        root.addSubview(title)

        // ── Version ─────────────────────────────────────────────────
        let version = Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "1.0"
        let versionLabel = NSTextField(labelWithString: "Version \(version)")
        versionLabel.font = .systemFont(ofSize: 11)
        versionLabel.textColor = .tertiaryLabelColor
        versionLabel.alignment = .center
        versionLabel.frame = NSRect(x: 0, y: height - 128, width: width, height: 16)
        root.addSubview(versionLabel)

        // ── License ─────────────────────────────────────────────────
        let license = NSTextField(labelWithString: "Open Source — MIT License")
        license.font = .systemFont(ofSize: 11)
        license.textColor = .secondaryLabelColor
        license.alignment = .center
        license.frame = NSRect(x: 0, y: 24, width: width, height: 16)
        root.addSubview(license)

        return root
    }
}
