<div align="center">

<img src="docs/icon.svg" width="96" alt="">

# KDE Overview

**GNOME's Overview for KDE Plasma 6.**<br>
Press Meta to see your windows, workspaces, apps and search on one screen.

[Install](#install) · [Shortcuts](#shortcuts) · [Settings](#settings) · [Speed](#speed) · [Help](#help)

<img src="docs/demo.webp" alt="Meta opens the Overview with all windows. Typing finds apps, windows and settings. Meta twice shows all apps.">

</div>

## What you get

- **Every window at a glance**, laid out the way GNOME does it. Drag one to another workspace or screen.
- **Search that starts as you type:** apps, open windows, settings, files, sums and units.
- **A dock** that starts with the apps pinned to your taskbar.
- **Workspaces that grow with you.** There is always an empty one at the end, if you want that.
- **Nothing to compile or look after.** It updates itself, and steps aside if a KDE update ever breaks it.

| All apps | Search |
| :---: | :---: |
| <img src="docs/apps.png" alt="Workspaces on top, all apps below"> | <img src="docs/search.png" alt="Apps, windows, settings and places that match the letter p"> |

## Install

You need Plasma 6 on Wayland and `git`. Paste this into a terminal in KDE. It does not need your password.

```sh
rm -rf ~/.local/share/kde-overview; git clone https://github.com/kuuniki/KDE-Overview ~/.local/share/kde-overview && ~/.local/share/kde-overview/kde-overview install
```

Then press **Meta**.

Everything else is in the app menu: click **KDE Overview** for its settings, or right-click it to update it, turn it off or
uninstall it. To repair an install, run the same line again. Your settings stay.

## Shortcuts

| Press | To |
| --- | --- |
| <kbd>Meta</kbd>, or the top left corner | Open or close |
| <kbd>Meta</kbd> twice, or <kbd>Meta</kbd> + <kbd>A</kbd> | Show all apps |
| Any letter | Search |
| Arrows, <kbd>Tab</kbd>, <kbd>Enter</kbd> | Pick a window, app or result |
| Scroll, <kbd>Page Up</kbd>, <kbd>Page Down</kbd> | Change workspace or page |

| With the mouse | To |
| --- | --- |
| Drag a window | Move it to another workspace or screen |
| Drag an app onto the dock | Pin it. Drop it on *Show Apps* to unpin it |
| Middle-click or <kbd>Ctrl</kbd> + click an app | Open a new window |
| Right-click an app | See its windows, open a new one, pin or close it |

Search also does sums, converts units (`50km`), and can lock, restart or shut down the computer.

## Settings

| | You can change |
| --- | --- |
| **Opening** | Length of the animation, the top left corner, showing everything the moment Meta is released |
| **Workspaces** | Always keeping an empty one at the end |
| **Dock** | Icon size, open apps that are not pinned, dots under open apps |
| **Search** | Kinds of results, where group names go, remembering answers until logout |

## Speed

| | KDE Overview | GNOME Shell 51.2 |
| --- | ---: | ---: |
| Meta to the first picture | **59 ms** | 67 ms |
| Meta to the last frame | **59 ms** | 89 ms |
| Letter to results | **34 ms** | 196 ms |

Both ran on the same computer without a graphics card, at 2560x1440 with 10 windows open. These are medians of 30 runs.
GNOME turns its animations off on such a computer. There are no numbers for a real graphics card yet.

KWin uses about 250 MB more memory with the Overview.

<details>
<summary><b>What exactly was compared</b></summary>
<br>

- **First picture:** the whole Overview in both. KDE Overview shows a picture it saved when a window last moved, with
  every window that has changed since then drawn live on top. GNOME draws all windows live.
- **Last frame:** KDE Overview is finished with its first frame. A quarter of a second later it draws again behind the
  picture to get ready for the pointer and the keyboard, which changes nothing you can see.
- **Results:** GNOME waits 150 ms after a letter before it searches, and shows "Searching…" meanwhile.
- **Where GNOME is ahead:** it draws a single frame faster (20 ms against 54 ms, but it needs two or three), and a typed
  letter itself appears after 29 ms instead of 34 ms, though without results.
- **With a graphics card** KDE Overview opens differently: with live windows and an animation of 150 ms, which can be
  changed or turned off.

The full tables are in [docs/bench](docs/bench).

</details>

## Updates

It looks for updates every day, a few minutes after login, and when KDE is updated.

- **Tested first.** Each new version is opened in a hidden test copy of your KDE. If that fails, you keep the one you have.
- **Out of your way.** If a KDE update breaks the Overview, Meta opens the KDE menu again until a fix is out.
- **No interruptions.** New versions start by themselves while the Overview is closed, without logging out.

Updates come straight from the main branch of this repository, so installing it means trusting whoever can change it.

## Privacy

What you type is searched on your computer and not saved. The Overview itself sends nothing anywhere. KDE's own search
plugins may go online, for example to fetch exchange rates.

## Help

| Problem | Try |
| --- | --- |
| Meta does nothing or opens the KDE menu | Right-click **KDE Overview** in the app menu and choose *Turn on or off*, twice |
| You unticked it in System Settings and Meta is dead | *Update now* in the same menu gives Meta back to KDE |
| You want to know if it works with your KDE | Run `~/.local/share/kde-overview/kde-overview check` |

Missing compared with GNOME: touchpad swipes, app folders, and rearranging the app grid.

<details>
<summary><b>Uninstall</b></summary>
<br>

Right-click **KDE Overview** in the app menu and choose *Uninstall*, or run:

```sh
~/.local/share/kde-overview/kde-overview uninstall
```

This gives your shortcuts back. The download folder `~/.local/share/kde-overview` and your settings in
`~/.config/kde-overviewrc` stay until you delete them.

</details>

## Develop

It is written in QML and JavaScript, and nothing has to be built. [How it works](docs/how-it-works.md) explains the design
and lists the tests.

Licensed under [GPL-2.0-or-later](LICENSE). The window layout is ported from GNOME Shell.
