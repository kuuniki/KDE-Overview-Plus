#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Measures typing a whole word: when the complete results of each letter are on the screen.

    tests/bench/letters.py [FOLDER]

FOLDER is a checkout with package/ in it (default: this one). In one opened overview it types k, o, n, s one after the
other and deletes them again, then does the same once more. For every key it prints when the screen was complete, in ms
after the key went down: the end of the first frame that began after the results last changed. "steps" is in how many
frames the results changed. Then the medians: the first letter, the letters after it, and deleting the search, each for
the first time and for the second time. Takes about a minute.

The test copy of the overview gets two lines that say when the results change, so it only works for versions whose
SearchResults.qml has "shown" and "apps".

The whole run is done twice and the second one counts, because the graphics driver keeps what it has prepared on disk
and a computer that has shown the overview before has that. With --cold only one run is done, with empty caches, which
is what the very first search on a computer costs (and what bench.py and search.py measure).
"""
import argparse, os, re, shutil, statistics, subprocess, sys, tempfile, time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import bench

WORD = "kons"
MARK = "    onKeyChanged: {\n"
LINES = ("    onShownChanged: console.log('TYPING results', Date.now())\n"
         "    onAppsChanged: console.log('TYPING results', Date.now())\n")
GONE = "    onSearchingChanged: {\n"
GONE_LINE = "        console.log('TYPING results', Date.now());\n"


def outer(folder, cold):
    base = tempfile.mkdtemp(prefix="kde-overview-typing-")
    for name in ("config", "data/kwin/effects", "cache", "state", "run", "home", "tools"):
        os.makedirs(f"{base}/{name}")
    os.chmod(f"{base}/run", 0o700)
    package = os.path.join(os.path.abspath(folder), "package")
    copy = f"{base}/data/kwin/effects/kdeoverview"
    shutil.copytree(package, copy)
    for name, mark, lines in (("SearchResults.qml", MARK, LINES + MARK), ("Overview.qml", GONE, GONE + GONE_LINE)):
        path = f"{copy}/contents/ui/app/{name}"
        text = open(path).read()
        if mark not in text:
            sys.exit(f"{name} of this version has no place for the test's lines.")
        open(path, "w").write(text.replace(mark, lines, 1))
    with open(f"{base}/config/kwinrc", "w") as f:
        f.write("[Plugins]\nkdeoverviewEnabled=true\n")
    subprocess.run(["bash", f"{REPO}/tests/build-tools.sh", f"{base}/tools"], check=True)
    subprocess.run(["gcc", "-shared", "-fPIC", "-O1", "-o", f"{base}/tools/no-gpu.so", f"{REPO}/tests/no-gpu.c", "-ldl"],
                   check=True)
    env = dict(os.environ, TYPING_BASE=base, HOME=f"{base}/home", XDG_CONFIG_HOME=f"{base}/config",
               XDG_DATA_HOME=f"{base}/data", XDG_CACHE_HOME=f"{base}/cache", XDG_STATE_HOME=f"{base}/state",
               XDG_RUNTIME_DIR=f"{base}/run", XDG_CURRENT_DESKTOP="KDE", XDG_MENU_PREFIX="plasma-",
               QT_FORCE_STDERR_LOGGING="1", LANG="C.UTF-8", FAKEINPUT_HOLD="80")
    code = 0
    for run in ("warm-up", "counted")[1 if cold else 0:]:
        for name in os.listdir(base):
            if name.startswith("kwin perf statistics") or name == "kwin.log":
                os.remove(f"{base}/{name}")
        code = subprocess.run(["dbus-run-session", "--", sys.executable, os.path.abspath(__file__), folder],
                              env=dict(env, TYPING_QUIET="1" if run == "warm-up" else ""),
                              stderr=subprocess.DEVNULL).returncode
    shutil.rmtree(base, ignore_errors=True)
    return code


def inner(folder):
    base = os.environ["TYPING_BASE"]
    session = bench.Session(argparse.Namespace(dir=base, tools=f"{base}/tools", width=2560, height=1440, out=base,
                                               package=os.path.join(os.path.abspath(folder), "package"), label="typing"))
    session.start()
    session.open_windows()
    # Long enough for the kept picture and for everything that is prepared after login.
    time.sleep(12)
    keys = []
    for again in (False, True, True, True):
        session.input("key", "125", "sleep", "500")
        time.sleep(1.5)
        for at, letter in enumerate(WORD):
            # The test keyboard connects well before the key and stays well after it: both its coming and its going
            # make KWin draw a frame of its own.
            log = session.input("sleep", "300", "type", letter, "sleep", "700", presses=True)
            keys.append(("first letter" if at == 0 else "next letter", again, letter,
                         next(line[1] for line in log if line[0] == "press")))
            time.sleep(0.5)
        for at in range(len(WORD)):
            log = session.input("sleep", "300", "key", "14", "sleep", "700", presses=True)
            if at == len(WORD) - 1:
                keys.append(("search deleted", again, "<", next(line[1] for line in log if line[0] == "press")))
            time.sleep(0.3)
        session.input("key", "1", "sleep", "500")
        time.sleep(1.5)
    frames = session.stop()
    if os.environ.get("TYPING_QUIET"):
        return 0
    # QML's clock counts from 1970, KWin's frame log from when the computer started.
    offset = time.time() * 1000 - time.monotonic_ns() / 1e6
    changes = [int(ms) - offset for ms in re.findall(r"TYPING results (\d+)", open(f"{base}/kwin.log", errors="replace").read())]
    times = {}
    for kind, again, letter, press in keys:
        press /= 1e6
        after = sorted(set(round(change) for change in changes if press - 10 <= change < press + 700))
        last = after[-1] if after else press
        ends = [frame["end"] / 1e6 - press for frame in frames if frame["start"] / 1e6 >= last - 3]
        done = ends[0] if ends else float("nan")
        # In how many frames the results changed: the frames that each were the first to begin after a change
        firsts = set()
        for change in after:
            later = [frame["start"] for frame in frames if frame["start"] / 1e6 >= change - 3]
            if later:
                firsts.add(later[0])
        steps = len(firsts)
        print("%-14s %s %s complete after %4.0f ms, steps %d" % (kind, "again" if again else "first", letter, done, steps))
        if os.environ.get("TYPING_FRAMES"):
            print("   changed at", " ".join("%.0f" % (change - press) for change in after), "| frames",
                  " ".join("%.0f-%.0f" % (frame["start"] / 1e6 - press, frame["end"] / 1e6 - press) for frame in frames
                           if press - 100 <= frame["start"] / 1e6 <= press + 400))
        times.setdefault((kind, again), []).append(done)
    for kind in ("first letter", "next letter", "search deleted"):
        print("%-14s first time %.0f ms, again %.0f ms" % (kind, statistics.median(times[(kind, False)]),
                                                           statistics.median(times[(kind, True)])))


if __name__ == "__main__":
    cold = "--cold" in sys.argv
    rest = [arg for arg in sys.argv[1:] if arg != "--cold"]
    folder = rest[0] if rest else REPO
    sys.exit(inner(folder) if "TYPING_BASE" in os.environ else outer(folder, cold))
