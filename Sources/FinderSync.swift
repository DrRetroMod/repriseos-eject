// Finder Sync extension: adds "Eject & Restart iPod (RepriseOS)" to Finder's
// right-click menu, only on the disk of an iPod (a volume root that holds
// iPod_Control/Device). The extension is sandboxed and cannot eject, so it hands
// the volume path to the helper app through the reprise-eject:// URL scheme.
import Cocoa
import FinderSync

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
        // Finder requires the iPod root for its item menu. The containing
        // app supplies dedicated externaldrive templates for the sidebar.
        let ipods = volumes.filter { $0.path != "/" && Self.isIPod($0) }
        FIFinderSyncController.default().directoryURLs = Set(ipods)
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

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        let menu = NSMenu(title: "")
        guard menuKind == .contextualMenuForItems else { return menu }
        let selected = FIFinderSyncController.default().selectedItemURLs() ?? []
        guard selected.contains(where: { Self.iPodRoot($0) != nil }) else { return menu }
        let item = NSMenuItem(title: title, action: #selector(ejectAndRestart(_:)), keyEquivalent: "")
        item.image = NSImage(systemSymbolName: "eject", accessibilityDescription: nil)
        menu.addItem(item)
        return menu
    }

    @IBAction func ejectAndRestart(_ sender: AnyObject?) {
        let selected = FIFinderSyncController.default().selectedItemURLs() ?? []
        var seen = Set<String>()
        for root in selected.compactMap(Self.iPodRoot) where seen.insert(root.path).inserted {
            var c = URLComponents()
            c.scheme = "reprise-eject"
            c.host = "eject"
            c.queryItems = [URLQueryItem(name: "path", value: root.path)]
            if let url = c.url { NSWorkspace.shared.open(url) }
        }
    }
}
