// Finder Sync extension: adds "Eject & Restart iPod (RepriseOS)" to Finder's
// right-click menu, only on the disk of an iPod (a volume root that holds
// iPod_Control/Device). The extension is sandboxed and cannot eject, so it hands
// the volume path to the helper app through the reprise-eject:// URL scheme.
import Cocoa
import FinderSync
import os

private let log = Logger(subsystem: "local.repriseos.eject", category: "finder")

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

    /// Watch everything ("/" plus each mounted volume, Desktop icons included);
    /// menu(for:) decides per click and only offers the item on an iPod.
    private func refresh() {
        var urls: Set<URL> = [URL(fileURLWithPath: "/", isDirectory: true),
                              URL(fileURLWithPath: "/Volumes", isDirectory: true)]
        let vols = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: nil, options: [.skipHiddenVolumes]) ?? []
        for v in vols { urls.insert(v) }
        FIFinderSyncController.default().directoryURLs = urls
        let ipods = vols.filter { $0.path != "/" && Self.isIPod($0) }.map(\.path)
        log.debug("watching \(urls.map(\.path).sorted(), privacy: .public); iPods \(ipods, privacy: .public)")
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        let menu = NSMenu(title: "")
        guard menuKind == .contextualMenuForItems else {
            log.debug("menu kind \(menuKind.rawValue, privacy: .public) ignored")
            return menu
        }
        let selected = FIFinderSyncController.default().selectedItemURLs() ?? []
        let roots = selected.compactMap(Self.iPodRoot).map(\.path)
        log.debug("menu kind \(menuKind.rawValue, privacy: .public) selected \(selected.map(\.path), privacy: .public) iPod roots \(roots, privacy: .public)")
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
