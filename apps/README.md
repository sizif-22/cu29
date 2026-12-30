# Copper for two apps

`install.py` does not touch these. Keep a copy of your own settings first.

RustyFiles (file manager)
- Copy `rustyfiles/Copper` to `~/.config/rustyfiles/themes/Copper`, then in settings: theme dark, theme folder Copper, background material Acrylic.
- Set the accent color to `#CF5F12`. Without it RustyFiles draws some folders blue, because it picks a color before the desktop has answered.
- On Linux it draws its own square corners and standard buttons. To get the desktop's frame, change `WindowDecorations::Client` to `WindowDecorations::Server` in `crates/rf-ui/src/title_bar.rs` and build it. It hides its own buttons when the desktop draws the frame.

RSCode (code editor)
- Copy `rscode/copper-theme` to `~/.rscode/extensions/`, or package it as a VSIX, then set the color theme to Copper in `~/.rscode/User/settings.json`.
- With KDE, merge the rest of `rscode/settings.json`. Leave it out on niri, which draws no window buttons. `window.titleBarStyle: native` lets the desktop draw the frame. The theme is recolored from RSCode's Liquid Glass theme (Apache-2.0).

