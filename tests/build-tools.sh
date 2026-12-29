#!/bin/bash
# Builds the fake input tool into the given folder.
set -e
out=${1:?folder}
here=$(cd "$(dirname "$0")" && pwd)
xml=/usr/share/plasma-wayland-protocols/fake-input.xml
wayland-scanner client-header "$xml" "$out/fake-input-client.h"
wayland-scanner private-code "$xml" "$out/fake-input.c"
cc -O2 -I"$out" "$here/fakeinput.c" "$out/fake-input.c" -lwayland-client -o "$out/fakeinput"
