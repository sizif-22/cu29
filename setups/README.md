# Setups

Super + S. One name opens a whole way of working: a Zen space with its links, today's meeting, a project in RSCode,
Slack with you set active, any app, a folder, a terminal command.

- Type part of the name and press Enter, or click it. Tab or the pen opens the editor. Escape goes back.
- "One tab each" in the editor is a switch. On: every app opens in its own tab of the top bar, and one that has none gets a new tab. Off: the old tabs are back, and a tab it made goes away if it is empty.
- Running one again brings back what is open. Links that are open in that space are not opened twice.
- A meeting is found by words in its title, today only: the running one, or the next. It opens at once, or 5 minutes before.
- What could not be opened is said in the island.
- Your setups are in `~/.config/cu29/setups.json`. If the file has a mistake it is left as it is.
- From a script: `qs ipc call setups run work`

`info.py` lists Zen's spaces and RSCode's folders, and only reads. `shell/Setups.qml` opens things, `shell/SetupsPanel.qml`
and `shell/SetupStep.qml` draw. Zen itself switches the space (`--space NAME`).

The default setup opens with the star key (Insert) or Super + Insert. Choose it with "Default setup" in a setup's editor.
It is kept as `"star": true`. A setup that is the only one is the default by itself.
