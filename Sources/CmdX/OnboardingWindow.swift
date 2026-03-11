import Cocoa
import ServiceManagement

final class OnboardingWindow: NSWindow {

    private var onOpenSettings: (() -> Void)?
    private var onDone: (() -> Void)?

    private let w: CGFloat = 360

    init(onOpenSettings: @escaping () -> Void, onDone: @escaping () -> Void) {
        self.onOpenSettings = onOpenSettings
        self.onDone = onDone

        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 300),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        titlebarAppearsTransparent = true
        titleVisibility = .hidden
        isMovableByWindowBackground = true
        center()
        isReleasedWhenClosed = false

        showPermissionPhase()
    }

    // MARK: – Phase 1

    func showPermissionPhase() {
        let h: CGFloat = 300
        resize(h)
        let root = view(h)
        let pad: CGFloat = 36
        var y: CGFloat = h - 60

        y -= 26
        let title = label("CmdX", size: 20, weight: .bold, color: .labelColor)
        title.frame = NSRect(x: pad, y: y, width: w - pad * 2, height: 26)
        root.addSubview(title)

        y -= 20
        let sub = label("Cut & paste files in Finder.", size: 13, weight: .regular, color: .secondaryLabelColor)
        sub.frame = NSRect(x: pad, y: y, width: w - pad * 2, height: 18)
        root.addSubview(sub)

        y -= 36
        let step1 = label("1. Open System Settings → Input Monitoring", size: 12, weight: .regular, color: .tertiaryLabelColor)
        step1.frame = NSRect(x: pad, y: y, width: w - pad * 2, height: 16)
        root.addSubview(step1)

        y -= 20
        let step2 = label("2. Enable CmdX", size: 12, weight: .regular, color: .tertiaryLabelColor)
        step2.frame = NSRect(x: pad, y: y, width: w - pad * 2, height: 16)
        root.addSubview(step2)

        let btn = NSButton(title: "Open Settings", target: self, action: #selector(openSettingsTapped))
        btn.bezelStyle = .rounded
        btn.controlSize = .large
        btn.keyEquivalent = "\r"
        btn.frame = NSRect(x: pad, y: 24, width: w - pad * 2, height: 36)
        root.addSubview(btn)

        animateSwap(root)
    }

    // MARK: – Phase 2

    func showWelcomePhase() {
        let h: CGFloat = 380
        resize(h)
        let root = view(h)
        let pad: CGFloat = 36
        let inner = w - pad * 2
        var y: CGFloat = h - 60

        // ── Header ──────────────────────────────────────────────────
        y -= 26
        let title = label("You're all set", size: 20, weight: .bold, color: .labelColor)
        title.frame = NSRect(x: pad, y: y, width: inner, height: 26)
        root.addSubview(title)

        y -= 20
        let sub = label("CmdX is running in your menu bar.", size: 13, weight: .regular, color: .secondaryLabelColor)
        sub.frame = NSRect(x: pad, y: y, width: inner, height: 18)
        root.addSubview(sub)

        // ── Settings ────────────────────────────────────────────────
        y -= 36

        // Launch at Login
        let lal = label("Launch at Login", size: 13, weight: .regular, color: .labelColor)
        lal.frame = NSRect(x: pad, y: y, width: 200, height: 18)
        root.addSubview(lal)
        let lalToggle = NSButton(checkboxWithTitle: "", target: self, action: #selector(toggleLaunchAtLogin(_:)))
        lalToggle.state = SMAppService.mainApp.status == .enabled ? .on : .off
        lalToggle.frame = NSRect(x: w - pad - 20, y: y, width: 18, height: 18)
        root.addSubview(lalToggle)

        y -= 28

        let snd = label("Sound", size: 13, weight: .regular, color: .labelColor)
        snd.frame = NSRect(x: pad, y: y, width: 200, height: 18)
        root.addSubview(snd)
        let sndToggle = NSButton(checkboxWithTitle: "", target: self, action: #selector(toggleSound(_:)))
        sndToggle.state = UserDefaults.standard.bool(forKey: "soundEnabled") ? .on : .off
        sndToggle.frame = NSRect(x: w - pad - 20, y: y, width: 18, height: 18)
        root.addSubview(sndToggle)

        y -= 28

        let ac = label("Auto-cancel", size: 13, weight: .regular, color: .labelColor)
        ac.frame = NSRect(x: pad, y: y, width: 200, height: 18)
        root.addSubview(ac)
        let popup = NSPopUpButton(frame: NSRect(x: w - pad - 80, y: y - 2, width: 80, height: 22), pullsDown: false)
        popup.font = .systemFont(ofSize: 11)
        popup.controlSize = .small
        let cur = UserDefaults.standard.integer(forKey: "autoCancelMinutes")
        for (t, m) in [("Off", 0), ("1 min", 1), ("5 min", 5), ("10 min", 10), ("30 min", 30)] as [(String, Int)] {
            popup.addItem(withTitle: t)
            popup.lastItem?.tag = m
            if m == cur { popup.selectItem(withTitle: t) }
        }
        popup.target = self
        popup.action = #selector(autoCancelChanged(_:))
        root.addSubview(popup)

        // ── Divider ─────────────────────────────────────────────────
        y -= 24
        let div = NSBox(frame: NSRect(x: pad, y: y, width: inner, height: 1))
        div.boxType = .separator
        root.addSubview(div)

        // ── Links ───────────────────────────────────────────────────
        y -= 24
        let star = ClickableLabel("Star on GitHub", size: 12, weight: .bold, color: .white) { [weak self] in self?.openGitHub() }
        star.frame = NSRect(x: pad, y: y, width: 130, height: 16)
        root.addSubview(star)

        let xLink = ClickableLabel("@mattdgn", size: 11, weight: .regular, color: .tertiaryLabelColor) { [weak self] in self?.openX() }
        xLink.alignment = .right
        xLink.frame = NSRect(x: w - pad - 70, y: y, width: 70, height: 16)
        root.addSubview(xLink)

        // ── Button ──────────────────────────────────────────────────
        let btn = NSButton(title: "Get Started", target: self, action: #selector(doneTapped))
        btn.bezelStyle = .rounded
        btn.controlSize = .large
        btn.keyEquivalent = "\r"
        btn.frame = NSRect(x: pad, y: 24, width: inner, height: 36)
        root.addSubview(btn)

        animateSwap(root)
    }

    // MARK: – Actions

    @objc private func openSettingsTapped() { onOpenSettings?() }
    @objc private func doneTapped() { onDone?() }
    @objc private func openGitHub() { NSWorkspace.shared.open(URL(string: "https://github.com/Mattdgn/cmd-x_macos")!) }
    @objc private func openX() { NSWorkspace.shared.open(URL(string: "https://x.com/mattdgn")!) }

    @objc private func toggleLaunchAtLogin(_ sender: NSButton) {
        if sender.state == .on { try? SMAppService.mainApp.register() }
        else { SMAppService.mainApp.unregister { _ in } }
    }

    @objc private func toggleSound(_ sender: NSButton) {
        UserDefaults.standard.set(sender.state == .on, forKey: "soundEnabled")
    }

    @objc private func autoCancelChanged(_ sender: NSPopUpButton) {
        if let item = sender.selectedItem {
            UserDefaults.standard.set(item.tag, forKey: "autoCancelMinutes")
        }
    }

    // MARK: – Primitives

    private func view(_ h: CGFloat) -> NSView {
        NSView(frame: NSRect(x: 0, y: 0, width: w, height: h))
    }

    private func resize(_ h: CGFloat) {
        let f = frame
        let newFrame = NSRect(x: f.origin.x, y: f.origin.y + f.height - h, width: w, height: h)
        setFrame(newFrame, display: true, animate: contentView != nil)
    }

    private func label(_ text: String, size: CGFloat, weight: NSFont.Weight, color: NSColor) -> NSTextField {
        let l = NSTextField(labelWithString: text)
        l.font = .systemFont(ofSize: size, weight: weight)
        l.textColor = color
        return l
    }

    private func animateSwap(_ newView: NSView) {
        if contentView != nil {
            newView.alphaValue = 0
            contentView = newView
            NSAnimationContext.runAnimationGroup { $0.duration = 0.25; newView.animator().alphaValue = 1 }
        } else {
            contentView = newView
        }
    }
}

// MARK: – Clickable NSTextField (zero padding, unlike NSButton)

private final class ClickableLabel: NSTextField {
    private var onClick: (() -> Void)?

    convenience init(_ text: String, size: CGFloat, weight: NSFont.Weight, color: NSColor, onClick: @escaping () -> Void) {
        self.init(labelWithString: text)
        self.font = .systemFont(ofSize: size, weight: weight)
        self.textColor = color
        self.onClick = onClick
    }

    override func mouseDown(with event: NSEvent) {
        onClick?()
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .pointingHand)
    }
}
