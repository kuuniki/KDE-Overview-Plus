#!/usr/bin/python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Measures GNOME Shell's own Overview on this machine, to compare with bench.py.

    tests/bench/gnome.py [--runs 30]

GNOME Shell runs hidden at 2560x1440 with the same ten still windows. Needs gnome-shell, python-dbusmock,
qt6-declarative and gcc. A virtual keyboard inside
GNOME Shell presses the real keys. Like bench.py, opening is timed from the release of the Super key and search from
the press of the letter, and the times of the frames come from GNOME Shell itself (the stage's before-paint, after-paint
and presented signals), which is the same thing KWin's frame log gives bench.py. A frame counts for search when GNOME's
list of results is visible in it. Before that GNOME shows "Searching…", because it waits 150 ms after a letter before it
asks for results; that frame has its own row. GNOME switches its animations off when it draws without a graphics card,
so there it opens in one or two frames. Pictures of both screens are saved if python-pillow is installed.
"""
import argparse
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

SETUP = """
(function () {
    const {GLib, Clutter} = imports.gi;
    const keyboard = global.stage.context.get_backend().get_default_seat()
        .create_virtual_device(Clutter.InputDeviceType.KEYBOARD_DEVICE);
    const results = Main.overview.searchController._searchResults;
    globalThis.benchPress = function (code, hold) {
        const log = {press: 0, release: 0, frames: []};
        globalThis.benchLog = log;
        let begun = 0;
        globalThis.benchIds = [
            global.stage.connect('before-paint', () => { begun = GLib.get_monotonic_time(); }),
            global.stage.connect('after-paint', () => {
                log.frames.push([begun, GLib.get_monotonic_time(), results.mapped && results._scrollView.visible]);
            }),
            // The picture is finished only when it is handed over, which is later than the end of painting.
            global.stage.connect('presented', () => {
                const last = log.frames[log.frames.length - 1];
                if (last && !last[3]) {
                    last[1] = GLib.get_monotonic_time();
                    last[3] = true;
                }
            }),
        ];
        GLib.timeout_add(GLib.PRIORITY_DEFAULT, 300, () => {
            log.press = GLib.get_monotonic_time();
            keyboard.notify_key(log.press, code, Clutter.KeyState.PRESSED);
            GLib.timeout_add(GLib.PRIORITY_DEFAULT, hold, () => {
                log.release = GLib.get_monotonic_time();
                keyboard.notify_key(log.release, code, Clutter.KeyState.RELEASED);
                return false;
            });
            return false;
        });
    };
})()
"""
COLLECT = """
(function () {
    for (const id of globalThis.benchIds)
        global.stage.disconnect(id);
    return globalThis.benchLog;
})()
"""
META = 125
LETTERS = dict(zip("qwertyuiop", range(16, 26))) | dict(zip("asdfghjkl", range(30, 39))) | dict(zip("zxcvbnm", range(44, 51)))


def shell(code):
    out = subprocess.run(["gdbus", "call", "--session", "-d", "org.gnome.Shell", "-o", "/org/gnome/Shell",
                          "-m", "org.gnome.Shell.Eval", code], capture_output=True, text=True).stdout.strip()
    if not out.startswith("(true"):
        sys.exit("GNOME Shell refused: " + out)
    # The answer is a quoted piece of JSON.
    text = eval(out[len("(true, "):-1])
    return json.loads(text) if text else ""


def press(code, hold, wait):
    """Presses a key and returns what GNOME drew from then on."""
    shell(f"benchPress({code}, {hold})")
    time.sleep(0.3 + hold / 1000 + wait)
    return shell(COLLECT)


def after(log, key):
    """The frames that began after a key's press or release, as (start, end, results visible), in ms after it."""
    return [((begun - log[key]) / 1000, (done - log[key]) / 1000, results)
            for begun, done, results, *_ in log["frames"] if begun >= log[key]]


def burst(log):
    """The frames of an opening, until GNOME stops drawing for 100 ms."""
    frames = []
    for frame in after(log, "release"):
        if frames and frame[0] - frames[-1][1] >= 100:
            break
        frames.append(frame)
    return frames


def picture(path):
    """Saves the screen, if python-pillow is there."""
    try:
        import PIL  # noqa: F401
    except ImportError:
        return
    subprocess.run(["gdbus", "call", "--session", "-d", "org.gnome.Shell.Screenshot", "-o", "/org/gnome/Shell/Screenshot",
                    "-m", "org.gnome.Shell.Screenshot.Screenshot", "false", "false", path], capture_output=True)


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
              "opens": [], "answers": [], "searches": [], "failed": 0}
    shell(SETUP)
    for _ in range(2):
        press(META, args.hold, settle)
        press(META, args.hold, settle)
    for run in range(args.runs):
        result["opens"].append(burst(press(META, args.hold, settle)))
        if run == 0:
            picture(os.path.join(args.out, "gnome-windows.png"))
        press(META, args.hold, settle)

    for run in range(args.runs):
        press(META, args.hold, settle)
        frames = after(press(LETTERS[args.letter], args.hold, settle), "press")
        if frames:
            result["answers"].append(frames[0][1])
        shown = [done for _, done, results in frames if results]
        if shown:
            result["searches"].append(shown[0])
        else:
            result["failed"] += 1
        if run == 0:
            picture(os.path.join(args.out, "gnome-search.png"))
        shell("Main.overview.searchEntry.set_text('')")
        shell("Main.overview.hide()")
        time.sleep(settle)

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
    parser.add_argument("--hold", type=int, default=80, help="how long a key is held, in ms")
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
                    "--height", str(args.height), "--settle", str(args.settle), "--hold", str(args.hold),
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
        for (_, earlier, _), (_, later, _) in zip(frames, frames[1:]):
            intervals.append(later - earlier)
            missed += max(0, round((later - earlier) / refresh) - 1)
        renders += [done - begun for begun, done, _ in frames]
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
        f"| 1. Super released to first frame drawn (ms) | {bench.spread(drawn)} |",
        f"| 1. The same, at the next 60 Hz refresh (ms) | {bench.spread(shown)} |",
        f"| 2. Super released to the last frame drawn (ms) | {bench.spread(settled)} |",
        f"| 3. Time between frames while opening (ms) | {bench.spread(intervals, 1)} |",
        f"| 3. Time GNOME spends drawing one frame (ms) | {bench.spread(renders, 1)} |",
        f"| 3. Dropped frames per opening (60 Hz) | {bench.spread(dropped)} of {count:.1f} drawn |",
        f"| 4. Letter pressed to the next frame drawn, without results (ms) | {bench.spread(result['answers'])} |",
        f"| 4. Letter pressed to the first frame with results (ms) | {bench.spread(result['searches'])} |",
        f"| Letters that did not work | {result['failed']} |",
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
