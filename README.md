<p align="center">
  <img src="docs/banner.svg" width="100%" alt="cu29: an astronaut holding a stream of copper light, beside the name in dots">
</p>

<p align="center">
  <b>Cu is copper, and 29 is its number.</b><br>
  Burnt orange and warm cream on near-black, a little ice blue, glass that lets the light through, and an astronaut.
</p>

<p align="center">
  <a href="#-a-look-around">Look around</a> &nbsp;•&nbsp;
  <a href="#-install">Install</a> &nbsp;•&nbsp;
  <a href="#-shortcuts">Shortcuts</a> &nbsp;•&nbsp;
  <a href="#-make-it-yours">Make it yours</a> &nbsp;•&nbsp;
  <a href="#-undo">Undo</a>
</p>

<p align="center"><a href="docs/tour.mp4"><img src="docs/tour.webp" width="100%" alt="A short tour: the clock panel with prayer times, a prayer reminder, app search, two windows side by side, an app carried to another tab, one minimized into the dock and back, a message"></a></p>
<p align="center"><sub>Click for the sharper video.</sub></p>

## ◉ A look around

<p align="center"><img src="docs/screenshots/windows.webp" width="100%" alt="Two terminals side by side, their glass showing the light behind them"></p>

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/clock.webp" alt="The clock panel with prayer times, and a countdown to the next prayer beside the bar"><br><b>Clock.</b> Weather, prayer times, calendar, today's meetings with a Join button, and unread mail.</td>
    <td width="50%"><img src="docs/screenshots/apps.webp" alt="All apps"><br><b>All apps.</b> Type to search. The icons are drawn for cu29, or you keep your apps' own.</td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/player.webp" alt="The player"><br><b>Player.</b> Whatever plays, with its cover. Hover a button to see which song it goes to, or click the cover to go to where it plays.</td>
    <td><img src="docs/screenshots/menu.webp" alt="The menu"><br><b>Menu.</b> Wi-Fi, Bluetooth, screens, sound, brightness and power.</td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/setups.webp" alt="Setups"><br><b>Setups.</b> One name opens a whole way of working: links, a project, a meeting, each in its tab.</td>
    <td><img src="docs/screenshots/note.webp" alt="A message in the island"><br><b>Island.</b> Messages, volume and the charger grow out of the bar, then go back in.</td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/rustyfiles.webp" alt="RustyFiles in copper"><br><b>RustyFiles.</b> Copper glass, folders and file icons. Set up for you when you have it, or installed with <code>--rustyfiles</code>.</td>
    <td><img src="docs/screenshots/rscode.webp" alt="RSCode in copper"><br><b>RSCode.</b> The window, the code and the terminal in the same colors. Also set up for you, or installed with <code>--rscode</code>: our build, with a second bar on the right.</td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/files.webp" alt="The file manager with copper folders"><br><b>And the rest.</b> GTK 3 and 4, the terminal, copper folders and four cursors.</td>
    <td><img src="docs/screenshots/lock.webp" alt="The lock screen"><br><b>Lock screen.</b> With swaylock behind it, if it ever fails.</td>
  </tr>
</table>

### Prayer times

<p align="center"><img src="docs/screenshots/prayers.webp" width="70%" alt="A message grows out of the bar: Dhuhr, prayer at 12:45, in 10 minutes"></p>

The day's five prayers and the Hijri date in the clock panel, as in the first picture above. A message comes 10 minutes before each prayer and again at its time, and a countdown stands beside the bar. For any city, and kept for offline use. Turn it on with your city:

```bash
./install.py --prayers --city Cairo
```

<sub>Real screenshots and a real recording of cu29, with a made-up person, songs, mail and meetings.</sub>

**And also:** a dock you pin, drag and sort, with recent files in its right-click menu. Named tabs in the bar. An emoji picker that searches in English and Arabic. A calculator. Zen's or Firefox's popped-out video, which follows you from tab to tab. Five wallpapers.

<details>
<summary><b>Extras, off until you want them</b></summary>
<br>

- **Slack:** active or away, from its menu in the dock.
- **Louder sound:** a switch in the sound panel that lifts quiet calls and videos by itself, without crackling. What is loud already stays as it is.
- **Sound filters:** "Clear microphone" and "Fuller speakers".
- **A zsh prompt** with the state of your git folder, and a label for your accounts if you name them.
- **Touchpad:** a drag goes on when your finger reaches the edge.
- **Zen add-on** that tells the player the next song on Anghami.
- **Changes to niri itself,** in one patch you build once: windows shrink into the dock and grow back, apps are lifted and carried to another tab or screen, and you drag them by the title bar, also onto a tab's name in the bar.

</details>

<p align="center"><img src="docs/line.svg" width="100%" alt=""></p>

## ◉ Install

Made on **Fedora 45** with **niri 26.04** and **Quickshell 0.2.1**. Other systems may work, but nobody has tried them.

**1. Get what it needs**

```bash
sudo dnf install niri quickshell foot fuzzel swayidle swaylock playerctl brightnessctl pulseaudio-utils wireplumber NetworkManager-tui lxqt-policykit libsecret ibm-plex-sans-fonts jetbrains-mono-fonts python3-cairo python3-pillow
```

**2. Get cu29**

```bash
git clone https://github.com/sizif-22/cu29.git && cd cu29
```

**3. See what would happen.** This changes nothing:

```bash
./install.py --dry-run
```

**4. Install**

```bash
./install.py
```

**5.** Log out, and choose niri on the login screen.

It needs no password, and changes nothing outside your home folder. Settings you already have are backed up first.

| Add | For |
|---|---|
| `--city NAME` | another city than your time zone's |
| `--prayers` | prayer times in the clock panel, and a reminder beside the bar |
| `--icons copper` or `--icons color` | your apps' own icons, in copper tones or as they are. Without it you get the icons drawn for cu29 |
| `--slack` | active or away from Slack's menu in the dock ([how](menu/README.md)) |
| `--sound` | the two sound filters, "Clear microphone" and "Fuller speakers". Tuned by ear on one laptop: yours may want other numbers |
| `--zsh` | the prompt, as `~/.zshrc`. foot starts zsh, so install it or change `shell` in `foot.ini` |
| `--touchpad` | a drag goes on when the finger reaches the edge |
| `--rustyfiles` | gets RustyFiles, the file manager, already in copper. 38 MB |
| `--rscode` | gets our RSCode, the code editor: in copper, with [a second bar on the right](apps/rscode/right-bar/README.md). 272 MB, for x86-64 computers |
| `--default-apps` | folders open in RustyFiles, code and text in RSCode |
| `--whatsapp` | WhatsApp (ZapZap): a slim copper bar, and your chats in the dock's menu |
| `--no-apps` | leaves RSCode and RustyFiles as they are |
| `--warm` | everyday apps load into memory after login, for a slow disk |

<details>
<summary><b>For some parts you need more</b></summary>
<br>

- **Calendar and mail** in the clock panel use GNOME's Online Accounts: `gnome-control-center` and `evolution-data-server`.
- **Browser spaces** in Setups, and floating popups, are for [Zen](https://zen-browser.app) from Flathub.
- **The changes to niri** need a niri you build yourself, in a container: see [niri/patch](niri/patch/README.md). Without it the keys still move apps, but nothing is carried, and minimized windows wait on a tab of their own.
- **Louder sound** needs no option, but PipeWire with its `ebur128` filter and WirePlumber 0.5 or newer. Tried with PipeWire 1.6.
- **RSCode's second activity bar**, on the right, is a change to RSCode that you build: [apps/rscode/right-bar](apps/rscode/right-bar/README.md).

</details>

## ◉ Shortcuts

<kbd>Super</kbd> + <kbd>/</kbd> shows them all.

| Go | |
|---|---|
| <kbd>Super</kbd> + <kbd>Space</kbd> | all apps, and search |
| <kbd>Super</kbd> + <kbd>Enter</kbd> | terminal |
| <kbd>Super</kbd> + <kbd>E</kbd> | files |
| <kbd>Super</kbd> + <kbd>1</kbd> <kbd>2</kbd> <kbd>3</kbd> | go to a tab. With <kbd>Shift</kbd>: take the app along |
| <kbd>Super</kbd> + <kbd>O</kbd> or <kbd>Tab</kbd> | see all tabs |

| Windows | |
|---|---|
| <kbd>Super</kbd> + arrows | move between windows and tabs |
| <kbd>Super</kbd> + <kbd>Ctrl</kbd> + arrows | move the app, also to another tab or screen |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + arrows | change the order of windows |
| <kbd>Super</kbd> + <kbd>R</kbd> | next width |
| <kbd>Super</kbd> + <kbd>M</kbd> <kbd>F</kbd> <kbd>H</kbd> <kbd>V</kbd> <kbd>Q</kbd> | maximize, full screen, minimize, float, close |

| Panels | |
|---|---|
| <kbd>Super</kbd> + <kbd>S</kbd> | setups. <kbd>Super</kbd> + <kbd>Insert</kbd> opens the default one |
| <kbd>Super</kbd> + <kbd>U</kbd> | menu |
| <kbd>Super</kbd> + <kbd>P</kbd> | screens |
| <kbd>Super</kbd> + <kbd>C</kbd> | calculator |
| <kbd>Super</kbd> + <kbd>.</kbd> | emoji |
| <kbd>Super</kbd> + <kbd>N</kbd> | Wi-Fi in the terminal |

| System | |
|---|---|
| <kbd>Super</kbd> + <kbd>L</kbd> | lock |
| <kbd>Print</kbd>, <kbd>Alt</kbd> + <kbd>Print</kbd>, <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>S</kbd> | screenshot of the screen, a window, a part |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>B</kbd> | restart the bar |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>E</kbd> | log out |

<p align="center"><img src="docs/line.svg" width="100%" alt=""></p>

## ◉ Make it yours

<p align="center"><img src="docs/palette.svg" width="100%" alt="The colors of cu29: ground, card, bark, copper, warm, cream, ink and ice"></p>

| What | Where |
|---|---|
| Keyboard layout and keys | `~/.config/niri/config.kdl` |
| Your laptop's special keys | an example is in `~/.config/niri/laptop-keys.kdl`. It is off until you take the `//` away before its `include` in `config.kdl` |
| App icons | `"icons"` in `~/.config/cu29/settings.json`. `"cu29"`: drawn for this theme, the default. `"copper"`: your apps' own icons in copper tones. `"color"`: your apps' own, as they are. An app cu29 has no icon for shows its own, in copper. The terminal always has ours |
| City | `"city": "Lisbon"` in the same file. Empty: the city of your time zone |
| Prayer times, Slack | `"prayers"` and `"slack"` in the same file |
| Terminal | `~/.config/foot` |
| Zsh, account label | `~/.zshrc.local`, see [zsh](zsh/README.md) |
| Wallpaper | five palettes, see [art](art/README.md) |
| Cursor | Orbit and three others, see [cursors](cursors/README.md) |

**Update:** run `./install.py` again. Files you changed in `~/.config` are left alone. The program itself in `~/.local/share/cu29` is replaced, also a wallpaper you put there.

## ◉ Undo

```bash
./install.py --undo
```

This puts back every file, link and look setting that was there before. In RSCode, RustyFiles, ZapZap and your default apps it takes back only what cu29 set, so close RustyFiles and WhatsApp first. Settings you changed since go to `~/.local/state/cu29/kept-…`. Small leftovers stay in Quickshell's own state folder.

If the desktop does not start: <kbd>Ctrl</kbd> + <kbd>Alt</kbd> + <kbd>F3</kbd>, log in, run the same command.

## ◉ What goes over the internet

- **Weather:** your city's rough position goes to open-meteo.com. A city you name yourself is looked up there once.
- **Prayer times,** only when on: the same position goes to aladhan.com.
- **Gmail,** only with a Google account in Online Accounts: read-only, straight from Google.
- **Slack,** only when on and connected: straight to Slack, with a key kept in your keyring.
- **RustyFiles and RSCode,** only with `--rustyfiles` or `--rscode`: the installer downloads them from GitHub.

Nothing else is sent by cu29.

## ◉ Credits

- [niri](https://github.com/niri-wm/niri), [Quickshell](https://quickshell.org), and PipeWire's filters do the hard work.
- Weather: [Open-Meteo](https://open-meteo.com) (CC BY 4.0). Prayer times: [Al Adhan](https://aladhan.com).
- Emoji names: Unicode CLDR and [Emojibase](https://emojibase.dev), through GTK.
- The RSCode theme is a recoloring of RSCode's Liquid Glass theme.
- Fonts, not included: IBM Plex Sans and JetBrains Mono.
- The wallpapers, sounds, cursors, folder icons and this page's banner are made by the scripts in `art/`, `cursors/` and `icons/`.

**Licence:** GPL-3.0-or-later, see [LICENSE](LICENSE). Some parts come from others: [THIRD-PARTY.md](THIRD-PARTY.md).

<p align="center"><img src="docs/line.svg" width="100%" alt=""></p>
