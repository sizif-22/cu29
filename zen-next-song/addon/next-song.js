// Runs inside Anghami's page. The browser tells the desktop only title, singer and album of the song that plays,
// so the songs before and after it travel behind the album's name, split by an invisible character.
// shell/Media.qml reads them. Nothing is stored or sent anywhere else.
(() => {
  const SPLIT = "\u2063";
  const session = navigator.mediaSession;
  if (!session) return;
  const player = () => window.angMedEng?.player;
  const text = v => String(v ?? "").replaceAll(SPLIT, "").trim();
  const line = song => (song ? [text(song.title), text(song.artist)].filter(Boolean).join(" - ") : "");

  // The page's own list, in the order it will play, also when shuffled. At the ends it goes around, as the page does.
  function around() {
    const queue = player()?.currentQueue, songs = queue?.songs, at = Number(queue?.index);
    if (!Array.isArray(songs) || songs.length < 2 || !songs[at]) return null;
    // During an ad or a radio show the list is about something else.
    if (text(songs[at].title) !== text(session.metadata?.title)) return null;
    return [songs[at - 1] ?? songs[songs.length - 1], songs[at + 1] ?? songs[0]].map(line);
  }
  function tell() {
    const now = session.metadata;
    if (!now) return;
    const album = now.album.split(SPLIT)[0], both = around();
    const full = both ? [album, ...both].join(SPLIT) : album;
    if (now.album !== full) now.album = full;
  }
  setInterval(() => { try { tell(); } catch { /* the page changed: the player goes on without the names */ } }, 1000);

  // Anghami's "previous" only starts the song again after its first 5 seconds. From the desktop it goes to the song before.
  const set = session.setActionHandler.bind(session);
  session.setActionHandler = (action, run) => set(action, action !== "previoustrack" || !run ? run : details => {
    try { if (player()?.currentTime > 5) player().currentTime = 0; } catch { /* then it starts again */ }
    return run(details);
  });
})();
