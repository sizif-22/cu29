# Parts from others

| Part | From | Licence |
|---|---|---|
| `niri/patch/cu29-niri.patch` | changes to niri | GPL-3.0-or-later, as niri |
| `apps/rscode/copper-theme` | RSCode's Liquid Glass theme, recolored. RSCode is derived from Visual Studio Code | Apache-2.0, with an MIT part: `LICENSE` and `NOTICE` in that folder |
| `apps/rscode/right-bar` | changes to RSCode 1.151.0.6 | Apache-2.0, as RSCode |
| `emoji/list.json` | English and Arabic names from Unicode CLDR | [Unicode License v3](https://www.unicode.org/license.txt), © Unicode, Inc. |
| `emoji/list.json` | order, groups and search words from Emojibase, through GTK | [MIT](https://github.com/milesj/emojibase/blob/master/LICENSE), © Miles Johnson |

Downloaded only with `--rustyfiles` or `--rscode`, and not part of this repository:

| App | From | Licence |
|---|---|---|
| RustyFiles 1.3.5 | [gelenmedya/rustyfiles](https://github.com/gelenmedya/rustyfiles), unchanged | MIT |
| RSCode 1.151.0.6 | [rokartur/rscode](https://github.com/rokartur/rscode), unchanged | Apache-2.0, with an MIT part |
| RSCode 1.151.0.6 with the right bar | the same source with `apps/rscode/right-bar/right-bar.patch`, built for cu29 | Apache-2.0, with an MIT part. `LICENSE`, `NOTICE` and the licences of its libraries are in the download |

Neither project made or checked cu29's build. Report problems with it to cu29.

Not included, installed by you: the fonts IBM Plex Sans, JetBrains Mono and Red Hat Text (OFL-1.1).

Names such as Slack, WhatsApp, Zen, Firefox, Claude, Anghami, Gmail, RustyFiles and RSCode belong to their owners. They are only used to say what works with what. cu29 is not connected to any of them.

`shell/Logos.qml` draws the logos of some apps in one color, so the dock can show them in copper: Claude, Zen, Firefox, Discord, WhatsApp, Slack, Zed, LibreOffice, and RSCode, RustyFiles, GridCraft, PDFCraft and PhotoCraft. They are not covered by cu29's licence: each belongs to its owner, and stands only for that app. If one of them is yours and you want it removed, open an issue. With `--icons copper` or `--icons color` the dock shows the icons of the apps on your own computer instead.
