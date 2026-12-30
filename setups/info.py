#!/usr/bin/env python3
"""What the setups widget offers, as one JSON object: Zen's spaces with the links open in them, and RSCode's folders.
Only reads. Zen writes its file every few seconds, and when it closes."""
import configparser, json, struct, sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "menu"))
import menu  # noqa: E402

ZEN = Path.home() / ".var/app/app.zen_browser.zen/.zen"


def unpack(b):
    """Mozilla's own LZ4 file: 8 bytes of name, the size, one LZ4 block."""
    if b[:8] != b"mozLz40\0":
        raise ValueError("not a Mozilla LZ4 file")
    size, s, o, i = struct.unpack("<I", b[8:12])[0], b[12:], bytearray(), 0

    def more(n):
        nonlocal i
        if n == 15:
            while True:
                c = s[i]; i += 1; n += c
                if c != 255:
                    break
        return n
    while i < len(s):
        token = s[i]; i += 1
        n = more(token >> 4)
        o += s[i:i + n]; i += n
        if i >= len(s):
            break
        back = s[i] | s[i + 1] << 8; i += 2
        n = more(token & 15) + 4
        at = len(o) - back
        if back >= n:
            o += o[at:at + n]
        else:
            o += (o[at:] * (n // back + 1))[:n]
    if len(o) != size:
        raise ValueError("cut short")
    return json.loads(o)


def spaces():
    ini = configparser.ConfigParser()
    ini.read([ZEN / "installs.ini"])
    folder = next((ini[s]["Default"] for s in ini.sections() if "Default" in ini[s]), None)
    if not folder:
        return []
    d = unpack((ZEN / folder / "zen-sessions.jsonlz4").read_bytes())
    out = [{"id": s["uuid"], "name": s.get("name", ""), "links": []} for s in d.get("spaces", [])]
    by = {s["id"]: s["links"] for s in out}
    for t in d.get("tabs", []):
        entries = t.get("entries") or []
        at = min(max(t.get("index", 1), 1), len(entries)) - 1
        url = entries[at].get("url", "") if entries else ""
        if url.startswith("http") and t.get("zenWorkspace") in by:
            by[t["zenWorkspace"]].append(url)
    return out


if __name__ == "__main__":
    try:
        found = spaces()
    except (OSError, ValueError, KeyError, IndexError, TypeError) as e:
        print("zen:", e, file=sys.stderr)
        found = []
    print(json.dumps({"spaces": found, "folders": menu.code()[:8]}))
