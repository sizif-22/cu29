# cu29's changes to niri

One patch for niri 26.04, `cu29-niri.patch`, holds all of them: minimizing, apps that are carried between tabs and screens, and dragging by the title bar.

- The minimize button works. The window waits on the workspace "minimized".
- It shrinks into its icon in the dock, and grows back out of it. The dock writes where its icons are to `$XDG_RUNTIME_DIR/cu29-dock`. How long it takes: `TIME` in `src/layout/park.rs`.
- That workspace cannot be reached by scrolling, by name or by number, and is never drawn.
- A minimized window that something else asks for, such as a clicked link, comes back to the tab in use.
- An app moved with Super+Ctrl+arrows is lifted a little, carried to its place and put down. To the other screen it slides out of one and into the other. To another tab it stays in sight while the tabs pass by. How long it is lifted, and how much smaller it gets: `LIFT_TIME` and `LIFT_SHRINK` in `src/layout/opening_window.rs`. How fast it travels: `window-movement` in `niri/config.kdl`.
- An app is dragged by its title bar, or anywhere with Super held (the terminal). It comes loose after 48 pixels: `INTERACTIVE_MOVE_START_THRESHOLD` in `src/layout/mod.rs`. Between two screens both show their part of it.
- Dropped on a tab in the top bar, it goes to that tab. Held there for a moment, the tab opens (`WAIT` in `src/input/tabs.rs`). The bar writes where its tabs are to `$XDG_RUNTIME_DIR/cu29-tabs`.

Build: unpack https://github.com/niri-wm/niri/archive/refs/tags/v26.04.tar.gz, `git apply cu29-niri.patch` inside it, then `build.sh /path/to/it`, then `install.py` again. It takes about ten minutes, needs 6 GB of memory at most, and `OUT=/some/folder build.sh …` puts the result elsewhere, for a try. A new version counts from the next login.
`start-niri` starts it, and falls back to Fedora's own niri if it does not match or does not start.
