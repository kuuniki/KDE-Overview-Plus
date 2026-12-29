#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Measures, from KWin's own frame log, when a typed letter is on the screen.

    tests/bench/search.py [FOLDER]

FOLDER is a checkout with package/ in it (default: this one). Types six letters twice, each in a newly opened overview,
and prints for each the frames after the key: start-end/on screen, in ms. Then the medians of the first frame, for letters
typed for the first time and typed again. The first line is the first search after login. Takes about a minute.
Look at the frames too: the first frame only counts if everything is in it.
"""
import argparse, os, shutil, statistics, subprocess, sys, tempfile, time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import bench

LETTERS = "kdscei" * 2


def outer(folder):
    base = tempfile.mkdtemp(prefix="kde-overview-search-")
    for name in ("config", "data/kwin/effects", "cache", "state", "run", "home", "tools"):
        os.makedirs(f"{base}/{name}")
    os.chmod(f"{base}/run", 0o700)
    package = os.path.join(os.path.abspath(folder), "package")
    shutil.copytree(package, f"{base}/data/kwin/effects/kde-overview")
    with open(f"{base}/config/kwinrc", "w") as f:
        f.write("[Plugins]\nkde-overviewEnabled=true\n")
    subprocess.run(["bash", f"{REPO}/tests/build-tools.sh", f"{base}/tools"], check=True)
    subprocess.run(["gcc", "-shared", "-fPIC", "-O1", "-o", f"{base}/tools/no-gpu.so", f"{REPO}/tests/no-gpu.c", "-ldl"],
                   check=True)
    env = dict(os.environ, SEARCH_BASE=base, HOME=f"{base}/home", XDG_CONFIG_HOME=f"{base}/config",
               XDG_DATA_HOME=f"{base}/data", XDG_CACHE_HOME=f"{base}/cache", XDG_STATE_HOME=f"{base}/state",
               XDG_RUNTIME_DIR=f"{base}/run", XDG_CURRENT_DESKTOP="KDE", XDG_MENU_PREFIX="plasma-",
               QT_FORCE_STDERR_LOGGING="1", LANG="C.UTF-8", FAKEINPUT_HOLD="80")
    code = subprocess.run(["dbus-run-session", "--", sys.executable, os.path.abspath(__file__), folder], env=env,
                          stderr=subprocess.DEVNULL).returncode
    shutil.rmtree(base, ignore_errors=True)
    return code


def inner(folder):
    base = os.environ["SEARCH_BASE"]
    session = bench.Session(argparse.Namespace(dir=base, tools=f"{base}/tools", width=2560, height=1440, out=base,
                                               package=os.path.join(os.path.abspath(folder), "package"), label="search"))
    session.start()
    session.open_windows()
    time.sleep(3)
    presses = []
    for letter in LETTERS:
        session.input("key", "125")
        time.sleep(0.6)
        # Connected well before the key: connecting makes KWin draw a frame of its own.
        log = session.input("sleep", "300", "type", letter, "sleep", "300", presses=True)
        presses.append(next(line[1] for line in log if line[0] == "press"))
        time.sleep(0.4)
        session.input("key", "1")
        time.sleep(0.3)
        session.input("key", "1")
        time.sleep(0.5)
    frames = session.stop()
    first = []
    for letter, press in zip(LETTERS, presses):
        near = [f for f in frames if press < f["start"] < press + 700e6]
        ms = [[(f[k] - press) / 1e6 for k in ("start", "end", "flip")] for f in near]
        print(letter, " ".join("%.0f-%.0f/%.0f" % tuple(m) for m in ms))
        first.append(ms[0][2])
    half = len(first) // 2
    print("first time %.0f ms, again %.0f ms" % (statistics.median(first[:half]), statistics.median(first[half:])))


if __name__ == "__main__":
    folder = sys.argv[1] if len(sys.argv) > 1 else REPO
    sys.exit(inner(folder) if "SEARCH_BASE" in os.environ else outer(folder))
