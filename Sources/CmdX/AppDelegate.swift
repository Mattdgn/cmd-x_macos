import Cocoa
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var eventTapManager: EventTapManager?
    private var permissionCheckTimer: Timer?
    private var autoCancelTimer: Timer?
    private var onboardingWindow: OnboardingWindow?

    // Pre-allocated images — zero allocation on state change
    private var imgIdle: NSImage!
    private var imgCut: NSImage!
    private var lastSoundTime: TimeInterval = 0

    // Menu items that need dynamic updates
    private var statusMenuItem: NSMenuItem!
    private var launchAtLoginItem: NSMenuItem!
    private var soundItem: NSMenuItem!
    private var autoCancelMenu: NSMenu!

    // MARK: – UserDefaults keys

    private enum Pref {
        static let sound = "soundEnabled"
        static let autoCancelMinutes = "autoCancelMinutes"
        static let onboardingDone = "onboardingDone"
    }

    private var soundEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: Pref.sound) }
        set { UserDefaults.standard.set(newValue, forKey: Pref.sound) }
    }

    private var autoCancelMinutes: Int {
        get { UserDefaults.standard.integer(forKey: Pref.autoCancelMinutes) }
        set { UserDefaults.standard.set(newValue, forKey: Pref.autoCancelMinutes) }
    }

    // MARK: – Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        registerDefaults()
        NSApp.setActivationPolicy(.accessory)
        prepareImages()
        setupStatusBar()
        log("[CmdX] InputMonitoring = \(CGPreflightListenEventAccess())")
        attemptStartEventTap()
    }

    private func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            Pref.sound: true,
            Pref.autoCancelMinutes: 5,
        ])
    }

    /// Trigger Finder Automation permission prompt at launch
    /// (runs a harmless script so macOS shows the "allow CmdX to control Finder?" dialog)
    private func requestFinderAutomation() {
        DispatchQueue.main.async {
            let script = NSAppleScript(source: """
                tell application "Finder" to name of front window
            """)
            script?.executeAndReturnError(nil)
        }
    }

    /// Trigger "Files and Folders" permission prompt at launch
    /// by attempting to read a protected directory (Desktop)
    private func requestFileAccess() {
        DispatchQueue.global(qos: .utility).async {
            let desktop = NSHomeDirectory() + "/Desktop"
            _ = try? FileManager.default.contentsOfDirectory(atPath: desktop)
            log("[CmdX] File access check done")
        }
    }

    // MARK: – One-time image creation

    private func prepareImages() {
        let pointSize = NSFont.systemFontSize(for: .small)
        let baseConfig = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .medium)

        imgIdle = NSImage(
            systemSymbolName: "scissors",
            accessibilityDescription: "CmdX"
        )?.withSymbolConfiguration(baseConfig)
        imgIdle?.isTemplate = true

        let activeConfig = baseConfig.applying(
            NSImage.SymbolConfiguration(paletteColors: [.controlAccentColor])
        )
        if let base = NSImage(
            systemSymbolName: "scissors",
            accessibilityDescription: "CmdX — Cut"
        )?.withSymbolConfiguration(activeConfig) {
            imgCut = rotatedImage(base, degrees: -45)
        }
    }

    private func rotatedImage(_ source: NSImage, degrees: CGFloat) -> NSImage {
        let size = source.size
        let newSize = NSSize(width: size.height, height: size.height)
        let img = NSImage(size: newSize)
        img.lockFocus()
        let transform = NSAffineTransform()
        transform.translateX(by: newSize.width / 2, yBy: newSize.height / 2)
        transform.rotate(byDegrees: degrees)
        transform.translateX(by: -size.width / 2, yBy: -size.height / 2)
        transform.concat()
        source.draw(
            in: NSRect(origin: .zero, size: size),
            from: .zero,
            operation: .sourceOver,
            fraction: 1.0
        )
        img.unlockFocus()
        return img
    }

    // MARK: – Status bar

    private func setupStatusBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = imgIdle

        let menu = NSMenu()

        statusMenuItem = NSMenuItem(title: "Ready", action: nil, keyEquivalent: "")
        statusMenuItem.isEnabled = false
        applyStatusStyle(to: statusMenuItem, text: "Ready", active: false)
        menu.addItem(statusMenuItem)

        menu.addItem(NSMenuItem.separator())

        launchAtLoginItem = NSMenuItem(
            title: "Launch at Login",
            action: #selector(toggleLaunchAtLogin),
            keyEquivalent: ""
        )
        launchAtLoginItem.target = self
        launchAtLoginItem.state = isLaunchAtLoginEnabled ? .on : .off
        menu.addItem(launchAtLoginItem)

        soundItem = NSMenuItem(
            title: "Sound",
            action: #selector(toggleSound),
            keyEquivalent: ""
        )
        soundItem.target = self
        soundItem.state = soundEnabled ? .on : .off
        menu.addItem(soundItem)

        let autoCancelItem = NSMenuItem(title: "Auto-cancel", action: nil, keyEquivalent: "")
        autoCancelMenu = NSMenu()
        for (label, minutes) in [("Off", 0), ("1 min", 1), ("5 min", 5), ("10 min", 10), ("30 min", 30)] as [(String, Int)] {
            let item = NSMenuItem(title: label, action: #selector(setAutoCancel(_:)), keyEquivalent: "")
            item.target = self
            item.tag = minutes
            item.state = autoCancelMinutes == minutes ? .on : .off
            autoCancelMenu.addItem(item)
        }
        autoCancelItem.submenu = autoCancelMenu
        menu.addItem(autoCancelItem)

        menu.addItem(NSMenuItem.separator())

        let star = NSMenuItem(title: "Star on GitHub", action: #selector(openGitHub), keyEquivalent: "")
        star.target = self
        menu.addItem(star)

        menu.addItem(NSMenuItem.separator())

        let quit = NSMenuItem(title: "Quit CmdX", action: #selector(doQuit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        statusItem.menu = menu
    }

    private func applyStatusStyle(to item: NSMenuItem, text: String, active: Bool) {
        item.attributedTitle = NSAttributedString(
            string: text,
            attributes: [
                .font: NSFont.monospacedSystemFont(ofSize: 11, weight: active ? .medium : .regular),
                .foregroundColor: active ? NSColor.controlAccentColor : NSColor.tertiaryLabelColor,
            ]
        )
    }

    private func updateStatusBar(isCutMode: Bool) {
        statusItem.button?.image = isCutMode ? imgCut : imgIdle

        let text = isCutMode ? "✂ Cut active" : "Ready"
        applyStatusStyle(to: statusMenuItem, text: text, active: isCutMode)

        let now = ProcessInfo.processInfo.systemUptime
        if isCutMode && soundEnabled && (now - lastSoundTime) > 0.3 {
            lastSoundTime = now
            NSSound(named: "Tink")?.play()
        }

        autoCancelTimer?.invalidate()
        autoCancelTimer = nil

        if isCutMode {
            let minutes = autoCancelMinutes
            if minutes > 0 {
                autoCancelTimer = Timer.scheduledTimer(
                    withTimeInterval: TimeInterval(minutes * 60),
                    repeats: false
                ) { [weak self] _ in
                    self?.eventTapManager?.cancelCutMode()
                }
            }
        }
    }

    // MARK: – Menu actions

    @objc private func toggleLaunchAtLogin() {
        if isLaunchAtLoginEnabled {
            SMAppService.mainApp.unregister { _ in }
        } else {
            try? SMAppService.mainApp.register()
        }
        launchAtLoginItem.state = isLaunchAtLoginEnabled ? .on : .off
    }

    private var isLaunchAtLoginEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    @objc private func toggleSound() {
        soundEnabled.toggle()
        soundItem.state = soundEnabled ? .on : .off
    }

    @objc private func setAutoCancel(_ sender: NSMenuItem) {
        autoCancelMinutes = sender.tag
        for item in autoCancelMenu.items {
            item.state = item.tag == sender.tag ? .on : .off
        }
    }

    // MARK: – Input Monitoring & event tap

    private func attemptStartEventTap() {
        if CGPreflightListenEventAccess() {
            permissionCheckTimer?.invalidate()
            permissionCheckTimer = nil

            let manager = EventTapManager { [weak self] isCutMode in
                DispatchQueue.main.async { self?.updateStatusBar(isCutMode: isCutMode) }
            }
            manager.start()
            eventTapManager = manager
            updateStatusBar(isCutMode: false)

            // Request permissions (one-time dialogs)
            requestFinderAutomation()
            requestFileAccess()

            // Show welcome once after permissions are granted
            if !UserDefaults.standard.bool(forKey: Pref.onboardingDone) {
                UserDefaults.standard.set(true, forKey: Pref.onboardingDone)
                showWelcome()
            }
        } else {
            showOnboarding()
        }
    }

    private func showOnboarding() {
        NSApp.setActivationPolicy(.regular)

        onboardingWindow = OnboardingWindow(
            onOpenSettings: { [weak self] in
                self?.openInputMonitoringSettings()
            },
            onDone: { [weak self] in
                self?.onboardingWindow?.close()
                self?.onboardingWindow = nil
                NSApp.setActivationPolicy(.accessory)
            }
        )
        onboardingWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            CGRequestListenEventAccess()
        }

        permissionCheckTimer = Timer.scheduledTimer(
            withTimeInterval: 1.0, repeats: true
        ) { [weak self] _ in
            if CGPreflightListenEventAccess() {
                log("[CmdX] Input Monitoring granted!")
                self?.permissionCheckTimer?.invalidate()
                self?.permissionCheckTimer = nil

                let manager = EventTapManager { [weak self] isCutMode in
                    DispatchQueue.main.async { self?.updateStatusBar(isCutMode: isCutMode) }
                }
                manager.start()
                self?.eventTapManager = manager
                self?.updateStatusBar(isCutMode: false)

                // Request permissions (one-time dialogs)
                self?.requestFinderAutomation()
                self?.requestFileAccess()

                UserDefaults.standard.set(true, forKey: Pref.onboardingDone)
                self?.onboardingWindow?.showWelcomePhase()
            }
        }
    }

    private func showWelcome() {
        NSApp.setActivationPolicy(.regular)

        onboardingWindow = OnboardingWindow(
            onOpenSettings: { },
            onDone: { [weak self] in
                self?.onboardingWindow?.close()
                self?.onboardingWindow = nil
                NSApp.setActivationPolicy(.accessory)
            }
        )
        onboardingWindow?.showWelcomePhase()
        onboardingWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func openInputMonitoringSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func openGitHub() {
        if let url = URL(string: "https://github.com/Mattdgn/cmd-x_macos") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func doQuit() { NSApp.terminate(nil) }
}
