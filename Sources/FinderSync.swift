// Finder Sync extension: adds "Eject & Restart iPod (RepriseOS)" to Finder's
// right-click menu, only on the disk of an iPod (a volume root that holds
// iPod_Control/Device). The extension is sandboxed and cannot eject, so it hands
// the volume path to the helper app through the reprise-eject:// URL scheme.
import Cocoa
import FinderSync
import os

@objc(FinderSync)
final class FinderSync: FIFinderSync {
    private let title = "Eject & Restart iPod (RepriseOS)"

    override init() {
        super.init()
        refresh()
        let nc = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification] {
            nc.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.refresh()
            }
        }
    }

    private func refresh() {
        let volumes = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: nil, options: [.skipHiddenVolumes]) ?? []
        // The Computer view needs the iPod root. Include the parent
        // folders for Desktop actions without claiming unrelated drives.
        let ipods = volumes.filter { $0.path != "/" && Self.isIPod($0) }
        var watched = Set(ipods)
        watched.insert(URL(fileURLWithPath: "/Users", isDirectory: true))
        watched.insert(URL(fileURLWithPath: "/Volumes", isDirectory: true))
        FIFinderSyncController.default().directoryURLs = watched
    }

    private static func isIPod(_ root: URL) -> Bool {
        var dir: ObjCBool = false
        let device = root.appendingPathComponent("iPod_Control/Device").path
        return FileManager.default.fileExists(atPath: device, isDirectory: &dir) && dir.boolValue
    }

    /// The iPod volume root when `url` IS that root (not a file on it).
    private static func iPodRoot(_ url: URL) -> URL? {
        guard let vol = try? url.resourceValues(forKeys: [.volumeURLKey]).volume,
              vol.path != "/", vol.standardizedFileURL.path == url.standardizedFileURL.path,
              isIPod(vol) else { return nil }
        return vol
    }

    // Sidebar clicks do not necessarily change the selection in the file list.
    private func targets(for kind: FIMenuKind) -> [URL] {
        let controller = FIFinderSyncController.default()
        switch kind {
        case .contextualMenuForSidebar:
            guard let url = controller.targetedURL(), let root = Self.iPodRoot(url) else { return [] }
            return [root]
        case .contextualMenuForItems:
            return (controller.selectedItemURLs() ?? []).compactMap(Self.iPodRoot)
        default:
            return []
        }
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        let menu = NSMenu(title: "")
        guard !targets(for: menuKind).isEmpty else { return menu }
        let action = menuKind == .contextualMenuForSidebar
            ? #selector(ejectSidebarDisk(_:)) : #selector(ejectAndRestart(_:))
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.image = NSImage(systemSymbolName: "eject", accessibilityDescription: nil)
        menu.addItem(item)
        Logger(subsystem: "local.repriseos.eject", category: "finder").info("Added iPod restart command (menu \(menuKind.rawValue))")
        return menu
    }

    @IBAction func ejectAndRestart(_ sender: AnyObject?) {
        restart(targets(for: .contextualMenuForItems))
    }

    @IBAction func ejectSidebarDisk(_ sender: AnyObject?) {
        restart(targets(for: .contextualMenuForSidebar))
    }

    private func restart(_ roots: [URL]) {
        var seen = Set<String>()
        for root in roots where seen.insert(root.path).inserted {
            var c = URLComponents()
            c.scheme = "reprise-eject"
            c.host = "eject"
            c.queryItems = [URLQueryItem(name: "path", value: root.path)]
            if let url = c.url { NSWorkspace.shared.open(url) }
        }
    }
}
