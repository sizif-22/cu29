# Screens, and a laptop's own keys

The keys for screens, airplane mode, menu, lock, all windows, calculator and favorites work when they send their usual names, see "The laptop's own keys" in `niri/config.kdl`. Without them: Super + P, I, L, Tab, C, Insert.

- Screens (`shell/Screens.qml`, `screens.py`): laptop only, same on both, side by side, second only. Kept for each screen in the
  shell's state folder. niri cannot show one screen on another, so "same on both" is a live picture (`shell/Mirror.qml`).
  "Second only" goes back after 15 seconds if it is not confirmed, and the laptop's screen returns when the other is unplugged.
- Airplane mode (`shell/Air.qml`): the kernel may switch the radios itself when the key is pressed. This follows it.
- Calculator: `shell/Calc.qml` and `shell/CalcPanel.qml`.
