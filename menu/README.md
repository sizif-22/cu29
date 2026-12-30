# What an app's right-click menu shows

`menu.py list APP` prints the recent and pinned things of one app. The shell (`shell/Extras.qml`) asks for them when the menu opens.

- RSCode: pinned and recent folders. Terminal: the same folders, to open there.
- RustyFiles: its own pinned folders and the last ones visited.
- Claude: the last Claude Code sessions.
- Others: their recent files, and the actions the app declares itself.
- WhatsApp: new messages and recent chats, straight from the running app (`apps/whatsapp`, `shell/Chats.qml`). Names and counts only.

Pausing notifications is in `shell/Quiet.qml` and works for every app.

## Slack: active, away, and a pause your colleagues see

Off until `"slack": true` in `~/.config/cu29/settings.json`, or `install.py --slack`. Then right-click Slack in the dock.

`~/.local/share/cu29/menu/slack.py connect` asks once for a key of a small Slack app that you create in your own workspace. The page it opens fills in the app for you.
It may only read and set your status and your pause (`users:read`, `users:write`, `dnd:read`, `dnd:write`). The key is kept in the login keyring.
To undo: `secret-tool clear service cu29-slack`, and delete the app on api.slack.com/apps.
