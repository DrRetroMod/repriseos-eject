// Helper app (no Dock icon, no window). Handles reprise-eject://eject?path=<volume>
// from the Finder extension by running the bundled eject-reload.sh, then quits.
// Opened directly, it explains what it is and quits.
import Cocoa

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var gotURL = false
    private var running = 0

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSAppleEventManager.shared().setEventHandler(
            self, andSelector: #selector(handle(_:reply:)),
            forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            guard !self.gotURL else { return }
            NSApp.activate(ignoringOtherApps: true)
            let a = NSAlert()
            a.messageText = "RepriseOS Eject"
            a.informativeText = "Right-click your iPod in Finder and choose “Eject & Restart iPod (RepriseOS)”. If the item is missing, search System Settings for “Extensions” and turn on RepriseOS Eject under Finder."
            a.runModal()
            NSApp.terminate(nil)
        }
    }

    @objc func handle(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        gotURL = true
        guard let s = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
              let c = URLComponents(string: s), c.scheme == "reprise-eject", c.host == "eject",
              let path = c.queryItems?.first(where: { $0.name == "path" })?.value,
              let script = Bundle.main.path(forResource: "eject-reload", ofType: "sh")
        else { quitIfIdle(); return }
        running += 1
        DispatchQueue.global().async {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/bash")
            p.arguments = [script, path]
            try? p.run()
            p.waitUntilExit()
            DispatchQueue.main.async {
                self.running -= 1
                self.quitIfIdle()
            }
        }
    }

    private func quitIfIdle() {
        if running == 0 { NSApp.terminate(nil) }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
