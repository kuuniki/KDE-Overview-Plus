# How it works

The Overview is a KWin effect written in QML and JavaScript. No part of it is compiled, so nothing has to be rebuilt
when KDE is updated. The C files in `tests/` are only used for testing and are not installed.

## Opening

Everything is built once, when KWin starts, and kept in memory (`Overview.qml`). Icons are drawn once and kept as finished
pictures (`Icons.qml`), because KDE's icon item would read all of them again on every opening.

With a graphics card:

1. When Meta is released, the Overview opens with live windows, its dock and its search field. KDE's own panels are gone
   from the first frame, except one at the top, and are back with the first frame of closing.
2. The animation starts when every screen has drawn its first frame, and takes a step with every frame of the monitor.

Without a graphics card an animation would only have a few steps. There it opens in one step instead:

1. `Instant.qml` keeps a finished picture of each screen's Overview. It is made again, out of sight, after windows or
   workspaces have changed. If a window only draws something new, at most every 30 seconds.
2. The Overview opens with nothing but that picture (`cover` in `ScreenView.qml`). If a window has drawn something new
   since the picture was made, that window is shown live on top of it.
3. Everything else joins after a quarter of a second, or with the first key, click or pointer movement.

While there is no picture, right after a window has moved for example, the dock and the search field go first. They wait
in small windows far outside the screens (`Instant.qml`), so showing them needs no drawing.

KWin runs one full-screen effect at a time and says nothing when it refuses to start another. So `Overview.qml`, `appear()`,
checks that the Overview really started, puts the picture away if not, and tries again for half a second.

## Searching

- Apps are searched by the Overview itself (`Apps.qml`). Everything else comes from KDE's own search (`Runner.qml`).
- KDE's search answers when its slowest part is done, which can take 200 ms. So each part is asked on its own, and only
  the quick ones are waited for. File contents and "everything else" are added when they arrive.
- A typed letter is held back for up to 25 ms, so that it appears together with its results (`SearchEntry.qml`).
- After login, `Warm.qml` asks for each letter once and loads the icons, so the first search does not wait for the disk.
- Results can only be opened once KDE's search has confirmed them for exactly the text in the field.

Asking each part on its own has a price: KDE's search loads all its plugins for each of them, about 240 mostly idle
threads in KWin. The plugins offer no way around that from QML.

## Privacy

- Answers are kept in memory until logout and are never written to disk, and neither is what was typed.
- The Overview itself sends nothing over the network. KDE's own search plugins may: the unit converter downloads exchange
  rates, for example. Plugins that are switched off in System Settings are not used by "everything else".
- On the lock screen KWin shows neither the Overview nor its pictures.

## Updating

`kde-overview update` runs from a systemd user timer and after KWin was replaced. It

1. downloads the newest version with `git pull --ff-only`, without ever asking for a password,
2. compares a fingerprint of the Overview, KWin and the libraries KWin uses with the last one that was tested,
3. if it changed, opens the Overview in a KWin without a screen, with settings of its own,
4. installs the new version only if that worked, and loads it into the running KWin once the Overview is closed. If it
   does not load there, the version before comes back.

KWin keeps every QML file it has read until logout. So each version is installed in a folder with a name of its own, and
`main.qml` is only a small, unchanging file that finds this folder in `config/main.xml`. If KWin itself was updated since
login, the new version waits for the next login.

A version that stops or hangs KWin counts as broken. If KWin does not start without a screen even without the Overview,
nothing can be tested, and the new version is installed.

The download is not signed: whoever can push to the main branch can change what runs on the computers that use it.

## The KDE Store version

The KDE Store installs only the effect, without the `kde-overview` script, its updater and its app menu entry.
`store/build.sh` makes the file for it. There, `Keys.qml` takes Meta from the application menu while the Overview is
loaded and gives it back when it is unloaded, also at logout. What to fill in on the Store's page is in
[store/listing.md](../store/listing.md).

## Tests

| Command | Tests |
| --- | --- |
| `./kde-overview check` | Opens and closes the Overview in the installed KWin, without a screen |
| `node tests/layout.test.js` | The window layout against GNOME's numbers |
| `tests/update.test.sh` | Installing, updating, broken updates and uninstalling |
| `tests/bench/bench.py .` | Speed of this version. Add git versions or folders to compare them |
| `tests/bench/gnome.py` | Speed of GNOME Shell on the same computer |
| `tests/bench/search.py`, `tests/bench/letters.py` | Search, letter by letter |

They run in sessions of their own and do not touch the desktop you are using.

What was tried on the way, and what did not help, is in the [pre-release log](pre-release-log.md).
