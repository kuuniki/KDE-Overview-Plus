#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Tests what the script does when it is typed inside a distrobox or another container. Everything around it is a
# stand-in, so it needs no KDE and no distrobox, and it changes nothing on this computer.
set -u
repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT

# --- A box and the computer around it -----------------------------------------------------------

mkdir "$tmp/tools" "$tmp/box" "$tmp/host" "$tmp/run" "$tmp/my home" "$tmp/other home"
for tool in bash sh env readlink dirname sha256sum cat grep flock rm mkdir touch sleep timeout; do
    ln -s "$(command -v $tool)" "$tmp/tools/$tool"
done
installed="$tmp/my home/.local/share/kde-overview"
mkdir -p "$installed" "$tmp/stale"
cp "$repo/kde-overview" "$installed"
echo "an older copy" > "$tmp/stale/kde-overview"
overview=$installed/kde-overview

program() { cat > "$1"; chmod +x "$1"; }

# Like the real one, it hands over the command and TERM, and nothing else of the box. It ends with the command's code.
program "$tmp/box/distrobox-host-exec" <<'END'
#!/bin/bash
printf '%q ' "$@" >> "$T/calls"; echo >> "$T/calls"
[ ! -e "$T/unreachable" ] || { echo "Error: Cannot download host-spawn"; exit 1; }
# Answering "no" to its question ends it without an error.
[ ! -e "$T/declined" ] || exit 0
args=("$@")
if [ -e "$T/elsewhere" ]; then
    for i in "${!args[@]}"; do
        [ "${args[i]}" != "$T/my home/.local/share/kde-overview/kde-overview" ] || args[i]=$T/stale/kde-overview
    done
fi
home="$T/my home"
[ ! -e "$T/own-home" ] || home="$T/other home"
keep=()
[ ! -e "$T/leaky" ] || keep=("container=$container" "CONTAINER_ID=$CONTAINER_ID")
# Outside is another process: it gets none of this one's open files, and this one stays until it is done.
env -i "${keep[@]}" T="$T" TERM=dumb PATH="$T/host:$T/tools" HOME="$home" XDG_RUNTIME_DIR="$T/run" "${args[@]}" 9>&-
exit $?
END

program "$tmp/host/kwin_wayland" <<'END'
#!/bin/sh
exit 0
END
# The tools of KDE on the computer around the box write down that they were used.
program "$tmp/host/kreadconfig6" <<'END'
#!/bin/sh
echo false
END
program "$tmp/host/kwriteconfig6" <<'END'
#!/bin/sh
echo "$*" >> "$T/written"
END
program "$tmp/host/busctl" <<'END'
#!/bin/sh
case "$*" in *isEffectLoaded* | *loadEffect*) echo "b true" ;; esac
END
program "$tmp/host/systemsettings" <<'END'
#!/bin/sh
echo "$WAYLAND_DISPLAY $DISPLAY" > "$T/screen"
exit 7
END

# --- Helpers ------------------------------------------------------------------------------------

failed=0
ok() {
    local what=$1
    shift
    if "$@"; then echo "ok    $what"; else echo "FAIL  $what"; sed 's/^/      /' "$tmp/out"; failed=1; fi
}
not() { ! "$@"; }
started_by=()
# Runs the script with these variables and arguments. The box has no KDE of its own.
run() {
    local -a vars=()
    while [[ ${1:-} == *=* ]]; do vars+=("$1"); shift; done
    rm -f "$tmp/calls" "$tmp/written" "$tmp/screen" "$tmp/out"
    env -i T="$tmp" PATH="$tmp/box:$tmp/tools" HOME="$tmp/my home" XDG_RUNTIME_DIR="$tmp/run" "${vars[@]}" \
        timeout 20 "${started_by[@]}" "$overview" "$@" > "$tmp/out" 2>&1
    code=$?
}
in_box() { run container=podman CONTAINER_ID=cachy WAYLAND_DISPLAY=wayland-0 DISPLAY=:1 "$@"; }
said() { grep -qF -- "$1" "$tmp/out"; }
calls() { if [ -e "$tmp/calls" ]; then grep -c . "$tmp/calls"; else echo 0; fi; }
flag() { touch "$tmp/$1"; }
unflag() { rm "$tmp/$1"; }

# --- Tests --------------------------------------------------------------------------------------

in_box toggle
ok "in a distrobox, the command runs outside it" grep -q "kdeoverviewEnabled true" "$tmp/written"
ok "it says so" said "runs outside it"
ok "it asks once and runs once" [ "$(calls)" = 2 ]
ok "it ends well" [ $code = 0 ]

in_box settings
ok "the exit code comes back" [ $code = 7 ]
ok "windows open on the terminal's screen" grep -qx "wayland-0 :1" "$tmp/screen"

in_box update --quiet
ok "the arguments arrive" grep -q "kde-overview update --quiet " "$tmp/calls"
ok "a command that fails there fails here" [ $code = 1 ]
ok "with its own message" said "KDE Overview+ is not installed"

flag leaky
in_box toggle
ok "it steps out only once, even if the box's variables came along" [ "$(calls)" = 2 ]
unflag leaky

# The version before this one updates itself and starts this one while it still holds its lock.
program "$tmp/older" <<'END'
#!/bin/bash
exec 9> "$XDG_RUNTIME_DIR/kde-overview.lock"
flock 9
exec "$@"
END
started_by=("$tmp/older")
in_box toggle
started_by=()
ok "a lock it was started with is not taken along" [ $code = 0 ]

flag own-home
in_box install
ok "a box with its own home folder: nothing runs outside" [ "$(calls)" = 1 ]
ok "it says why" said "home folder of its own"
ok "it gives the install line" said "git clone https://github.com/kuuniki/KDE-Overview-Plus"
ok "it fails" [ $code = 1 ]
in_box uninstall
ok "for other commands it gives that command" said "  ~/.local/share/kde-overview/kde-overview uninstall"
unflag own-home

flag elsewhere
in_box install
ok "a copy that is not the same outside is not run" [ "$(calls)" = 1 ]
ok "it says it cannot be seen" said "cannot see $installed"
unflag elsewhere

flag unreachable
in_box install
ok "the outside cannot be reached: it says so" said "could not reach"
ok "with what distrobox said" said "Cannot download host-spawn"
ok "and fails" [ $code = 1 ]
unflag unreachable

flag declined
in_box install
ok "an answer of nothing is not taken for success" [ $code = 1 ]
unflag declined

mv "$tmp/host/kwin_wayland" "$tmp/kwin.away"
in_box install
ok "no KDE outside either: the usual message" said "kwin_wayland is missing"
ok "nothing runs outside" [ "$(calls)" = 1 ]
mv "$tmp/kwin.away" "$tmp/host/kwin_wayland"

run container=oci install
ok "another container without KDE: says where to run it" said "You are in a container"
ok "with the install line" said "git clone https://github.com/kuuniki/KDE-Overview-Plus"
ok "and fails" [ $code = 1 ]

cp "$tmp/host/kwin_wayland" "$tmp/box/kwin_wayland"
run container=oci update
ok "a container with KDE of its own goes on as before" said "KDE Overview+ is not installed"
ok "without asking outside" [ "$(calls)" = 0 ]
rm "$tmp/box/kwin_wayland"

run container=podman CONTAINER_ID=cachy KDE_OVERVIEW_HERE=1 update
ok "KDE_OVERVIEW_HERE keeps a command in the box" [ "$(calls)" = 0 ]

in_box
ok "the help stays in the box" said "Usage:"
in_box link kdeoverview:nothing
ok "so do links" [ "$(calls)" = 0 ]

# A real computer, unless these tests themselves run in a container
if [ ! -e /run/.containerenv ] && [ ! -e /.dockerenv ]; then
    run CONTAINER_ID=cachy update
    ok "outside a container nothing changes" said "KDE Overview+ is not installed"
    ok "distrobox is not asked" [ "$(calls)" = 0 ]
fi

[ $failed -eq 0 ] || { echo "Some tests failed."; exit 1; }
