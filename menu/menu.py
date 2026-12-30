#!/usr/bin/env python3
"""What the right-click menu of an app shows besides the usual lines. Prints one JSON object.

menu.py list APP            its recent and pinned things
menu.py pin APP FOLDER      pin a folder in that app's menu, or unpin it
"""
import json, os, shutil, sys, time, tomllib
import xml.etree.ElementTree as ET
from pathlib import Path
from urllib.parse import quote, unquote, urlparse

HOME = Path.home()
# On the way to every folder, so not worth a line.
ROOTS = {"/", "/home", "/run", "/run/media", "/run/media/" + HOME.name, str(HOME)}
KEPT = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "cu29/menu.json"
APPS = HOME / ".local/share/rustyard/apps"
CODE, FILES = "com.rokartur.rscode", "com.rustyfiles.linux"


def read(path, default):
    try:
        return json.loads(Path(path).read_text())
    except (OSError, ValueError):
        return default


def ago(ms):
    s = time.time() - ms / 1000
    return "now" if s < 90 else f"{s / 60:.0f} min" if s < 3600 else f"{s / 3600:.0f} h" if s < 86400 else f"{s / 86400:.0f} d"


def short(path):
    """Where a folder is, without its own name."""
    p = str(Path(path).parent)
    return p.replace(str(HOME), "Home", 1).replace(f"/run/media/{HOME.name}/", "", 1)


def rusty():
    """RustyFiles: pinned folders, and visited ones, newest first."""
    try:
        pinned = tomllib.loads((HOME / ".config/rustyfiles/settings.toml").read_text()).get("pinned", [])
    except (OSError, ValueError):
        pinned = []
    seen = read(HOME / ".local/share/rustyfiles/folder_history.json", [])
    return pinned, [e["path"] for e in sorted(seen, key=lambda e: -e.get("last_ms", 0))]


def code():
    """Folders opened in RSCode, newest first. It keeps no dates, so the order is remembered here."""
    d = read(HOME / ".rscode/User/globalStorage/storage.json", {})
    state = d.get("windowsState", {})
    now = [w.get("folder") for w in [state.get("lastActiveWindow") or {}, *state.get("openedWindows", [])]]
    known = list(d.get("profileAssociations", {}).get("workspaces", {}))
    paths = [unquote(urlparse(u).path) for u in [*now, *known] if u and u.startswith("file://")]
    kept = read(KEPT, {})
    order = list(dict.fromkeys([*paths[:sum(1 for u in now if u)], *kept.get("code", []), *paths]))[:30]
    if order != kept.get("code"):
        kept["code"] = order
        save(kept)
    return [p for p in order if Path(p).is_dir()]


def save(kept):
    try:
        KEPT.parent.mkdir(parents=True, exist_ok=True)
        new = KEPT.with_suffix(f".{os.getpid()}")
        new.write_text(json.dumps(kept))
        new.replace(KEPT)
    except OSError as e:
        print("not kept:", e, file=sys.stderr)


def folders(app, title, paths, run, pinned=None):
    lines = [{"icon": "files", "text": Path(p).name or p, "note": short(p), "run": [*run, p], **({} if pinned is None else {"pin": p, "pinned": pinned})} for p in paths]
    return {"title": title, "lines": lines}


def documents(kinds):
    """Files opened lately, from the desktop's own list."""
    try:
        marks = ET.parse(HOME / ".local/share/recently-used.xbel").getroot().iter("bookmark")
    except (OSError, ET.ParseError):
        return []
    got = [(m.get("visited") or m.get("modified") or "", unquote(urlparse(m.get("href", "")).path)) for m in marks if m.get("href", "").startswith("file://")]
    return [p for _, p in sorted(got, reverse=True) if p.lower().endswith(kinds) and Path(p).is_file()][:6]


KINDS = {
    "libreoffice-calc": (".ods", ".xlsx", ".xls", ".csv"), "rustyard-gridcraft": (".ods", ".xlsx", ".xls", ".csv"),
    "libreoffice-writer": (".odt", ".docx", ".doc", ".rtf"), "libreoffice-impress": (".odp", ".pptx", ".ppt"),
    "org.gnome.Papers": (".pdf",), "rustyard-pdfcraft": (".pdf",), "org.gnome.TextEditor": (".txt", ".md", ".log"),
    "org.gnome.Loupe": (".png", ".jpg", ".jpeg", ".webp", ".gif"), "rustyard-photocraft": (".png", ".jpg", ".jpeg", ".webp"),
    "org.gnome.Decibels": (".mp3", ".flac", ".ogg", ".wav", ".m4a"), "org.gnome.Showtime": (".mp4", ".mkv", ".webm", ".mov"),
}


def claude():
    app, found = shutil.which("claude-desktop"), []
    if not app:
        return []
    for f in (HOME / ".config/Claude/claude-code-sessions").glob("*/*/local_*.json"):
        d = read(f, {})
        if d.get("title") and not d.get("isArchived"):
            found.append(d)
    found.sort(key=lambda d: -max(d.get("lastFocusedAt") or 0, d.get("lastActivityAt") or 0))
    return [{"icon": "chat", "text": d["title"], "note": ago(max(d.get("lastFocusedAt") or 0, d.get("lastActivityAt") or 0)),
             "run": [app, "--password-store=gnome-libsecret", f"claude://code/continue?session={quote(d['sessionId'])}&source=desktop_action"]} for d in found[:6]]


def sections(app):
    mine = [p for p in read(KEPT, {}).get("pins", {}).get(app, []) if Path(p).is_dir()]
    if app == CODE:
        run = [str(HOME / ".local/lib/cu29/rscode")]
        # Projects visited in RustyFiles count too.
        recent = [p for p in dict.fromkeys([*code(), *(p for p in rusty()[1] if (Path(p) / ".git").exists())]) if p not in mine]
        return [folders(app, "Pinned folders", mine, run, True), folders(app, "Recent folders", recent[:6], run, False)]
    if app == FILES:
        run = [str(HOME / ".local/lib/cu29/rustyfiles")]
        pinned, recent = rusty()
        pinned = [p for p in pinned if p != str(HOME) and Path(p).is_dir()]
        return [folders(app, "Pinned", pinned[:8], run), folders(app, "Recent", [p for p in recent if p not in pinned and p not in ROOTS and Path(p).is_dir()][:5], run)]
    if app == "foot":
        recent = [p for p in code() if p not in mine]
        return [folders(app, "Pinned", mine, ["foot", "-D"], True), folders(app, "Open in", recent[:5], ["foot", "-D"], False)]
    if app == "com.anthropic.Claude":
        return [{"title": "Recent sessions", "lines": claude()}]
    if app in KINDS:
        return [{"title": "Recent files", "lines": [{"icon": "doc", "text": Path(p).name, "note": short(p), "open": p} for p in documents(KINDS[app])]}]
    return []


if __name__ == "__main__":
    what, app = sys.argv[1:3]
    if what == "pin":
        kept = read(KEPT, {})
        pins = kept.setdefault("pins", {}).setdefault(app, [])
        path = sys.argv[3]
        pins.remove(path) if path in pins else pins.append(path)
        save(kept)
    print(json.dumps({"app": app, "sections": [s for s in sections(app) if s["lines"]]}))
