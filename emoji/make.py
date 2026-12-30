#!/usr/bin/env python3
"""Writes list.json from what is installed: order and groups from GTK, English and Arabic names from Unicode CLDR.

Run again after an update to get new emoji. One entry: [emoji, tones, name, words to search, group].
tones: 0 has none. 1 has skin tones, and the light tone stands where the tone goes. 2 the same, and without a
tone that place takes the sign for "in color" (U+FE0F).
"""
import json, pathlib, re
import xml.etree.ElementTree as ET
import gi
gi.require_version("Gtk", "4.0")
from gi.repository import Gio, GLib, Gtk  # noqa: F401  Gtk registers the data

CLDR = pathlib.Path("/usr/share/unicode/cldr/common")
LIGHT, FULL = "\U0001f3fb", "\ufe0f"


def words(language):
    got = {}
    for part in ("annotationsDerived", "annotations"):
        for a in ET.parse(CLDR / part / f"{language}.xml").getroot().iter("annotation"):
            got.setdefault(a.get("cp").replace(FULL, ""), []).append(a.text.replace(" | ", " "))
    return got


def plain(text):
    """Arabic without vowel marks and with one form of alef, yeh and teh, the way people type a search."""
    text = re.sub("[\u064b-\u0652\u0640]", "", text)
    return text.translate(str.maketrans("أإآىة", "ااايه"))


english, arabic = words("en"), words("ar")
data = Gio.resources_lookup_data("/org/gtk/libgtk/emoji/en.data", 0)
out = []
for codes, name, _, keys, _, group in GLib.Variant.new_from_bytes(GLib.VariantType("a(aussasasu)"), data, False).unpack():
    if group == 2:
        continue
    tones = 2 if 0 in codes else int(ord(LIGHT) in codes)
    text = "".join(chr(c or ord(LIGHT)) for c in codes)
    bare = text.replace(LIGHT, "").replace(FULL, "")
    found = " ".join([name, *keys, *english.get(bare, []), plain(" ".join(arabic.get(bare, [])))]).lower()
    out.append([text, tones, name, " ".join(dict.fromkeys(found.split())), group])
here = pathlib.Path(__file__).parent / "list.json"
here.write_text("[\n" + ",\n".join(json.dumps(e, ensure_ascii=False, separators=(",", ":")) for e in out) + "\n]\n")
print(len(out), "emoji,", sum(1 for e in out if re.search("[\u0600-\u06ff]", e[3])), "with Arabic words")
