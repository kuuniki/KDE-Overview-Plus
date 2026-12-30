<div align="center">

<img src="docs/icon.svg" width="96" alt="">

# KDE Overview+

**GNOME's Overview, on your KDE desktop.**

Press the Meta (Windows) key to see all your windows, find anything and open any app.

[Install](#install) · [How to use it](#how-to-use-it) · [Make it yours](#make-it-yours) · [Questions](#questions) · [Problems](#something-is-wrong)

<img src="docs/demo.webp" alt="The desktop, then all open windows side by side, then search results, then all apps">

</div>

## What it does

**See all your windows.** They glide into place side by side, so you can click the one you want. Drag a window to move it to
another workspace or monitor.

**Find anything.** Just start typing. It finds apps, open windows, settings and files. It also does sums and converts units.

<p><img src="docs/search.png" width="600" alt="Search results: apps on top, then windows, settings and places"></p>

**Open any app.** Your favourites are in the dock at the bottom. Press Meta twice to see all the others.

<p><img src="docs/apps.png" width="600" alt="All apps in a grid, with your workspaces above them"></p>

## Install

You need KDE Plasma 6 on Wayland, which is what most KDE systems use today, and `git`.

1. Open a terminal and paste this line. It does not ask for your password.

   ```sh
   rm -rf ~/.local/share/kde-overview; git clone https://github.com/kuuniki/KDE-Overview-Plus ~/.local/share/kde-overview && ~/.local/share/kde-overview/kde-overview install
   ```

2. Press **Meta**.

That is all. It keeps itself up to date from then on.

## How to use it

| To do this | Do that |
| --- | --- |
| Open or close it | <kbd>Meta</kbd>, or push the pointer into the top left corner |
| See all apps | <kbd>Meta</kbd> twice |
| Search | Start typing |
| Pick something | Click it, or use the arrow keys and <kbd>Enter</kbd> |
| Switch workspace | Scroll |
| Move a window | Drag it to another workspace or monitor |
| Add an app to the dock | Drag it there. To remove it, drop it on *Show Apps* |
| Open a second window of an app | Middle-click it |

There are a few more: [all shortcuts](docs/shortcuts.md).

## Make it yours

Open the app menu and click **KDE Overview+**. The settings are in four tabs:

- **Opening:** how fast it opens, or no animation at all. Whether the top left corner opens it, and on which monitor search
  and the dock appear.
- **Dock:** size and spacing of the icons, a see-through background, and hiding it until you need it.
- **Search:** what it looks for, and how the results are laid out.
- **Updates:** update right now instead of waiting for the daily check.

<p><img src="docs/settings.png" width="598" alt="The settings window, showing the options for the dock"></p>

To turn the Overview off for a while or uninstall it, right-click **KDE Overview+** in the app menu.

## Questions

**Does it work with several monitors?**<br>
Yes. Your windows show on every monitor. Search and the dock follow your mouse from one to the other.

**What happens to my KDE panels?**<br>
They hide while the Overview is open and are back when you close it. A panel at the top of the screen stays.

**Will a KDE update break it?**<br>
If one does, the Overview steps aside and Meta opens the normal KDE menu, until a fix arrives. New versions are tried in a
hidden test on your computer first, and start without logging out.

**Is it private?**<br>
Yes. What you type is searched on your computer and never saved. Only KDE's own search tools may go online, for example to
look up exchange rates.

**Is it fast?**<br>
It was built to be. It has been used on a PC with an NVIDIA card and monitors running at 360 and 170 Hz. The price is memory:
about 270 MB when it was last measured. [Measurements](docs/bench)

**Who controls the updates?**<br>
They come straight from this repository, so installing it means trusting its owner.

**What is missing compared with GNOME?**<br>
Touchpad swipes, app folders, and rearranging the apps.

## Something is wrong

| Problem | Try this |
| --- | --- |
| Meta does nothing, or opens the KDE menu | Right-click **KDE Overview+** in the app menu and choose *Turn on or off*, twice |
| Meta is dead after you turned the Overview off in System Settings | Choose *Update now* in the same menu |
| A terminal says you are in a container | Paste the line in a terminal outside it. Inside a distrobox it usually goes there by itself |
| Something else | Paste the install line again. It repairs everything and keeps your settings |

## Uninstall

Right-click **KDE Overview+** in the app menu and choose *Uninstall*. Meta opens the KDE menu again.

Your settings stay in case you come back. To remove them too, delete `~/.config/kde-overviewrc` and the folder
`~/.local/share/kde-overview`.

---

Curious how it is made? Read [how it works](docs/how-it-works.md).
Licensed under [GPL-2.0-or-later](LICENSE). The window layout is ported from GNOME Shell.
