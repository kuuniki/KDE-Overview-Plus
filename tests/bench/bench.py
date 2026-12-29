#!/usr/bin/python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Measures how fast the Overview is, the same way for any version of it.

    tests/bench/bench.py                 the files in this folder's checkout
    tests/bench/bench.py main .          the main branch, then this checkout
    tests/bench/bench.py --runs 50 v1.0.0 /some/other/checkout

Each version runs in its own hidden KWin at 2560x1440 with ten still windows, its own empty settings and the
installed KDE. Nothing touches the running desktop. Needs kwin, layer-shell-qt, qt6-declarative, python-dbus, gcc,
wayland and plasma-wayland-protocols.

What is measured, and how:
  first frame    Meta is released -> the first frame KWin draws after that. Nothing else moves, so it is the Overview.
                 "Drawn" is when KWin finished the frame, "on screen" the 60 Hz refresh that would show it.
  first change   the same moment, found the other way: screenshots in a loop until the dock's place at the bottom
                 has changed, and until the screen's left edge has, where the wallpaper starts to shrink.
                 KWin takes a screenshot with the next frame it draws, so a frame that is already under way
                 is missed and the following one is caught. The median is sound, the worst values are too high.
  settled        Meta is released -> the finished picture is on screen. Screenshots of a thin line across the
                 windows, in a loop, find the last screenshot that still shows something else. The first frame KWin
                 starts after that screenshot was asked for counts as the finished picture, and its time comes
                 from KWin's log. For a version that animates this can be one frame too early.
                 Also: Meta is released -> the last frame before KWin stops drawing for 100 ms. That frame
                 can show the same picture again, and from then on the Overview reacts to the pointer.
  frame time     time between the frames in between. A frame that misses a 60 Hz refresh counts as dropped.
  search         a letter is pressed -> the first frame after it is on screen. No screenshots are taken meanwhile,
                 because they slow KWin down. Whether that frame already holds the results is checked apart: one
                 screenshot, asked for right after the letter, has to look like the final results.
  idle           KWin's CPU use and memory with the Overview closed, minus the same KWin without the Overview.
Frame times come from KWin's own log (KWIN_LOG_PERFORMANCE_DATA).
"""
import argparse
import json
import os
import shutil
import signal
import statistics
import struct
import subprocess
import sys
import tempfile
import threading
import time
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
META = "125"
WINDOWS = [
    "kde.org;dolphin;Files;#2980b9;1100;760", "kde.org;konsole;Terminal;#31363b;900;560",
    "kde.org;kwrite;Notes;#27ae60;820;900", "kde.org;kcalc;Calculator;#f67400;420;640",
    ";systemsettings;Settings;#7f8c8d;1280;860", "kde.org;dolphin;Downloads;#2980b9;980;640",
    "kde.org;konsole;Build log;#31363b;1400;500", "kde.org;kwrite;Report;#27ae60;1000;1200",
    "example.org;browser;Browser;#da4453;1700;1100", "example.org;mail;Mail;#8e44ad;1300;800",
]


def now():
    return time.clock_gettime_ns(time.CLOCK_MONOTONIC)


def find(names, extra=()):
    for name in names:
        path = shutil.which(name)
        if path:
            return path
    for path in extra:
        if os.path.exists(path):
            return path
    sys.exit("missing: " + " or ".join(names))


def busctl(*args):
    done = subprocess.run(["busctl", "--user", *args], capture_output=True, text=True)
    return done.stdout.strip()


def effect(method, name):
    return busctl("call", "org.kde.KWin", "/Effects", "org.kde.kwin.Effects", method, "s", name)


# --- One version, inside its own D-Bus session ---------------------------------------------------

class Session:
    def __init__(self, args):
        self.args = args
        self.dir = args.dir
        self.tools = args.tools
        self.children = []
        self.kwin = None

    def start(self):
        env = dict(os.environ)
        # KWin draws with the processor when there is no graphics card.
        if not (os.path.isdir("/dev/dri") and any(name.startswith("renderD") for name in os.listdir("/dev/dri"))):
            env["LD_PRELOAD"] = os.path.join(self.tools, "no-gpu.so")
        env["KWIN_LOG_PERFORMANCE_DATA"] = "1"
        env["KWIN_WAYLAND_NO_PERMISSION_CHECKS"] = "1"
        log = open(os.path.join(self.dir, "kwin.log"), "w")
        self.kwin = subprocess.Popen(
            ["kwin_wayland", "--virtual", "--width", str(self.args.width), "--height", str(self.args.height),
             "--no-lockscreen", "--socket", "wayland-bench"], cwd=self.dir, env=env, stdout=log, stderr=log)
        for _ in range(120):
            if effect("isEffectLoaded", "overview").startswith("b"):
                break
            if self.kwin.poll() is not None:
                sys.exit("KWin stopped. See " + log.name)
            time.sleep(0.25)
        else:
            sys.exit("KWin did not start. See " + log.name)
        os.environ["WAYLAND_DISPLAY"] = "wayland-bench"
        os.environ["QT_QPA_PLATFORM"] = "wayland"
        if self.args.package:
            for _ in range(15):
                if effect("isEffectLoaded", "kde-overview") == "b true" or effect("loadEffect", "kde-overview") == "b true":
                    break
                time.sleep(1)
            else:
                sys.exit("KWin could not load the Overview. See " + log.name)

    def open_windows(self):
        qml = find(["qml6", "qml-qt6"], ["/usr/lib/qt6/bin/qml", "/usr/lib64/qt6/bin/qml"])
        quiet = subprocess.DEVNULL
        self.children.append(subprocess.Popen([qml, os.path.join(HERE, "wallpaper.qml")], stdout=quiet, stderr=quiet))
        time.sleep(1)
        bin_dir = os.path.join(self.dir, "bin")
        os.makedirs(bin_dir, exist_ok=True)
        for spec in WINDOWS:
            domain, app, rest = spec.split(";", 2)
            # The app id comes from the program's name, so each "app" is a copy of the QML runner.
            program = os.path.join(bin_dir, app)
            if not os.path.exists(program):
                shutil.copy(qml, program)
            self.children.append(subprocess.Popen([program, os.path.join(HERE, "window.qml"), "--", domain + ";" + rest],
                                                  stdout=quiet, stderr=quiet))
            time.sleep(0.4)
        time.sleep(3)

    def input(self, *commands, presses=False):
        env = dict(os.environ)
        if presses:
            env["FAKEINPUT_PRESSES"] = "1"
        out = subprocess.run([os.path.join(self.tools, "fakeinput"), *commands], capture_output=True, text=True, env=env).stdout
        return [(line.split()[0], int(line.split()[2])) for line in out.splitlines()]

    def is_open(self):
        return "kde-overview" in busctl("get-property", "org.kde.KWin", "/Effects", "org.kde.kwin.Effects", "activeEffects")

    def capture(self, area=None):
        import dbus
        from dbus import types
        if not hasattr(self, "shots"):
            self.shots = dbus.Interface(dbus.SessionBus().get_object("org.kde.KWin", "/org/kde/KWin/ScreenShot2"),
                                        "org.kde.KWin.ScreenShot2")
        read, write = os.pipe()
        chunks = []

        def drain():
            with os.fdopen(read, "rb") as pipe:
                chunks.append(pipe.read())

        reader = threading.Thread(target=drain, daemon=True)
        reader.start()
        try:
            if area:
                meta = self.shots.CaptureArea(*area, {}, types.UnixFd(write))
            else:
                meta = self.shots.CaptureActiveScreen({}, types.UnixFd(write))
        finally:
            os.close(write)
        reader.join()
        return {"width": int(meta["width"]), "height": int(meta["height"]), "stride": int(meta["stride"]),
                "format": int(meta["format"]), "data": chunks[0]}

    def save(self, name):
        shot = self.capture()
        write_png(os.path.join(self.args.out, f"{self.args.label}-{name}.png"), shot)

    def usage(self):
        with open(f"/proc/{self.kwin.pid}/stat") as stat:
            fields = stat.read().rsplit(")", 1)[1].split()
        ticks = int(fields[11]) + int(fields[12])
        memory = {}
        with open(f"/proc/{self.kwin.pid}/smaps_rollup") as rollup:
            for line in rollup:
                parts = line.split()
                if parts[0] in ("Rss:", "Pss:"):
                    memory[parts[0][:-1].lower()] = int(parts[1]) / 1024
        return ticks / os.sysconf("SC_CLK_TCK"), memory

    def stop(self):
        for child in self.children:
            child.terminate()
        time.sleep(0.5)
        self.kwin.send_signal(signal.SIGTERM)
        try:
            self.kwin.wait(10)
        except subprocess.TimeoutExpired:
            self.kwin.kill()
        frames = []
        for name in os.listdir(self.dir):
            if name.startswith("kwin perf statistics"):
                with open(os.path.join(self.dir, name)) as log:
                    next(log)
                    for line in log:
                        cells = line.split(",")
                        frames.append({"flip": int(cells[1]), "start": int(cells[2]), "end": int(cells[3]),
                                       "refresh": int(cells[5])})
        frames.sort(key=lambda frame: frame["start"])
        return frames


def write_png(path, shot):
    width, height, stride, data = shot["width"], shot["height"], shot["stride"], shot["data"]
    rgba = 16 <= shot["format"] <= 18
    rows = bytearray()
    for y in range(height):
        row = bytearray(data[y * stride:y * stride + width * 4])
        if not rgba:
            row[0::4], row[2::4] = row[2::4], row[0::4]
        row[3::4] = b"\xff" * width
        rows += b"\0" + row

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))

    with open(path, "wb") as png:
        png.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
                  + chunk(b"IDAT", zlib.compress(bytes(rows), 6)) + chunk(b"IEND", b""))


def distance(a, b):
    # Every 23rd byte is plenty, and keeps this quick.
    return sum(abs(x - y) for x, y in zip(a[::23], b[::23]))


def inner(args):
    os.environ["FAKEINPUT_HOLD"] = str(args.hold)
    session = Session(args)
    session.start()
    session.open_windows()
    result = {"label": args.label, "opens": [], "letters": [], "checks": [], "failed": 0}
    info = busctl("call", "org.kde.KWin", "/KWin", "org.kde.KWin", "supportInformation")
    for key in ("OpenGL renderer string", "OpenGL version string", "KWin version", "Qt Version"):
        for line in info.replace("\\n", "\n").splitlines():
            if line.startswith(key):
                result[key] = line.split(":", 1)[1].strip()
                break

    if args.package:
        settle = args.settle
        # Not counted: the first opening after KWin starts.
        for _ in range(2):
            session.input("key", META)
            time.sleep(settle)
        for run in range(args.runs):
            # Connected well before the key: connecting makes KWin draw a frame of its own.
            release = session.input("sleep", "300", "key", META)[-1][1]
            time.sleep(settle)
            if not session.is_open():
                result["failed"] += 1
            if run == 0:
                session.save("windows")
            session.input("key", META)
            time.sleep(settle)
            if session.is_open():
                result["failed"] += 1
            result["opens"].append(release)

        width, height = args.width, args.height
        places = {"dock": (width // 2 - 100, height - 70, 200, 30), "edge": (0, height // 2 - 120, 10, 240)}
        result["changes"] = {name: [] for name in places}
        # One place at a time: a screenshot of one would make the loop miss a frame at the other.
        for name, place in places.items():
            for run in range(args.runs):
                before = session.capture(place)["data"]
                key = subprocess.Popen([os.path.join(args.tools, "fakeinput"), "sleep", "150", "key", META],
                                       stdout=subprocess.PIPE, text=True)
                seen = []
                end = now() + int(settle * 1e9)
                while now() < end:
                    data = session.capture(place)["data"]
                    if distance(data, before) > 2 * len(data[::23]):
                        seen.append(now())
                release = int(key.communicate()[0].split()[2])
                # A screenshot that shows the change was finished after the key, whenever it was asked for.
                times = [(answered - release) / 1e6 for answered in seen if answered >= release]
                if times:
                    result["changes"][name].append(times[0])
                session.input("key", META)
                time.sleep(settle)

        # The finished picture: a thin line across the windows, from the key until it stops changing.
        line = (0, height * 9 // 20, width, 4)
        result["finished"] = []
        for run in range(args.runs):
            key = subprocess.Popen([os.path.join(args.tools, "fakeinput"), "sleep", "150", "key", META],
                                   stdout=subprocess.PIPE, text=True)
            samples = []
            end = now() + int(settle * 1e9)
            while now() < end:
                asked = now()
                data = session.capture(line)["data"]
                samples.append((asked, now(), data))
            release = int(key.communicate()[0].split()[2])
            final = samples[-1][2]
            limit = len(final[::23]) // 2
            last_other = max((i for i, sample in enumerate(samples) if distance(sample[2], final) > limit), default=-1)
            if last_other + 1 < len(samples) and samples[last_other + 1][1] >= release:
                # The picture was finished some time after the last screenshot that shows something else was asked for.
                result["finished"].append([release, max(release, samples[last_other][0] if last_other >= 0 else 0)])
            else:
                result["failed"] += 1
            session.input("key", META)
            time.sleep(settle)

        area = (width // 2 - width * 5 // 32, height * 5 // 72, width * 5 // 16, height * 5 // 24)
        for run in range(args.runs):
            session.input("key", META)
            time.sleep(settle)
            log = session.input("sleep", "300", "type", args.letter, "sleep", "300", presses=True)
            result["letters"].append(next(moment for kind, moment in log if kind == "press"))
            time.sleep(settle)
            if run == 0:
                session.save("search")
            session.input("key", META)
            time.sleep(settle)
            if session.is_open():
                # A version may need a second press to leave the search.
                session.input("key", "1")
                session.input("key", "1")
                time.sleep(settle)

        # One screenshot right after the letter: are the results there at once?
        for run in range(min(args.runs, 10)):
            session.input("key", META)
            time.sleep(settle)
            before = session.capture(area)["data"]
            typing = subprocess.Popen([os.path.join(args.tools, "fakeinput"), "sleep", "300", "type", args.letter],
                                      stdout=subprocess.PIPE, text=True, env=dict(os.environ, FAKEINPUT_PRESSES="1"))
            time.sleep(0.32)
            asked = now()
            early = session.capture(area)["data"]
            answered = now()
            press = [int(line.split()[2]) for line in typing.communicate()[0].splitlines() if line.startswith("press")][0]
            time.sleep(settle)
            final = session.capture(area)["data"]
            if asked >= press:
                result["checks"].append([(asked - press) / 1e6, (answered - press) / 1e6,
                                         distance(early, final) / max(1, distance(before, final))])
            session.input("key", "1")
            session.input("key", "1")
            time.sleep(settle)

        session.input("down", META, "key", "30", "up", META)
        time.sleep(settle + 1)
        session.save("apps")
        session.input("key", META)
        time.sleep(settle)
        if session.is_open():
            session.input("key", "1")
            session.input("key", "1")
    else:
        time.sleep(5)

    time.sleep(3)
    cpu_before, _ = session.usage()
    time.sleep(args.idle)
    cpu_after, memory = session.usage()
    result["idle_cpu"] = (cpu_after - cpu_before) / args.idle * 100
    result["memory"] = memory
    result["frames"] = session.stop()
    with open(args.result, "w") as out:
        json.dump(result, out)


# --- All versions --------------------------------------------------------------------------------

def spread(values, digits=0):
    if not values:
        return "-"
    values = sorted(values)
    p95 = values[min(len(values) - 1, max(0, -(-len(values) * 95 // 100) - 1))]
    return " / ".join(f"{v:.{digits}f}" for v in (statistics.median(values), p95, values[-1]))


def analyse(result):
    frames = result["frames"]
    first, drawn, settled, intervals, renders, dropped = [], [], [], [], [], []
    for release in result["opens"]:
        burst = []
        for frame in frames:
            if frame["start"] <= release:
                continue
            shown = max(frame["flip"], frame["end"])
            if burst and frame["start"] - burst[-1][0] >= 100e6:
                break
            burst.append((shown, frame))
        if not burst:
            continue
        first.append((burst[0][0] - release) / 1e6)
        drawn.append((burst[0][1]["end"] - release) / 1e6)
        settled.append((burst[-1][0] - release) / 1e6)
        missed = 0
        for (earlier, _), (later, frame) in zip(burst, burst[1:]):
            intervals.append((later - earlier) / 1e6)
            missed += max(0, round((later - earlier) / frame["refresh"]) - 1)
        renders += [(frame["end"] - frame["start"]) / 1e6 for _, frame in burst]
        dropped.append(missed)
    finished = []
    for release, since in result.get("finished", []):
        shown = [max(frame["flip"], frame["end"]) for frame in frames if frame["start"] >= since]
        if shown:
            finished.append((min(shown) - release) / 1e6)
    letters = []
    for press in result["letters"]:
        shown = [max(frame["flip"], frame["end"]) for frame in frames if frame["start"] >= press]
        if shown:
            letters.append((min(shown) - press) / 1e6)
    return {"letters": letters, "finished": finished, "first": first, "drawn": drawn, "settled": settled, "intervals": intervals, "renders": renders, "dropped": dropped,
            "frames": [len(first) and (len(intervals) + len(first)) / len(first)]}


def machine():
    cpu = "?"
    with open("/proc/cpuinfo") as info:
        for line in info:
            if line.startswith("model name"):
                cpu = line.split(":", 1)[1].strip()
                break
    with open("/proc/meminfo") as info:
        ram = int(info.readline().split()[1]) / 1024 / 1024
    return f"{cpu}, {os.cpu_count()} threads, {ram:.0f} GB RAM"


def prepare(version, work):
    """Returns (label, folder of the effect package)."""
    if os.path.isdir(os.path.join(version, "package")):
        label = "this checkout" if os.path.abspath(version) == REPO else os.path.basename(os.path.abspath(version))
        return label, os.path.join(os.path.abspath(version), "package")
    target = os.path.join(work, "src-" + version.replace("/", "_"))
    os.makedirs(target)
    archive = subprocess.run(["git", "-C", REPO, "archive", version, "package"], capture_output=True)
    if archive.returncode:
        sys.exit(f"{version} is neither a folder with a package nor something git knows")
    subprocess.run(["tar", "-x", "-C", target], input=archive.stdout, check=True)
    return version, os.path.join(target, "package")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("versions", nargs="*", default=["."], help="git branches, tags or commits, or folders")
    parser.add_argument("--runs", type=int, default=30)
    parser.add_argument("--width", type=int, default=2560)
    parser.add_argument("--height", type=int, default=1440)
    parser.add_argument("--idle", type=float, default=30, help="seconds of idle time to measure")
    parser.add_argument("--settle", type=float, default=None, help="seconds to wait after each key")
    parser.add_argument("--letter", default="k")
    parser.add_argument("--hold", type=int, default=80, help="ms a key stays down, like a finger on it")
    parser.add_argument("--out", default=os.path.join(REPO, "bench-results"))
    parser.add_argument("--inner", action="store_true", help=argparse.SUPPRESS)
    for name in ("label", "package", "dir", "tools", "result"):
        parser.add_argument("--" + name, help=argparse.SUPPRESS)
    args = parser.parse_args()
    if args.inner:
        inner(args)
        return

    for tool in ("kwin_wayland", "dbus-run-session", "busctl", "gcc", "wayland-scanner"):
        find([tool])
    os.makedirs(args.out, exist_ok=True)
    work = tempfile.mkdtemp(prefix="kde-overview-bench-")
    tools = os.path.join(work, "tools")
    os.makedirs(tools)
    subprocess.run(["bash", os.path.join(REPO, "tests/build-tools.sh"), tools], check=True)
    subprocess.run(["gcc", "-shared", "-fPIC", "-O1", "-o", os.path.join(tools, "no-gpu.so"),
                    os.path.join(REPO, "tests/no-gpu.c"), "-ldl"], check=True)
    software = not (os.path.isdir("/dev/dri") and any(n.startswith("renderD") for n in os.listdir("/dev/dri")))
    if args.settle is None:
        args.settle = 2.5 if software else 1.2

    versions = [("without", None)] + [prepare(version, work) for version in args.versions]
    results = []
    for number, (label, package) in enumerate(versions):
        print(f"Measuring {label} ...", flush=True)
        home = os.path.join(work, f"run{number}")
        for part in ("config", "data/kwin/effects", "cache", "state", "run", "home"):
            os.makedirs(os.path.join(home, part))
        os.chmod(os.path.join(home, "run"), 0o700)
        if package:
            shutil.copytree(package, os.path.join(home, "data/kwin/effects/kde-overview"))
            with open(os.path.join(home, "config/kwinrc"), "w") as config:
                config.write("[Plugins]\nkde-overviewEnabled=true\n")
        env = {key: value for key, value in os.environ.items() if key not in ("WAYLAND_DISPLAY", "DISPLAY", "WAYLAND_SOCKET")}
        env.update(HOME=home + "/home", XDG_CONFIG_HOME=home + "/config", XDG_DATA_HOME=home + "/data",
                   XDG_CACHE_HOME=home + "/cache", XDG_STATE_HOME=home + "/state", XDG_RUNTIME_DIR=home + "/run",
                   XDG_CURRENT_DESKTOP="KDE", XDG_MENU_PREFIX="plasma-", QT_FORCE_STDERR_LOGGING="1")
        result_file = os.path.join(home, "result.json")
        command = ["dbus-run-session", "--", sys.executable, os.path.abspath(__file__), "--inner",
                   "--label", label.replace(" ", "-").replace("/", "_"), "--dir", home, "--tools", tools,
                   "--result", result_file, "--runs", str(args.runs), "--width", str(args.width),
                   "--height", str(args.height), "--idle", str(args.idle), "--settle", str(args.settle),
                   "--letter", args.letter, "--out", args.out, "--hold", str(args.hold)]
        if package:
            command += ["--package", package]
        subprocess.run(command, env=env, check=True)
        with open(result_file) as file:
            results.append(json.load(file))
        shutil.copy(os.path.join(home, "kwin.log"), os.path.join(args.out, results[-1]["label"] + "-kwin.log"))

    base = results[0]
    lines = [
        f"Machine: {machine()}",
        f"Drawing: {base.get('OpenGL renderer string', '?')} ({'software' if software else 'graphics card'})",
        f"KDE: KWin {base.get('KWin version', '?')}, Qt {base.get('Qt Version', '?')}",
        f"Setup: {args.width}x{args.height}, {len(WINDOWS)} windows, {args.runs} runs each, default settings, "
        f"Meta held for {args.hold} ms and timed from its release. "
        "Each cell is median / 95th percentile / worst.",
        "",
        "| | " + " | ".join(result["label"] for result in results[1:]) + " |",
        "| --- |" + " --- |" * (len(results) - 1),
    ]
    rows = [[] for _ in range(14)]
    for result in results[1:]:
        numbers = analyse(result)
        rows[0].append(spread(numbers["drawn"]))
        rows[1].append(spread(numbers["first"]))
        rows[2].append(spread(result["changes"]["dock"]))
        rows[3].append(spread(result["changes"]["edge"]))
        rows[4].append(spread(numbers["finished"]))
        rows[5].append(spread(numbers["settled"]))
        rows[6].append(spread(numbers["intervals"], 1))
        rows[7].append(spread(numbers["renders"], 1))
        rows[8].append(spread(numbers["dropped"]) + f" of {numbers['frames'][0]:.1f} drawn")
        rows[9].append(spread(numbers["letters"]))
        there = [check for check in result["checks"] if check[2] < 0.05]
        rows[10].append(f"{len(there)} of {len(result['checks'])}")
        rows[11].append(f"{result['idle_cpu'] - base['idle_cpu']:+.2f} ({result['idle_cpu']:.2f} with, {base['idle_cpu']:.2f} without)")
        rows[12].append(f"{result['memory']['pss'] - base['memory']['pss']:+.0f} ({result['memory']['pss']:.0f} with, {base['memory']['pss']:.0f} without)")
        rows[13].append(str(result["failed"]))
        result.update(numbers)
    names = ["1. Meta released to first frame drawn (ms)", "1. Meta released to first frame on screen (ms)",
             "1. Meta released to dock visible in a screenshot (ms)",
             "1. Meta released to workspace moving in a screenshot (ms)", "2. Meta released to the finished picture on screen (ms)",
             "2. Meta released to the last frame drawn (ms)",
             "3. Time between frames while opening (ms)", "3. Time KWin spends drawing one frame (ms)",
             "3. Dropped frames per opening (60 Hz)", "4. Letter pressed to the next frame on screen (ms)",
             "4. Results complete in one screenshot right after the letter",
             "5. Idle CPU added (% of one core)", "5. Memory added (MB)", "Runs that did not work"]
    for name, row in zip(names, rows):
        lines.append(f"| {name} | " + " | ".join(row) + " |")
    table = "\n".join(lines)
    print("\n" + table)
    with open(os.path.join(args.out, "results.md"), "w") as out:
        out.write(table + "\n")
    for result in results:
        result.pop("frames", None)
    with open(os.path.join(args.out, "results.json"), "w") as out:
        json.dump(results, out, indent=1)
    print(f"\nScreenshots and numbers are in {args.out}")
    shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    main()
