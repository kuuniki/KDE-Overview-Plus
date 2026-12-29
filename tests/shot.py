#!/usr/bin/python3
"""Screenshots a test KWin.

shot.py out.png [screen]        save one screen
shot.py --latency X,Y COMMAND   run the command, print how many ms after its "release" line that pixel changed
"""
import os
import subprocess
import sys
import threading
import time

import dbus
from dbus import types
from PIL import Image

service = dbus.SessionBus().get_object("org.kde.KWin", "/org/kde/KWin/ScreenShot2")
kwin = dbus.Interface(service, "org.kde.KWin.ScreenShot2")


def grab(call):
    read, write = os.pipe()
    chunks = []

    def drain():
        with os.fdopen(read, "rb") as pipe:
            chunks.append(pipe.read())

    reader = threading.Thread(target=drain, daemon=True)
    reader.start()
    try:
        meta = call(types.UnixFd(write))
    finally:
        os.close(write)
    reader.join()
    size = (int(meta["width"]), int(meta["height"]))
    # QImage formats 16 to 18 are stored as RGBA, the older ones as BGRA.
    order = "RGBA" if 16 <= int(meta["format"]) <= 18 else "BGRA"
    return Image.frombytes("RGBA", size, chunks[0], "raw", order, int(meta["stride"])).convert("RGB")


if sys.argv[1] == "--latency":
    x, y = map(int, sys.argv[2].split(","))

    def pixel():
        return grab(lambda fd: kwin.CaptureArea(x, y, 1, 1, {}, fd)).getpixel((0, 0))

    before = pixel()
    command = subprocess.Popen(sys.argv[3], shell=True, stdout=subprocess.PIPE, text=True)
    end = time.time() + 5
    while max(abs(a - b) for a, b in zip(pixel(), before)) <= 3:
        if time.time() > end:
            sys.exit("the pixel never changed")
    seen = time.time() * 1000
    released = float(command.communicate()[0].split()[1])
    print(f"{seen - released:.0f}")
elif len(sys.argv) > 2:
    grab(lambda fd: kwin.CaptureScreen(sys.argv[2], {}, fd)).save(sys.argv[1])
else:
    grab(lambda fd: kwin.CaptureActiveScreen({}, fd)).save(sys.argv[1])
