# Emoji panel (Super + .)

`shell/EmojiPanel.qml` shows it, `shell/Emoji.qml` searches. Type in English or Arabic.

- `list.json`: every emoji with its names. `make.py` writes it from what Fedora has installed (GTK and Unicode CLDR). Run it again after a big update for new emoji.
- `type.py TEXT PID`: types the text into the window in front, through a second, virtual keyboard. Apps built on Chromium (Claude, Slack, Discord) ignore most emoji from a keyboard, so there it pastes and then puts your clipboard back.

The panel floats: drag it by any empty part. It stays open until Escape, the x or Super + . and remembers its place.
