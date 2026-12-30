The lock screen: `cu29-lock` runs `../shell/lock.qml`, linked as `~/.local/lib/cu29/lock`.
- Super+L, the user menu and going to sleep all use it. It checks the password with the same service as swaylock.
- If it stops for any reason other than the right password, swaylock takes over and the screen stays locked.
- Stuck? Ctrl+Alt+F3, log in, `pkill -f shell/lock.qml`, then Ctrl+Alt+F1 (or F2): swaylock is there.
