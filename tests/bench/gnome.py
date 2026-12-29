#!/usr/bin/python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Measures GNOME Shell's own Overview on this machine, to compare with bench.py.

    tests/bench/gnome.py [--runs 30]

GNOME Shell runs hidden at 2560x1440 with the same ten still windows. Needs gnome-shell, python-dbusmock,
qt6-declarative and gcc. The Overview is opened by the call the Super key makes (Main.overview.toggle), and the
times of the frames come from GNOME Shell itself (the stage's before-paint and presented signals), which is the
same thing KWin's frame log gives bench.py. GNOME switches its animations off when it draws without a graphics
card, so there it opens in one or two frames. "Search" is taken from screenshots, as in bench.py, and needs
python-pillow.
"""
import argparse
import io
import json
import os
import shutil
import statistics
import subprocess
import sys
import tempfile
import time

import bench

HERE = os.path.dirname(os.path.abspath(__file__))

WATCH = """
(function () {
    const GLib = imports.gi.GLib;
    const log = {start: 0, frames: []};
    globalThis.benchLog = log;
    let begun = 0;
    const stage = global.stage;
    globalThis.benchIds = [
        stage.connect('before-paint', () => { begun = GLib.get_monotonic_time(); }),
        stage.connect('after-paint', () => { log.frames.push([begun, GLib.get_monotonic_time()]); }),
        // The picture is finished only when it is handed over, which is later than the end of painting.
        stage.connect('presented', () => {
            const last = log.frames[log.frames.length - 1];
            if (last && last.length === 2)
                last[1] = GLib.get_monotonic_time();
            if (last)
                last[2] = true;
        }),
    ];
    log.start = GLib.get_monotonic_time();
    %s
})()
"""
COLLECT = """
(function () {
    for (const id of globalThis.benchIds)
        global.stage.disconnect(id);
    return globalThis.benchLog;
})()
"""


def shell(code):
    out = subprocess.run(["gdbus", "call", "--session", "-d", "org.gnome.Shell", "-o", "/org/gnome/Shell",
                          "-m", "org.gnome.Shell.Eval", code], capture_output=True, text=True).stdout.strip()
    if not out.startswith("(true"):
        sys.exit("GNOME Shell refused: " + out)
    # The answer is a quoted piece of JSON.
    text = eval(out[len("(true, "):-1])
    return json.loads(text) if text else ""


def burst(log):
    """The frames from the call until GNOME stops drawing for 100 ms, as (start, end) in ms after the call."""
    frames = []
    for begun, done, *_ in log["frames"]:
        if begun < log["start"]:
            continue
        if frames and (begun - log["start"]) / 1000 - frames[-1][1] >= 100:
            break
        frames.append(((begun - log["start"]) / 1000, (done - log["start"]) / 1000))
    return frames


def shot(area, path):
    from PIL import Image
    subprocess.run(["gdbus", "call", "--session", "-d", "org.gnome.Shell.Screenshot", "-o", "/org/gnome/Shell/Screenshot",
                    "-m", "org.gnome.Shell.Screenshot.ScreenshotArea", *map(str, area), "false", path],
                   capture_output=True)
    with open(path, "rb") as file:
        return Image.open(io.BytesIO(file.read())).convert("RGB").tobytes()


def inner(args):
    quiet = subprocess.DEVNULL
    address = subprocess.run(["dbus-daemon", "--session", "--fork", "--print-address"], capture_output=True, text=True).stdout.strip()
    os.environ["DBUS_SYSTEM_BUS_ADDRESS"] = address
    # GNOME Shell wants a login service on the system bus. This is a stand-in.
    mock = subprocess.Popen([sys.executable, "-m", "dbusmock", "--template", "logind"], stdout=quiet, stderr=quiet)
    time.sleep(1.5)
    env = dict(os.environ)
    if not (os.path.isdir("/dev/dri") and any(name.startswith("renderD") for name in os.listdir("/dev/dri"))):
        env["LD_PRELOAD"] = os.path.join(args.tools, "no-gpu.so")
    log = open(os.path.join(args.dir, "shell.log"), "w")
    gnome = subprocess.Popen(["gnome-shell", "--headless", "--virtual-monitor", f"{args.width}x{args.height}",
                              "--wayland-display", "wayland-bench", "--no-x11", "--unsafe-mode"],
                             cwd=args.dir, env=env, stdout=log, stderr=log)
    for _ in range(60):
        time.sleep(0.5)
        probe = subprocess.run(["gdbus", "call", "--session", "-d", "org.gnome.Shell", "-o", "/org/gnome/Shell",
                                "-m", "org.gnome.Shell.Eval", "1"], capture_output=True, text=True)
        if probe.stdout.startswith("(true"):
            break
        if gnome.poll() is not None:
            sys.exit("GNOME Shell stopped. See " + log.name)
    else:
        sys.exit("GNOME Shell did not start. See " + log.name)
    os.environ["WAYLAND_DISPLAY"] = "wayland-bench"
    os.environ["QT_QPA_PLATFORM"] = "wayland"
    time.sleep(3)
    shell("Main.overview.hide()")

    qml = bench.find(["qml6", "qml-qt6"], ["/usr/lib/qt6/bin/qml", "/usr/lib64/qt6/bin/qml"])
    children = []
    for spec in bench.WINDOWS:
        domain, app, rest = spec.split(";", 2)
        program = os.path.join(args.dir, app)
        if not os.path.exists(program):
            shutil.copy(qml, program)
        children.append(subprocess.Popen([program, os.path.join(HERE, "window.qml"), "--", domain + ";" + rest],
                                         stdout=quiet, stderr=quiet))
        time.sleep(0.4)
    time.sleep(4)

    settle = args.settle
    result = {"windows": shell("String(global.get_window_actors().length)"),
              "renderer": shell("String(global.stage.context.get_backend().get_cogl_context().get_driver_vendor?.() ?? '')"),
              "animations": shell("String(imports.gi.St.Settings.get().enable_animations)"),
              "opens": [], "searches": []}
    for _ in range(2):
        shell("Main.overview.show()")
        time.sleep(settle)
        shell("Main.overview.hide()")
        time.sleep(settle)
    for run in range(args.runs):
        shell(WATCH % "Main.overview.toggle();")
        time.sleep(settle)
        result["opens"].append(burst(shell(COLLECT)))
        if run == 0:
            shot((0, 0, args.width, args.height), os.path.join(args.out, "gnome-windows.png"))
        shell("Main.overview.toggle()")
        time.sleep(settle)

    try:
        import PIL  # noqa: F401
        width, height = args.width, args.height
        area = (width // 2 - width * 5 // 32, height * 5 // 72, width * 5 // 16, height * 5 // 24)
        file = os.path.join(args.dir, "area.png")
        for run in range(args.runs):
            shell("Main.overview.show()")
            time.sleep(settle)
            before = shot(area, file)
            pressed = bench.now()
            shell("Main.overview.searchEntry.set_text('%s')" % args.letter)
            samples = []
            end = bench.now() + int(args.search_wait * 1e9)
            while bench.now() < end:
                data = shot(area, file)
                samples.append((bench.now(), data))
            final = samples[-1][1]
            total = bench.distance(before, final)
            for answered, data in samples:
                if total > 0 and bench.distance(data, final) <= total / 2:
                    result["searches"].append((answered - pressed) / 1e6)
                    break
            if run == 0:
                shot((0, 0, width, height), os.path.join(args.out, "gnome-search.png"))
            shell("Main.overview.searchEntry.set_text('')")
            shell("Main.overview.hide()")
            time.sleep(settle)
    except ImportError:
        pass

    for child in children:
        child.terminate()
    gnome.terminate()
    mock.terminate()
    with open(args.result, "w") as out:
        json.dump(result, out)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--runs", type=int, default=30)
    parser.add_argument("--width", type=int, default=2560)
    parser.add_argument("--height", type=int, default=1440)
    parser.add_argument("--settle", type=float, default=None)
    parser.add_argument("--search-wait", type=float, default=None)
    parser.add_argument("--letter", default="k")
    parser.add_argument("--out", default=os.path.join(bench.REPO, "bench-results"))
    parser.add_argument("--inner", action="store_true", help=argparse.SUPPRESS)
    for name in ("dir", "tools", "result"):
        parser.add_argument("--" + name, help=argparse.SUPPRESS)
    args = parser.parse_args()
    if args.inner:
        inner(args)
        return

    os.makedirs(args.out, exist_ok=True)
    work = tempfile.mkdtemp(prefix="gnome-bench-")
    tools = os.path.join(work, "tools")
    os.makedirs(tools)
    subprocess.run(["gcc", "-shared", "-fPIC", "-O1", "-o", os.path.join(tools, "no-gpu.so"),
                    os.path.join(bench.REPO, "tests/no-gpu.c"), "-ldl"], check=True)
    software = not (os.path.isdir("/dev/dri") and any(n.startswith("renderD") for n in os.listdir("/dev/dri")))
    if args.settle is None:
        args.settle = 2.5 if software else 1.2
    if args.search_wait is None:
        args.search_wait = 3 if software else 1.5
    home = os.path.join(work, "home")
    for part in ("config", "data", "cache", "state", "run", "home"):
        os.makedirs(os.path.join(home, part))
    os.chmod(os.path.join(home, "run"), 0o700)
    env = {key: value for key, value in os.environ.items() if key not in ("WAYLAND_DISPLAY", "DISPLAY", "WAYLAND_SOCKET")}
    env.update(HOME=home + "/home", XDG_CONFIG_HOME=home + "/config", XDG_DATA_HOME=home + "/data",
               XDG_CACHE_HOME=home + "/cache", XDG_STATE_HOME=home + "/state", XDG_RUNTIME_DIR=home + "/run")
    result_file = os.path.join(home, "result.json")
    subprocess.run(["dbus-run-session", "--", sys.executable, os.path.abspath(__file__), "--inner", "--dir", home,
                    "--tools", tools, "--result", result_file, "--runs", str(args.runs), "--width", str(args.width),
                    "--height", str(args.height), "--settle", str(args.settle), "--search-wait", str(args.search_wait),
                    "--letter", args.letter, "--out", args.out], env=env, check=True)
    with open(result_file) as file:
        result = json.load(file)

    drawn, shown, settled, intervals, renders, dropped = [], [], [], [], [], []
    refresh = 1000 / 60
    for frames in result["opens"]:
        if not frames:
            continue
        drawn.append(frames[0][1])
        shown.append(-(-frames[0][1] // refresh) * refresh)
        settled.append(frames[-1][1])
        missed = 0
        for (_, earlier), (_, later) in zip(frames, frames[1:]):
            intervals.append(later - earlier)
            missed += max(0, round((later - earlier) / refresh) - 1)
        renders += [done - begun for begun, done in frames]
        dropped.append(missed)
    version = subprocess.run(["gnome-shell", "--version"], capture_output=True, text=True).stdout.strip()
    count = statistics.mean(len(frames) for frames in result["opens"]) if result["opens"] else 0
    lines = [
        f"{version}, {args.width}x{args.height}, {result['windows']} windows, {args.runs} runs, "
        f"{'software drawing' if software else 'graphics card'}, animations {'on' if result['animations'] == 'true' else 'off'}. "
        "Median / 95th percentile / worst.",
        "",
        "| | GNOME Shell |",
        "| --- | --- |",
        f"| 1. Overview asked for to first frame drawn (ms) | {bench.spread(drawn)} |",
        f"| 1. The same, at the next 60 Hz refresh (ms) | {bench.spread(shown)} |",
        f"| 2. Overview asked for to settled (ms) | {bench.spread(settled)} |",
        f"| 3. Time between frames while opening (ms) | {bench.spread(intervals, 1)} |",
        f"| 3. Time GNOME spends drawing one frame (ms) | {bench.spread(renders, 1)} |",
        f"| 3. Dropped frames per opening (60 Hz) | {bench.spread(dropped)} of {count:.1f} drawn |",
        f"| 4. Letter typed to results visible (ms) | {bench.spread(result['searches'])} |",
    ]
    table = "\n".join(lines)
    print(table)
    with open(os.path.join(args.out, "gnome.md"), "w") as out:
        out.write(table + "\n")
    with open(os.path.join(args.out, "gnome.json"), "w") as out:
        json.dump(result, out)
    shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    main()
