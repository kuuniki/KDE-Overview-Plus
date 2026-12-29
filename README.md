# KDE Overview

GNOME's Overview for KDE Plasma 6 on Wayland. Press Meta to see your windows, workspaces, dock and search.
Layout, sizes and colours are measured from GNOME Shell 51.

![Open windows on a workspace, with the search field above and the dock below](docs/windows.png)

| Apps | Search |
| --- | --- |
| ![The app grid](docs/apps.png) | ![Search results in groups](docs/search.png) |

## Install

In a terminal inside KDE. It needs `git` and Plasma 6 on Wayland, and no root password.

```
rm -rf ~/.local/share/kde-overview; git clone https://github.com/kuuniki/KDE-Overview ~/.local/share/kde-overview && ~/.local/share/kde-overview/kde-overview install
```

Then press Meta. The dock starts with the apps pinned to your taskbar. The same line repairs or replaces an older
install and keeps your settings.

Everything else is in the app menu under **KDE Overview**. Click it for the settings. Right-click it for *Update now*,
*Turn on or off* and *Uninstall*.

## Use

| Do this | To |
| --- | --- |
| Meta, or the top left corner | Open or close |
| Meta twice, or Meta+A | Show all apps |
| Type | Search |
| Arrows, Tab, Enter | Pick a window, app or result |
| Scroll, or Page Up and Page Down | Change workspace or page |
| Drag a window | Move it to another workspace or screen |
| Drag an app onto the dock | Pin it. Drop it on *Show Apps* to unpin it |
| Middle-click or Ctrl+click an app | Open a new window |
| Right-click an app | Windows, new window, pin, close |

Search finds apps, open windows, system settings, files and places, does sums, converts units (`50km`), and can lock,
restart or shut down the computer.

## Settings

- **Opening:** length of the animation, the top left corner, showing everything the moment Meta is released
- **Workspaces:** always keep an empty one at the end
- **Dock:** icon size, open apps that are not pinned, dots under open apps
- **Search:** which kinds of results to show, group names beside or above their results, remembering answers until logout

## Updates

It updates itself: every day, a few minutes after login, and when KDE is updated.

- Each new version is first opened in a hidden test copy of your KDE. If that fails, you keep the version you have.
- If a KDE update breaks the Overview, it pauses and gives Meta back to the KDE menu. It returns by itself once a fix is out.
- New versions start the next time you log in.
- You get a notification if nothing could be downloaded for two weeks.

Updates come straight from the main branch of this repository, so installing it means trusting whoever can change it.

## Privacy

What you type is searched on your computer and not saved. The Overview sends nothing anywhere. KDE's own search
plugins may go online, for example to fetch exchange rates.

## Uninstall

Right-click **KDE Overview** in the app menu and choose *Uninstall*, or run:

```
~/.local/share/kde-overview/kde-overview uninstall
```

This gives your shortcuts back. The download folder `~/.local/share/kde-overview` and your settings in
`~/.config/kde-overviewrc` stay until you delete them.

## If something is wrong

| Problem | Try |
| --- | --- |
| Meta does nothing or opens the KDE menu | *Turn on or off* in the right-click menu, twice |
| You unticked it in System Settings and Meta is dead | *Update now* gives Meta back to KDE |
| You want to know if it works with your KDE | `~/.local/share/kde-overview/kde-overview check` |

## Speed

Measured without a graphics card, on 4 processor threads, at 2560x1440 with 10 windows open. Median of 30 runs, both on the
same machine:

| | KDE Overview | GNOME Shell 51.2, no animations |
| --- | --- | --- |
| Meta to the first picture | **59 ms** | 67 ms |
| Meta to the last frame drawn | **59 ms** | 89 ms |
| Letter pressed to results | **34 ms** | 196 ms |

- **First picture:** the whole Overview in both. KDE Overview shows a picture it saved when a window last moved, with
  every window that has changed since then drawn live on top. GNOME draws all windows live.
- **Last frame:** KDE Overview is finished with its first frame. A quarter of a second later it draws again behind the
  picture to get ready for the pointer and the keyboard, which changes nothing you can see.
- **Results:** GNOME waits 150 ms after a letter before it searches, and shows "Searching…" meanwhile.

GNOME is ahead in two things: it draws a single frame faster (20 ms against 54 ms, but it needs two or three), and a typed
letter itself appears after 29 ms instead of 34 ms, though without results.

GNOME turns its animations off when there is no graphics card. There are no numbers for a real graphics card yet. With one,
KDE Overview opens differently: the saved picture goes first, in a window of its own.

The price is memory: KWin uses about 250 MB more.
The full tables are in [docs/bench](docs/bench).

## Missing compared with GNOME

Touchpad swipes, app folders, and rearranging the app grid.

## Develop

[How it works](docs/how-it-works.md) explains the design and lists the tests.

Licensed under GPL-2.0-or-later. The window layout is ported from GNOME Shell.
