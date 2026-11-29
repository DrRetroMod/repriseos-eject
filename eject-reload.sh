#!/bin/bash
# Eject & Restart iPod (RepriseOS)
#
# Writes iPod_Control/Device/RepriseReboot1.req ("RBR1"), then ejects. When the
# iPod leaves disk mode, RepriseOS sees the file, deletes it and restarts, so
# extensions copied over this session are loaded. If the eject fails, the file
# is removed again so a later ordinary eject does not restart the iPod.
#
# RepriseOS Eject.app runs this with the iPod's mount point. It also works on
# its own:  ./eject-reload.sh /Volumes/iPod

REQ="iPod_Control/Device/RepriseReboot1.req"
TITLE="Eject & Restart iPod (RepriseOS)"

notify() {
    /usr/bin/osascript -e 'on run argv' \
        -e 'display notification (item 2 of argv) with title (item 1 of argv)' \
        -e 'end run' "$1" "$2" >/dev/null 2>&1
}
alert() {
    /usr/bin/osascript -e 'on run argv' \
        -e 'display alert (item 1 of argv) message (item 2 of argv) as warning' \
        -e 'end run' "$1" "$2" >/dev/null 2>&1
}

if [ $# -eq 0 ]; then
    alert "$TITLE" "Select the iPod first."
    exit 1
fi

seen="|"
for item in "$@"; do
    # Mount point of the volume holding the selected item (df -P: 6th column on).
    vol=$(/bin/df -P "$item" 2>/dev/null | /usr/bin/sed -nE '2s/^([^ ]+ +){5}//p')
    [ -n "$vol" ] || continue
    case "$seen" in *"|$vol|"*) continue ;; esac
    seen="$seen$vol|"
    name=$(/usr/bin/basename "$vol")

    if [ "$vol" = "/" ] || [ ! -d "$vol/iPod_Control/Device" ]; then
        alert "Not an iPod" "\"$name\" has no iPod_Control/Device folder, so it was left alone."
        continue
    fi
    if ! printf 'RBR1' >"$vol/$REQ" 2>/dev/null; then
        alert "Couldn't write to \"$name\"" "The iPod wasn't ejected."
        continue
    fi
    /bin/sync
    if out=$(/usr/sbin/diskutil eject "$vol" 2>&1); then
        notify "$name ejected" "It will restart and load extensions when it leaves disk mode."
    else
        /bin/rm -f "$vol/$REQ"
        alert "Couldn't eject \"$name\"" "$out

The restart request was removed, so a later eject won't restart the iPod."
    fi
done
