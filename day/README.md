The panel behind the clock: `shell/Day.qml` and `shell/DayPanel.qml` show it, `day.py` fetches it.
- City: `"city": "Lisbon"` in `~/.config/cu29/settings.json`. Empty: the city of your time zone. The clock panel shows it, and a change counts at once. A name nobody knows gives the time zone's city.
- Weather: open-meteo.com.
- Prayers, off until `"prayers": true` in `~/.config/cu29/settings.json`: aladhan.com. It picks the method of the country; `"prayerMethod": 5` there chooses another. Two months are kept in `~/.cache/cu29`.
  The island speaks 10 minutes before each prayer and again at the time itself. The two do not depend on each other (`Day.qml`, `remind` and `call`).
- Meetings: the system's calendars (evolution-data-server). Mail: Gmail over IMAP, read-only, so nothing is marked as read.
- The Google sign-in lives in Settings > Online Accounts. Nothing of it is stored here.
- Messages: `shell/Notices.qml` collects them, `Island.qml` keeps the line, `IslandPanel.qml` draws the island that grows out of the bar. New mail comes at once, through a connection that `day.py watch` keeps open; each prayer 10 minutes before (`remind()` in `Day.qml`), then a countdown in the bar. Sounds: `art/sounds.py` makes `shell/sounds`.
- Links open with the default browser: Zen from Flatpak, in `~/.config/mimeapps.list`. Zen's Library > Routing > "Default route for external links" must be "Most recent space", or they land in a Little Zen window.
- `shell/Sheet.qml` is the shape both panels under the bar share: it grows out of its button; the blur comes when it stands still.
- Battery: `shell/Power.qml` notices the charger and the low levels (15% and 5%), `Battery.qml` draws it in the bar.
