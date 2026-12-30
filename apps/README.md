# Copper inside your apps

`install.py` does these for you, and `--undo` takes them out again. It changes only the settings named here and leaves the rest of your files alone.

| App | What changes | When |
|---|---|---|
| RustyFiles, file manager | copper theme with its own icons, accent color, see-through background | when you have it |
| RSCode, code editor | copper theme for the window, code and terminal | when you have it |
| both | installed for you, as part of the theme | `--rustyfiles`, `--rscode` |
| both | folders open in RustyFiles, code and text in RSCode, "Show in folder" too | `--default-apps` |
| WhatsApp (ZapZap) | slim copper bar with three buttons, starts hidden, chats in the dock's menu | `--whatsapp` |

`--no-apps` leaves RustyFiles and RSCode as they are. Close RustyFiles and WhatsApp before you install or undo: they write their settings when they close.

## Getting the apps with cu29

`./install.py --rustyfiles --rscode` downloads them from GitHub and checks every file against its SHA-256 before anything changes.

- RustyFiles 1.3.5: the official one, from its own project, with our theme.
- RSCode 1.151.0.6: the official one, and in it our build of the program, with the bar on the right. That build is on cu29's releases page, with its licences and the patch.
- They stay at these versions. When a new cu29 has newer ones, the same options bring them. They live in `~/.local/share/cu29-apps`, and are used instead of other copies of the same app that you have. `--undo` takes them out; your files and the apps' own settings stay.
- No internet there? Put the files in a folder and name it: `CU29_DOWNLOADS=folder ./install.py --rscode`

## RustyFiles

- `rustyfiles/Copper` goes to `~/.config/rustyfiles/themes/Copper`. In `settings.toml`: `theme`, `theme_folder`, `backdrop` and `accent_color`.
- The accent is `#CF5F12`. Without it RustyFiles draws some folders blue.
- The theme asks for the font Red Hat Text. Without it RustyFiles uses your own.
- By hand, if you build RustyFiles yourself: it draws square corners and its own buttons on Linux. For the desktop's frame, change `WindowDecorations::Client` to `WindowDecorations::Server` in `crates/rf-ui/src/title_bar.rs`.

## RSCode

- `rscode/copper-theme` goes to `~/.rscode/extensions`. In `settings.json`: the color theme, and no names next to the icons of the second side bar. A `settings.json` with comments is left alone; choose Copper under Color Theme instead.
- On a desktop that draws window frames, such as KDE, also add the `window.` lines of `rscode/settings.json`.
- By hand: [a second activity bar on the right](rscode/right-bar/README.md). It is a change to RSCode itself: `--rscode` brings it ready, or you build it.

## Others

- [WhatsApp](whatsapp/README.md): all details.
- Claude for Linux asks "Approve Claude on this computer" at every start on niri, because it does not know the desktop and saves no keys. Add `--password-store=gnome-libsecret` after the program's name in the `Exec=` lines of its launcher (a copy in `~/.local/share/applications`).
- GTK apps, the terminal, the launcher and Zen have their own folders: `gtk`, `foot`, `fuzzel`, `zen`.
