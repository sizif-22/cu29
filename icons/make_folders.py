#!/usr/bin/env python3
"""Makes the Copper icon theme: Adwaita's folder icons in copper. Everything else stays Adwaita.
The drawings are GNOME's Adwaita icons (LGPL 3 or CC-BY-SA 3.0), only the colors change."""
import pathlib, re
SRC = pathlib.Path("/usr/share/icons/Adwaita/scalable")
OUT = pathlib.Path(__file__).parent / "Copper"
COLORS = {"#438de6": "#7a4121", "#62a0ea": "#8c4e28", "#a4caee": "#bd6d3c", "#afd4ff": "#dc9561", "#c0d5ea": "#e2a679",
          "#14498a": "#4b2916", "#1a5fb4": "#6e3a1c", "#1c71d8": "#a85a2a"}
files = [*SRC.glob("places/folder*.svg"), *SRC.glob("places/user-[bdh]*.svg"), SRC / "places/network-workgroup.svg", SRC / "mimetypes/inode-directory.svg"]
for f in files:
    out = OUT / "scalable" / f.parent.name / f.name
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(re.sub("|".join(COLORS), lambda m: COLORS[m[0].lower()], f.read_text(), flags=re.I))
(OUT / "index.theme").write_text("""[Icon Theme]
Name=Copper
Comment=Adwaita with copper folders
Inherits=Adwaita,hicolor
Directories=scalable/places,scalable/mimetypes

[scalable/places]
Context=Places
Size=128
MinSize=8
MaxSize=512
Type=Scalable

[scalable/mimetypes]
Context=MimeTypes
Size=128
MinSize=8
MaxSize=512
Type=Scalable
""")
print(len(files), "icons")
