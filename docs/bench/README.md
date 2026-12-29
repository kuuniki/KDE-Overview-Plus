# Measurements

These numbers are from an earlier version (1.1.0, December 2026), on a computer **without a graphics card**. Since then the
Overview opens differently on computers with one. New measurements will follow.

Both ran on the same computer, at 2560x1440 with 10 windows open. Medians of 30 runs:

| | KDE Overview | GNOME Shell 51.2 |
| --- | ---: | ---: |
| Meta to the first picture | **59 ms** | 67 ms |
| Meta to the last frame | **59 ms** | 89 ms |
| Letter to results | **34 ms** | 196 ms |
| Memory added to KWin | 249 MB | |

- **First picture:** the whole Overview in both. Without a graphics card, KDE Overview shows a picture it saved when a
  window last moved, with every window that has changed since then drawn live on top. GNOME draws all windows live.
- **Last frame:** KDE Overview is finished with its first frame. A quarter of a second later it draws again behind the
  picture to get ready for the pointer and the keyboard, which changes nothing you can see.
- **Results:** GNOME waits 150 ms after a letter before it searches, and shows "Searching…" meanwhile.
- **Where GNOME is ahead:** it draws a single frame faster (20 ms against 54 ms, but it needs two or three), and a typed
  letter itself appears after 29 ms instead of 34 ms, though without results.
- GNOME turns its animations off when there is no graphics card.

All numbers: [KDE Overview](kde.md), [GNOME Shell](gnome.md). The tests are in [tests/bench](../../tests/bench).
