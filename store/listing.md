# KDE Store page

What to fill in at <https://store.kde.org> (Add Product). The file comes from `store/build.sh`.

| Field | Value |
| --- | --- |
| Category | **KWin Effects** under Plasma 6. In the Plasma 5 one it does not show up in System Settings |
| Name | KDE Overview+ |
| Version | The one in the name of the file |
| License | GPLv2 or later |
| Source / homepage | https://github.com/kuuniki/KDE-Overview-Plus |
| Tags | overview, gnome, launcher, search, dock |
| Pictures, in this order | 1-windows.png, 2-search.png, 3-apps.png, 4-settings.png |

## Description

GNOME's Overview, on your KDE desktop. Press the Meta (Windows) key to see all your windows, find anything and open any app.

- See all your windows side by side, and drag them to another workspace or monitor.
- Just start typing to find apps, open windows, settings and files. It also does sums and converts units.
- Your favourite apps are in a dock at the bottom. Press Meta twice to see all apps.
- Works with several monitors.

HOW TO START
1. System Settings > Desktop Effects > Get New, and install KDE Overview+.
2. Tick KDE Overview+ in the list and click Apply. It can take half a minute to load the first time.
3. Press Meta.

GOOD TO KNOW
- Needs KDE Plasma 6 on Wayland.
- While it is on, Meta opens the Overview instead of the application menu. Turn it off and the menu has Meta again. If you uninstall it without turning it off first, that happens when you log out.
- The top left corner still opens KDE's own overview. To use it for this one, turn KDE's off in Screen Edges and tick the corner in the settings of KDE Overview+.
- Updates start the next time you log in.
- It keeps itself ready in memory to open fast, about 270 MB when last measured.
- Not included: touchpad swipes, app folders and rearranging the apps.
- Already installed it from GitHub? Then you do not need this one. Use one or the other.

Help and source code: https://github.com/kuuniki/KDE-Overview-Plus

## A new version

1. Raise `Version` in `package/metadata.json` and run `store/build.sh`.
2. On the product's page, add the new file, set the same version and remove the old file.
