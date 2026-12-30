WhatsApp runs in ZapZap (Flathub, com.rtosta.zapzap), a window around WhatsApp Web.

`install.py --whatsapp` does the hidden start, the bar and the `[system]` settings. The file limit and the donation message are up to you.

- `com.rtosta.zapzap.desktop` belongs in `~/.config/autostart`: it starts hidden at login, so it stays connected.
- Closing the window keeps it running. To end it: `flatpak kill com.rtosta.zapzap`.
- Files: only Downloads. `flatpak override --user --nofilesystem=xdg-documents --nofilesystem=xdg-pictures com.rtosta.zapzap`
- The bar on top: `usercustomize.py` belongs in `~/.var/app/com.rtosta.zapzap/data/cu29/`, with
  `flatpak override --user --env=PYTHONPATH=/var/data/cu29 --env=QT_WAYLAND_DISABLE_WINDOWDECORATION=1 com.rtosta.zapzap`.
- In `~/.var/app/com.rtosta.zapzap/config/ZapZap/ZapZap.conf`, under `[system]`: `csr=true`, `menubar=false`, `sidebar=false`. Change it while the app is stopped.
- No donation message: `donation_message=true` under `[notification]` in the same file (true means hidden).

## Chats in the dock's menu

While WhatsApp runs, `usercustomize.py` answers the desktop on `$XDG_RUNTIME_DIR/app/com.rtosta.zapzap/cu29.sock`, which only you can open.
It gives the names of the newest chats and how many messages wait, and opens a chat when you click it. It never gives message texts.
