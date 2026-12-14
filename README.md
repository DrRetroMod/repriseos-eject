# <img src="Assets/RepriseOS-Eject-black.png" alt="" width="56" align="absmiddle"> RepriseOS Eject — unofficial

A Finder shortcut for developers who build [RepriseOS](https://github.com/RepriseOS) extensions on macOS and test them on an iPod. It’s also handy for anyone installing extensions manually.

<img src="Assets/Finder-menu.png" alt="Finder menu with Eject &amp; Restart iPod (RepriseOS) highlighted" width="283">

Not affiliated with the RepriseOS project.

## Why use it?

RepriseOS loads extensions from `/Reprise/Extensions` only when the iPod starts up. When I’m testing a new build, I’d normally eject the iPod in Finder, then press and hold **Menu + Select** to restart it. That gets tedious when I’m testing several builds in a row.

With this shortcut, I can right-click the iPod in Finder and choose **Eject & Restart iPod (RepriseOS)** to do both in one step.

**RepriseOS Installer already includes Eject & Restart.** If you install extensions through the Installer, you can use that option without installing this shortcut.

Only use it after copying extensions over. For a normal eject (after a music sync, say), use Finder's own Eject.

## What you need

- A Mac running macOS 13 or later (Apple silicon or Intel).
- An iPod running RepriseOS, mounted as a disk.

## Install

**Updating an existing installation?** Replace the app in the same Applications folder to avoid registering two copies. Finish any Finder file transfers before relaunching Finder.

**From source (recommended).** You need the Xcode Command Line Tools (`xcode-select --install`), but not Xcode itself.

```bash
git clone https://github.com/DrRetroMod/repriseos-eject.git
cd repriseos-eject
./build.sh install
killall Finder
```

This builds `RepriseOS Eject.app`, installs it in `~/Applications` and switches on its Finder extension.

**From the release.** Download `RepriseOS-Eject-<version>.zip` from [Releases](https://github.com/DrRetroMod/repriseos-eject/releases), unzip it and move `RepriseOS Eject.app` to `~/Applications`. The app is ad-hoc signed, not notarized, so first clear the download flag, then register and enable it:

```bash
xattr -dr com.apple.quarantine ~/Applications/"RepriseOS Eject.app"
pluginkit -a ~/Applications/"RepriseOS Eject.app"/Contents/PlugIns/RepriseEjectFinder.appex
pluginkit -e use -i local.repriseos.eject.finder
killall Finder
```

## Use

<img src="Assets/Finder-iPod-menu.png" alt="The iPod selected in Finder with Eject &amp; Restart iPod (RepriseOS) highlighted" width="960">

1. Copy your extensions to `/Reprise/Extensions/` on the iPod.
2. Right-click the mounted iPod disk on the Desktop, in Finder’s Computer view (⇧⌘C), or under Locations in the Finder sidebar. If you see two iPod entries, choose the disk with the drive symbol.
3. Choose **Eject & Restart iPod (RepriseOS)**.

The iPod ejects and you get a notification. Once it leaves disk mode it restarts and loads the new extensions. Settings changed on the iPod are kept, because RepriseOS saves them around disk mode.

The command only appears on the iPod disk itself. In the sidebar, it acts on the disk you right-clicked even if you selected something else in the main window. Finder uses the standard macOS drive symbol for the mounted disk. The black and silver logo stays on the app and this README.

If the eject fails (a file still open, say), you get a warning and the restart file is removed again, so a later normal eject won't restart the iPod.

## How it works

RepriseOS already has a hook for this. When the iPod leaves disk mode, it checks for `iPod_Control/Device/RepriseReboot1.req`. If that file holds the 4 bytes `RBR1`, RepriseOS deletes it and restarts. This tool writes that file and ejects, all in one click.

- `Sources/FinderSync.swift`: a Finder Sync extension. It adds the menu item for volumes that contain `iPod_Control/Device`.
- `Sources/HelperApp.swift`: Finder extensions are sandboxed and can't eject disks, so the extension opens `reprise-eject://eject?path=<volume>`. This small helper app (no window, no Dock icon) handles that link, runs the script and quits.
- `eject-reload.sh`: writes the request file, ejects, and reports the result. It also works on its own: `./eject-reload.sh /Volumes/iPod`.

## Uninstall

```bash
pluginkit -r ~/Applications/"RepriseOS Eject.app"/Contents/PlugIns/RepriseEjectFinder.appex
rm -rf ~/Applications/"RepriseOS Eject.app"
killall Finder
```

## License

MIT, see [LICENSE](LICENSE).
