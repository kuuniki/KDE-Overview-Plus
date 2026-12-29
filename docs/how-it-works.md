# How it works

The Overview is a KWin effect written in QML and JavaScript. No part of it is compiled, so nothing has to be rebuilt
when KDE is updated. The C files in `tests/` are only used for testing and are not installed.

## Opening

1. Everything is built once, when KWin starts, and kept in memory (`main.qml`).
2. `Instant.qml` keeps a finished picture of each screen's Overview in a window far outside the screens. It is made
   again, out of sight, after windows or workspaces have changed. If a window only draws something new, at most every
   30 seconds.
3. When Meta is released, that window is moved onto the screen. This needs no drawing, so it is there with the next frame.
   Without a graphics card this step is left out, because KWin would need almost as long for it as for the next one.
4. The real Overview opens with nothing but the same picture (`cover` in `ScreenView.qml`). If a window has drawn
   something new since the picture was made, that window is shown live on top of it.
5. Everything else joins after a quarter of a second, or with the first key, click or pointer movement. All windows are
   live when the pointer moves over them or a key selects one.

While there is no picture, right after a window has moved for example, only the dock and the search field go first.

KWin runs one full-screen effect at a time and says nothing when it refuses to start another. So `main.qml`, `appear()`,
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
4. installs the new version only if that worked.

A version that stops or hangs KWin counts as broken. If KWin does not start without a screen even without the Overview,
nothing can be tested, and the new version is installed.

The download is not signed: whoever can push to the main branch can change what runs on the computers that use it.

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
