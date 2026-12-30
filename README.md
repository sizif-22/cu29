# cu29

**A copper desktop for [niri](https://github.com/niri-wm/niri) and [Quickshell](https://quickshell.org).**

Cu is copper, and 29 is its number. Burnt orange and warm cream on near-black, with a little ice blue, glass panels, and an astronaut.

<!-- Screenshots: put them in docs/screenshots, then remove these comment marks.
![The desktop](docs/screenshots/desktop.png)

| All apps | Clock panel |
|---|---|
| ![All apps](docs/screenshots/apps.png) | ![Clock panel](docs/screenshots/clock-panel.png) |

| Player | Lock screen |
|---|---|
| ![Player](docs/screenshots/player.png) | ![Lock screen](docs/screenshots/lock.png) |
-->
*Screenshots will come here.*

## What it does

- **Bar:** your tabs (named workspaces), the time, Wi-Fi, sound, battery and a menu. It hides behind a maximized window.
- **Dock:** pin, drag and sort apps. A click opens, shows or minimizes. The right-click menu has recent folders and files.
- **Panels:** clock (weather, calendar, meetings, unread Gmail), Wi-Fi, sound per app, Bluetooth, brightness, power, screens, calculator, emoji (English and Arabic).
- **Island:** notifications, volume, brightness and the charger grow out of the bar.
- **Player:** cover, seek bar, and next and previous for whatever plays.
- **Setups:** one name opens a whole way of working: links, a project, a meeting, a terminal command, each in its tab.
- **Lock screen,** with swaylock behind it if it ever fails.
- **Copper everywhere:** GTK 3 and 4, foot, fuzzel, folder icons, four cursors, five wallpapers, and themes for RSCode and RustyFiles.
- **Extras, off until you want them:** prayer times, Slack status, microphone and speaker filters, a zsh prompt, dragging past the touchpad's edge, and a Zen add-on for Anghami.
- **Changes to niri itself,** in one patch you build once: windows shrink into the dock and grow back, apps are lifted and carried to another tab or screen, and you drag them by the title bar, also onto a tab's name in the bar.

## What it needs

Made and used on **Fedora 45** with **niri 26.04** and **Quickshell 0.2.1**. Other systems may work, but nobody has tried them.

```bash
sudo dnf install niri quickshell foot fuzzel swayidle swaylock playerctl brightnessctl pulseaudio-utils wireplumber NetworkManager-tui lxqt-policykit libsecret ibm-plex-sans-fonts jetbrains-mono-fonts python3-cairo python3-pillow
```

- The clock panel's calendar and mail use GNOME's Online Accounts (`gnome-control-center`, `evolution-data-server`).
- Browser spaces in Setups, and floating popups, are for [Zen](https://zen-browser.app) from Flathub.

## Install

See first what would happen. This changes nothing:

```bash
./install.py --dry-run
```

Then:

```bash
./install.py
```

Log out, and choose niri on the login screen. No password is needed, and nothing outside your home folder changes.

| Add | For |
|---|---|
| `--prayers` | prayer times in the clock panel, and a reminder beside the bar |
| `--city NAME` | another city than your time zone's |
| `--slack` | active or away from Slack's menu in the dock ([how](menu/README.md)) |
| `--sound` | "Clear microphone" and "Fuller speakers" in the sound panel. Tuned by ear on one laptop: yours may want other numbers |
| `--zsh` | the terminal's prompt, as `~/.zshrc`. Your own additions go in `~/.zshrc.local`. foot starts zsh, so install it or change `shell` in `foot.ini` |
| `--touchpad` | a drag goes on when the finger reaches the edge |
| `--warm` | everyday apps load into memory after login, for a slow disk |

**Your own changes:** `~/.config/niri/config.kdl` (keyboard layout, keys), `~/.config/foot`, and `~/.config/cu29/settings.json`. Run `install.py` again to update: files you changed in `~/.config` are left alone, the program itself in `~/.local/share/cu29` is replaced (also a wallpaper you put there).

**City,** for the weather and prayers: `"city": "Lisbon"` in `settings.json`, or `./install.py --city Lisbon`. Empty: the city of your time zone.

**A laptop's special keys** (screens, airplane mode, all tabs, star): an example is in `~/.config/niri/laptop-keys.kdl`. It is off until you take the `//` away before its `include` in `config.kdl`.

**Account label in the prompt,** such as `● work`: off until you name your accounts, see [zsh](zsh/README.md).

**The changes to niri** (minimizing, carrying, dragging by the title bar) need a niri you build yourself, in a container: see [niri/patch](niri/patch/README.md). Without it the keys still move apps, but nothing is carried, and minimized windows wait on a tab of their own.

## Undo

```bash
./install.py --undo
```

This puts back every file, link and look setting that was there before. Settings you changed since go to `~/.local/state/cu29/kept-…`. Small leftovers stay in `~/.cache/cu29` and Quickshell's own state folder.

If the desktop does not start: Ctrl + Alt + F3, log in, run the same command.

## Shortcuts

| Keys | |
|---|---|
| Super + Space, Super + A | all apps, and search |
| Super + Enter | terminal |
| Super + E | files |
| Super + 1, 2, 3 | go to a tab. With Shift: take the app along |
| Super + arrows | move between windows and tabs |
| Super + Ctrl + arrows | move the app, also to another tab or screen |
| Super + Shift + arrows | change the order of windows |
| Super + R | next width |
| Super + M, F, H, V, Q | maximize, full screen, minimize, float, close |
| Super + O, Super + Tab | see all tabs |
| Super + S, Super + Insert | setups, the default setup |
| Super + U, Super + I | menu: Bluetooth, brightness, power |
| Super + P | screens |
| Super + C | calculator |
| Super + . | emoji |
| Super + N | Wi-Fi in the terminal |
| Super + L | lock |
| Print, Alt + Print, Super + Shift + S | screenshot: screen, window, part |
| Super + Shift + B | restart the bar |
| Super + Shift + E | log out |
| Super + / | show all keys |

## What goes over the internet

- **Weather:** your city's rough position goes to open-meteo.com. A city you name yourself is looked up there once.
- **Prayer times,** only when on: the same position goes to aladhan.com.
- **Gmail,** only with a Google account in Online Accounts: read-only, straight from Google.
- **Slack,** only when on and connected: straight to Slack, with a key kept in your keyring.

Nothing else is sent by cu29.

## Credits

- [niri](https://github.com/niri-wm/niri), [Quickshell](https://quickshell.org), and PipeWire's filters do the hard work.
- Weather: [Open-Meteo](https://open-meteo.com) (CC BY 4.0). Prayer times: [Al Adhan](https://aladhan.com).
- Emoji names: Unicode CLDR and [Emojibase](https://emojibase.dev), through GTK.
- The RSCode theme is a recoloring of RSCode's Liquid Glass theme.
- Fonts, not included: IBM Plex Sans and JetBrains Mono.
- The wallpapers, sounds, cursors and folder icons are made by the scripts in `art/`, `cursors/` and `icons/`.

## Licence

GPL-3.0-or-later, see [LICENSE](LICENSE). Some parts come from others: [THIRD-PARTY.md](THIRD-PARTY.md).
