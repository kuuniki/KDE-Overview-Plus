#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Tests installing, updating and removing in a KWin without a screen, with its own empty home folder.
# Nothing on this computer is changed. Without a graphics card, set LD_PRELOAD to the built tests/no-gpu.c.
#
#   tests/update.test.sh                 every test, about five minutes
#   tests/update.test.sh stops full      only these: keys script full live settings stops hangs remove
set -u
repo=$(cd "$(dirname "$0")/.." && pwd)

if [ -z "${KDE_OVERVIEW_TEST:-}" ]; then
    home=$(mktemp -d) || exit 1
    mkdir -m 700 "$home/run"
    mkdir "$home/bin"
    env -u WAYLAND_DISPLAY -u DISPLAY -u XDG_CONFIG_HOME -u XDG_DATA_HOME -u XDG_STATE_HOME -u XDG_CACHE_HOME \
        KDE_OVERVIEW_TEST=1 KDE_OVERVIEW_TEST_SECONDS=20 KDE_OVERVIEW_HERE=1 HOME="$home" XDG_RUNTIME_DIR="$home/run" \
        XDG_CURRENT_DESKTOP=KDE PATH="$home/bin:$PATH" dbus-run-session -- bash "$0" "$@"
    result=$?
    chmod -R u+rwX "$home"
    rm -rf "${home:?}"
    exit $result
fi

# --- A small computer ---------------------------------------------------------------------------

real_kwin=$(PATH=${PATH#*:} command -v kwin_wayland)
real_cp=$(PATH=${PATH#*:} command -v cp)
program() { cat > "$HOME/bin/$1"; chmod +x "$HOME/bin/$1"; }
# A version with this file in it stops KWin.
program kwin_wayland <<END
#!/bin/bash
[[ "\$*" == *wayland-check* && -e $HOME/untested ]] && exit 1
[[ "\$*" == *wayland-check* && -e \$XDG_DATA_HOME/kwin/effects/kdeoverview/stop ]] && exit 1
exec "$real_kwin" "\$@"
END
program cp <<END
#!/bin/bash
# A full disk: half of the files arrive.
if [ -e "\$HOME/full" ] && [[ "\${*: -1}" == "\$HOME/.local/"* ]]; then
    mkdir -p "\${@: -1}"; "$real_cp" "\$2/metadata.json" "\${@: -1}"; echo "No space left on device" >&2; exit 1
fi
exec "$real_cp" "\$@"
END
program notify-send <<'END'
#!/bin/bash
echo "${@: -2:1}" >> "$HOME/notes"
END
program systemctl <<'END'
#!/bin/bash
echo "$*" >> "$HOME/systemctl"
END

export GIT_CONFIG_GLOBAL=$HOME/gitconfig
git config --global user.name test
git config --global user.email test@example.com
git config --global init.defaultBranch main
work=$HOME/work
mkdir "$work"
"$real_cp" -r "$repo/package" "$repo/kde-overview" "$work"
git -C "$work" init -q
git -C "$work" add -A
git -C "$work" commit -qm start
installed=$HOME/.local/share/kde-overview
git clone -q "$work" "$installed"
overview=$installed/kde-overview
effect=$HOME/.local/share/kwin/effects/kdeoverview
state=$HOME/.local/state/kde-overview

kwin_wayland --virtual --width 1280 --height 720 --no-lockscreen --socket wayland-test > "$HOME/kwin.log" 2>&1 &
kwin=$!
trap 'kill -9 $kwin 2>/dev/null' EXIT

# --- Helpers ------------------------------------------------------------------------------------

failed=0
ok() {
    local what=$1
    shift
    if "$@"; then echo "ok    $what"; else echo "FAIL  $what"; failed=1; fi
}
not() { ! "$@"; }
publish() { git -C "$work" add -A; git -C "$work" commit -qm "$1"; }
take_back() { git -C "$work" revert --no-edit HEAD >/dev/null; }
update() { rm -f "$HOME/notes"; "$overview" update --quiet > "$HOME/update.log" 2>&1; }
# Without the name of the folder, which is different for every version
files() { (cd "$1" && find . -type f ! -name main.xml -exec sha256sum {} + | sed -E 's|/app-[0-9a-f]+/|/app/|' | sort | sha256sum); }
same() { [ "$(files "$1")" = "$(files "$2")" ]; }
noted() { grep -q "$1" "$HOME/notes" 2>/dev/null; }
loaded() { [ "$(busctl --user call org.kde.KWin /Effects org.kde.kwin.Effects isEffectLoaded s kdeoverview)" = "b true" ]; }
works() { [[ $(busctl --user call org.kde.KWin /Effects org.kde.kwin.Effects supportInformation s kdeoverview) == *"works: true"* ]]; }
global() { busctl --user call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel "$@"; }
meta() { global globalShortcutsByKey '(ai)(i)' 4 16777250 0 0 0 0; }
meta_is() { [[ $(meta) == *"\"$1\""* ]]; }
set_plugin() { kwriteconfig6 --file kwinrc --group Plugins --key kdeoverviewEnabled "$1"; }

for _ in {1..80}; do
    busctl --user call org.kde.KWin /Effects org.kde.kwin.Effects isEffectLoaded s overview >/dev/null 2>&1 && break
    sleep 0.25
done
# Meta belongs to an action with a difficult name.
global doRegister as 4 menu "open menu" menu 'Öffne "das" Menü' >/dev/null
global setForeignShortcutKeys 'asa(ai)' 4 menu "open menu" menu 'Öffne "das" Menü' 1 4 16777250 0 0 0 >/dev/null
"$overview" install > "$HOME/install.log" 2>&1
ok "installs" loaded
ok "takes Meta" meta_is "KDE Overview"
[ $failed -eq 0 ] || { tail -n 20 "$HOME/install.log" "$HOME/kwin.log"; exit 1; }

# --- Tests --------------------------------------------------------------------------------------

keys_test() {
    "$overview" toggle >/dev/null
    ok "gives Meta back to an action with quotes in its name" meta_is "open menu"
    ok "keeps that name" grep -qF 'Öffne \"das\" Menü' <(meta | while read -r line; do printf '%b' "${line//\\\"/\\\\\"}"; done)
    "$overview" toggle >/dev/null
    ok "takes Meta again" meta_is "KDE Overview"
}

script_test() {
    sed -i 's/^OnStartupSec=3min$/OnStartupSec=4min/' "$work/kde-overview"
    publish "only the script"
    rm -f "$HOME/systemctl"
    update
    ok "a change in the script reaches the timer in the same run" \
        grep -q '^OnStartupSec=4min$' "$HOME/.config/systemd/user/kde-overview-update.timer"
    ok "the timer is started again" grep -q 'restart.*timer' "$HOME/systemctl"
}

stops_test() {
    touch "$work/package/stop"
    publish "stops KWin"
    update
    ok "a version that stops KWin is not installed" not [ -e "$effect/stop" ]
    ok "the version in use goes on" loaded
    # The same version, now also in use, as after a KDE update.
    touch "$effect/stop"
    update
    ok "pauses when the version in use stops KWin too" [ -e "$state/broken" ]
    update
    ok "stays paused" [ -e "$state/broken" ]
    ok "Meta is given back" meta_is "open menu"
    take_back
    update
    ok "comes back with the fix" loaded
    ok "takes Meta with the fix" meta_is "KDE Overview"
}

hangs_test() {
    local before
    before=$(files "$effect")
    sed -i '0,/^KWin.SceneEffect {/s//KWin.SceneEffect {\n    readonly property int never: { while (true) {} }/' "$work/package/contents/ui/main.qml"
    ok "(the hanging version was made)" grep -q 'while (true)' "$work/package/contents/ui/main.qml"
    publish "hangs KWin"
    update
    ok "a version that hangs KWin is not installed" [ "$(files "$effect")" = "$before" ]
    ok "no hanging KWin stays behind" not pgrep -f "socket wayland-check" -u "$(id -u)"
    take_back
}

full_test() {
    local before
    before=$(files "$effect")
    echo "// new" >> "$work/package/contents/ui/main.qml"
    publish "a good version"
    touch "$HOME/full"
    update
    ok "a full disk keeps the version in use" [ "$(files "$effect")" = "$before" ]
    ok "it says so" noted "could not be updated"
    rm "$HOME/full"
    update
    ok "tries again, and then it arrives" same "$effect" "$work/package"
}

live_test() {
    local before
    sed -i 's|Component.onCompleted: syncScreens()|Component.onCompleted: { syncScreens(); console.warn("the next version"); }|' "$work/package/contents/ui/app/Overview.qml"
    publish "says something"
    update
    ok "a new version runs without a new login" grep -q "the next version" "$HOME/kwin.log"
    ok "it has Meta" meta_is "KDE Overview"
    before=$(files "$effect")
    # KWin cannot be tested here, so the mistake is only found when it is loaded.
    touch "$HOME/untested"
    echo "}" >> "$work/package/contents/ui/app/Overview.qml"
    publish "does not load"
    update
    ok "a version that does not load is replaced by the one before" [ "$(files "$effect")" = "$before" ]
    ok "that one runs" works
    ok "with Meta" meta_is "KDE Overview"
    ok "nothing is left behind" not ls "$HOME"/.local/share/kwin/kde-overview.* 2>/dev/null
    rm "$HOME/untested"
    take_back
}

settings_test() {
    set_plugin false
    update
    ok "switched off in System Settings: Meta is given back" meta_is "open menu"
    set_plugin true
    update
    ok "switched on in System Settings: Meta is taken" meta_is "KDE Overview"
}

remove_test() {
    local update
    echo "// newer" >> "$work/package/contents/ui/main.qml"
    publish "a good version"
    "$overview" update --quiet >/dev/null 2>&1 &
    update=$!
    sleep 3
    "$overview" uninstall >/dev/null
    wait $update
    ok "removing during an update removes everything" \
        not ls "$effect" "$state" "$HOME/.config/systemd/user/kde-overview-update.timer" 2>/dev/null
    ok "Meta is given back" meta_is "open menu"
    "$overview" update --quiet >/dev/null 2>&1
    ok "an update that comes later installs nothing" not ls "$effect" 2>/dev/null
}

[ $# -gt 0 ] || set -- keys script full live settings stops hangs remove
for name; do "${name}_test"; done
[ $failed -eq 0 ] || { echo "Some tests failed."; exit 1; }
