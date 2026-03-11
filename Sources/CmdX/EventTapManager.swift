import Cocoa
import ApplicationServices

// MARK: - Constants (computed once at load time)

private let kKeyX: Int64 = 7
private let kKeyC: Int64 = 8
private let kKeyV: Int64 = 9
private let kKeyEscape: Int64 = 53

private let kCmdFlag    = CGEventFlags.maskCommand.rawValue
private let kModMask: UInt64 = CGEventFlags.maskCommand.rawValue
    | CGEventFlags.maskControl.rawValue
    | CGEventFlags.maskAlternate.rawValue
    | CGEventFlags.maskShift.rawValue

// MARK: - EventTapManager

final class EventTapManager {
    fileprivate var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var workspaceObserver: Any?

    fileprivate var isFinderFront: Bool = false

    /// POSIX paths of files being cut
    fileprivate var cutFilePaths: [String] = []

    fileprivate var isCutMode = false {
        didSet {
            guard oldValue != isCutMode else { return }
            onCutModeChanged?(isCutMode)
        }
    }

    var onCutModeChanged: ((Bool) -> Void)?

    // Pre-compiled AppleScripts (read-only operations — no permission issues)
    fileprivate let scriptGetSelection: NSAppleScript?
    fileprivate let scriptGetDestination: NSAppleScript?

    func cancelCutMode() {
        isCutMode = false
        cutFilePaths = []
    }

    init(onCutModeChanged: ((Bool) -> Void)? = nil) {
        self.onCutModeChanged = onCutModeChanged

        // Get Finder selection paths + copy to clipboard
        scriptGetSelection = Self.compile("""
            tell application "Finder"
                set sel to selection as alias list
                if sel is {} then return ""
                set the clipboard to sel
                set paths to ""
                repeat with f in sel
                    set paths to paths & (POSIX path of (f as alias)) & linefeed
                end repeat
                return paths
            end tell
        """)

        // Get current Finder location (where paste would go)
        scriptGetDestination = Self.compile("""
            tell application "Finder"
                return POSIX path of (insertion location as alias)
            end tell
        """)

        cacheCurrentApp()
        observeAppActivation()
    }

    private static func compile(_ source: String) -> NSAppleScript? {
        let s = NSAppleScript(source: source)
        s?.compileAndReturnError(nil)
        return s
    }

    // MARK: – App tracking

    private func cacheCurrentApp() {
        let app = NSWorkspace.shared.frontmostApplication
        isFinderFront = app?.bundleIdentifier == "com.apple.finder"
    }

    private func observeAppActivation() {
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self else { return }
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey]
                    as? NSRunningApplication else { return }
            self.isFinderFront = app.bundleIdentifier == "com.apple.finder"
        }
    }

    // MARK: – Tap lifecycle

    func start() {
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: eventTapCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            log("[CmdX] ERROR: CGEvent.tapCreate returned nil")
            return
        }

        log("[CmdX] Event tap created OK (listen-only)")
        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    func stop() {
        if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let src = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), src, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
    }

    deinit {
        if let obs = workspaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(obs)
        }
        stop()
    }
}

// MARK: - Event tap callback (HOT PATH — every keypress system-wide)

private func eventTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo else { return Unmanaged.passUnretained(event) }
    let mgr = Unmanaged<EventTapManager>.fromOpaque(userInfo).takeUnretainedValue()

    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let tap = mgr.eventTap { CGEvent.tapEnable(tap: tap, enable: true) }
        return Unmanaged.passUnretained(event)
    }

    guard type == .keyDown else { return Unmanaged.passUnretained(event) }

    let rawFlags = event.flags.rawValue

    if rawFlags & kCmdFlag == 0 {
        if mgr.isCutMode {
            let kc = event.getIntegerValueField(.keyboardEventKeycode)
            if kc == kKeyEscape {
                mgr.isCutMode = false
                mgr.cutFilePaths = []
            }
        }
        return Unmanaged.passUnretained(event)
    }

    let kc = event.getIntegerValueField(.keyboardEventKeycode)
    if kc < kKeyX || kc > kKeyV {
        return Unmanaged.passUnretained(event)
    }

    let cmdOnly = (rawFlags & kModMask) == kCmdFlag
    guard cmdOnly else { return Unmanaged.passUnretained(event) }

    switch kc {

    case kKeyX where mgr.isFinderFront:
        guard !mgr.isCutMode else { break }
        mgr.isCutMode = true

        // AppleScript: read selection + copy to clipboard (read-only, no permission issue)
        let script = mgr.scriptGetSelection
        DispatchQueue.main.async { [weak mgr] in
            guard let mgr, mgr.isCutMode else { return }
            var error: NSDictionary?
            guard let result = script?.executeAndReturnError(&error),
                  let output = result.stringValue, !output.isEmpty else {
                if let error { log("[CmdX] Selection error: \(error)") }
                mgr.isCutMode = false
                return
            }
            let paths = output.split(separator: "\n").map(String.init).filter { !$0.isEmpty }
            mgr.cutFilePaths = paths
            log("[CmdX] Cut \(paths.count) file(s): \(paths.map { ($0 as NSString).lastPathComponent })")
        }

    case kKeyC:
        if mgr.isCutMode {
            mgr.isCutMode = false
            mgr.cutFilePaths = []
        }

    case kKeyV where mgr.isFinderFront && mgr.isCutMode:
        let paths = mgr.cutFilePaths
        guard !paths.isEmpty else { break }

        // Clear clipboard BEFORE Finder processes Cmd+V → paste = no-op
        NSPasteboard.general.clearContents()
        mgr.isCutMode = false
        mgr.cutFilePaths = []

        // Get destination then move files via FileManager (our process, our permissions)
        let script = mgr.scriptGetDestination
        DispatchQueue.main.async {
            var error: NSDictionary?
            guard let result = script?.executeAndReturnError(&error),
                  let destDir = result.stringValue, !destDir.isEmpty else {
                log("[CmdX] Destination error: \(error ?? [:])")
                return
            }

            log("[CmdX] Moving to: \(destDir)")
            let fm = FileManager.default
            for path in paths {
                let fileName = (path as NSString).lastPathComponent
                var dest = (destDir as NSString).appendingPathComponent(fileName)

                // Handle name collision
                if fm.fileExists(atPath: dest) {
                    let name = (fileName as NSString).deletingPathExtension
                    let ext = (fileName as NSString).pathExtension
                    var i = 2
                    repeat {
                        let newName = ext.isEmpty ? "\(name) \(i)" : "\(name) \(i).\(ext)"
                        dest = (destDir as NSString).appendingPathComponent(newName)
                        i += 1
                    } while fm.fileExists(atPath: dest)
                }

                do {
                    try fm.moveItem(atPath: path, toPath: dest)
                    log("[CmdX] Moved: \(fileName)")
                } catch {
                    log("[CmdX] Move failed for \(fileName): \(error.localizedDescription)")
                }
            }
        }

    default:
        break
    }

    return Unmanaged.passUnretained(event)
}
