# The next song's name, from Anghami to the player

Zen tells the desktop only which song plays now. This add-on puts the songs before and after it behind the album's name, and `shell/Media.qml` reads them for the hover labels. It runs only on play.anghami.com and sends nothing anywhere.
It also makes "back" on the desktop go to the song before; Anghami itself starts the song again after its first 5 seconds.

It reads `window.angMedEng.player.currentQueue`. If Anghami renames that, the labels fall back to what the player remembers.

Install `next-song.xpi`, which is not signed: about:addons, the gear, "Install Add-on From File". Zen takes it only when it is signed by Mozilla (addons.mozilla.org, "on your own"), or when `xpinstall.signatures.required` is false. To try it until Zen closes: about:debugging, "This Zen", "Load Temporary Add-on".
After a change in `addon/`, zip the two files again as `next-song.xpi`.
