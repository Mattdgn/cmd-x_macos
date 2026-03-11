import Cocoa

let app = NSApplication.shared
let delegate = AppDelegate()

MainActor.assumeIsolated {
    app.delegate = delegate
}

app.run()
