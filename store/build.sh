#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Makes the file for the KDE Store: store/build.sh [folder]. The default folder is store/out.
#
# The Store only installs the effect, without the kde-overview script. So this version differs in four things:
#   - it takes the Meta key by itself (Keys.qml),
#   - it leaves the top left corner to KDE's own overview, because both would open there,
#   - the settings say that updates come from the Store,
#   - its folder has a name of its own for each version, as copy_effect does it (see main.qml).
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
out=${1:-$repo/store/out}
mkdir -p "$out"
out=$(cd "$out" && pwd)
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
new=$work/kdeoverview
cp -r "$repo/package" "$new"
version=$(sed -nE 's/.*"Version": "([^"]+)".*/\1/p' "$new/metadata.json")

# Fails if the text is not there exactly once.
swap() {
    python3 - "$@" <<'END'
import sys
name, old, new = sys.argv[1:]
text = open(name, encoding="utf-8").read()
if text.count(old) != 1:
    sys.exit(f"{name}: expected this once: {old}")
open(name, "w", encoding="utf-8").write(text.replace(old, new))
END
}

config=$new/contents/config/main.xml
swap "$config" '"Store" type="Bool"><default>false' '"Store" type="Bool"><default>true'
swap "$config" '"HotCorner" type="Bool"><default>true' '"HotCorner" type="Bool"><default>false'
settings=$new/contents/ui/config.ui
swap "$settings" '&lt;p&gt;&lt;a href=&quot;kdeoverview:update&quot;&gt;Update now&lt;/a&gt;&lt;/p&gt;&lt;p&gt;It also updates itself every day, a few minutes after login, and when KDE is updated.&lt;/p&gt;&lt;p&gt;To turn it off or uninstall it, right-click &lt;b&gt;KDE Overview+&lt;/b&gt; in the app menu.&lt;/p&gt;' \
    '&lt;p&gt;Updates come from the KDE Store: open &lt;b&gt;Get New&lt;/b&gt; in System Settings, Desktop Effects. They start the next time you log in.&lt;/p&gt;&lt;p&gt;To turn it off, remove its check mark in Desktop Effects.&lt;/p&gt;'
swap "$settings" '<string>The top left corner of the screen</string></property>' \
    '<string>The top left corner of the screen</string></property>
        <property name="toolTip"><string>KDE opens its own overview there. Turn that off first in System Settings, Screen Edges.</string></property>'

folder=app-$(cd "$new" && find . -type f -exec sha256sum {} + | sort | sha256sum | cut -c1-12)
mv "$new/contents/ui/app" "$new/contents/ui/$folder"
swap "$config" '<default>app</default>' "<default>$folder</default>"

file=$out/kde-overview-$version.tar.gz
tar -C "$work" --sort=name --owner=0 --group=0 --numeric-owner --mtime=@0 -cf - kdeoverview | gzip -n > "$file"
echo "$file"
