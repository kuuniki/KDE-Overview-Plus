# What was tried

Notes from building the Overview: what made it fast, what did not, and traps to avoid. They are from versions before
1.2, all measured in December 2026 without a graphics card (Mesa llvmpipe, 4 threads, 2560x1440, 10 windows, KWin 6.8.4).
Test runs differ by 10 to 40 ms, so compare numbers within a section only. The current numbers are in [bench](bench/README.md),
the current design in [how it works](how-it-works.md).

## Why nothing is compiled

A version with a small compiled KWin effect was built and measured against the QML-only one:

| | First version | QML only | Compiled | GNOME, no animations |
| --- | ---: | ---: | ---: | ---: |
| Meta to first frame on screen | 176 ms | 41 ms | 15 ms | not reported |
| Meta to settled | 448 ms | 558 ms | 15 ms | 83 ms |
| First letter to complete results | 328 ms | 82 ms | 47 ms | 195 ms |
| Memory added | 94 MB | 262 MB | 127 MB | |

The QML-only version became much faster after this. Compiled code has to be built again after every KDE update and can
crash KWin, so it was dropped. Rust would gain little either: most of the wait is KWin drawing and KDE's search running, and
both are compiled already.

How the compiled version got there, in case it is ever wanted again:

- It drew the first frame while Meta was still held and showed it on release: 140 to 22 ms.
- It copied the finished picture to the screen instead of drawing it as a textured surface: 22 to 13 ms.
- It gave free memory back after drawing (`malloc_trim`): 143 to 127 MB.
- Repainting one pixel per frame while Meta was held, to keep the screen's clock running, made it slower (22 to 29 ms).
- Presenting without waiting for the screen's refresh only looks faster on a virtual screen, and tears on a real one.

## Opening

- Keeping all views in memory instead of building them on every opening took the first opening after login from 684 to 148 ms.
- Rounded corners and shadow as eight small pictures over the wallpaper, instead of a shader over all of it: one frame of
  the animation went from 45 to 75 ms down to 30 to 45 ms.
- Moving a window that waits outside the screens needs no drawing. That is why a finished picture can be there with the
  next frame.
- A `Window` written directly inside an `Item` that is in no window is never shown. Make it with an `Instantiator`.
- A QML `Timer` costs a frame: when one runs out, the whole view is drawn once more.
- A hidden helper window counts as a window change, so it can make the kept picture redraw forever.
- Meta reacts on release, as in GNOME. Reacting on the press would break Meta+E and every other shortcut.

## Searching

- KDE's search answers when its slowest part does. From the second letter on that is the software centre (`krunner_appstream`, about
  200 ms). Asking each part on its own took further letters from about 235 to about 40 ms.
- `singleRunner` with an id that is not installed asks every part. So check `singleRunnerMetaData.pluginId` first, and only
  count rows whose `matchId` begins with that id.
- `Milou.ResultsModel` ends its session when the text becomes empty. A zero-width space matches nothing and keeps it
  prepared: the first answer came after 12 instead of 22 ms.
- Any fade or highlight animation while searching costs a full frame per step.
- Icons were a large part of the first search after login. On an imitated hard disk, loading them and asking for every
  letter beforehand took that search from 329 to 50 ms.
- Results in two steps (apps first, the rest after) were dropped: apps at 40 ms, everything only at 80 ms.
- No gain: making the windows behind the Overview invisible, cards without rounded corners, small copies of each kind of
  item under the dock.

## Open questions

- An almost empty search page still takes about 25 ms per frame, because KWin draws the desktop below it each time. No way
  to prevent that from QML was found.
- About 4 frames a second were drawn while the Overview was open and nothing moved. The cause was not found.
- On an imitated hard disk, KWin stood still once for 0.15 to 0.5 seconds, about 3 seconds after login.
- Not tried: a kept picture of the workspace area only, which would save memory.

## Traps when measuring

- An empty driver cache (`mesa_shader_cache`) makes the first search 50 to 100 ms slower. A real computer keeps that cache
  between logins.
- The test keyboard makes KWin draw a frame when it connects and disconnects. Keep it connected for 700 ms after a key.
- KWin needs about 2 seconds to exit. Starting the next one sooner fails with "Aborted" or "no wayland display".
- Screenshots can show states that were never on screen. KWin's frame log is the reliable source.
- GNOME switches its animations off without a graphics card, and reports a frame when it is drawn, not when it is shown.
- Run versions by turns, at least three times each, before calling something a gain.
