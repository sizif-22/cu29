# Sleep, and two AppImages

Only for RustyFiles and RSCode installed with Rustyard. Without them, these commands open your usual file manager and code editor.

Sleep failed in a loop ("Freezing user space processes failed ... rustyfiles"). RustyFiles and RSCode are AppImages: one packed file, read through a helper program. Sleep stops the helper first; if the app then needs a part of itself that is not in memory, it hangs and the laptop cannot sleep.

`unpacked` starts them from an unpacked copy in `~/.cache/cu29/unpacked`. After an update by Rustyard it unpacks again by itself and removes the old copy. `~/.local/lib/cu29/rustyfiles` and `rscode` are links to it; the bar, the app menus, Super + E and "open in editor" use those.

Look for trouble with: `journalctl -k | grep -A1 "refusing to freeze"`
