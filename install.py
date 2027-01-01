#!/usr/bin/env python3
"""Installs cu29 for your user, and takes it out again. Never needs a password.

  ./install.py                  the desktop: bar, dock, panels, window settings, terminal, themes, icons, cursor
  ./install.py --dry-run        only say what would happen
  ./install.py --undo           put everything back as it was

RSCode and RustyFiles get the copper theme too, when you have them. --no-apps leaves them as they are.

Also, each only when you ask for it:
  --prayers     prayer times in the clock panel and the bar
  --city NAME   the city for the weather and prayers. Without it: the city of your time zone
  --icons WHICH cu29: the icons drawn for this theme, unless you choose. copper: your apps' own icons in copper
                tones. color: your apps' own icons as they are
  --slack       active or away from Slack's menu in the dock
  --sound       the filters "Clear microphone" and "Fuller speakers" (laptops with their own speakers)
  --zsh         the terminal's shell settings and prompt, as ~/.zshrc
  --touchpad    a drag goes on when the finger reaches the edge of the touchpad
  --rustyfiles  gets RustyFiles, the file manager, and puts it in copper (38 MB)
  --rscode      gets our RSCode, the code editor: in copper, with a second bar on the right (272 MB)
  --default-apps  folders open in RustyFiles, code and text in RSCode
  --whatsapp    WhatsApp (ZapZap from Flathub): the slim copper bar, and your chats in the dock's menu
  --warm        loads everyday apps into memory after login, for a slow disk

What was there before is moved to ~/.local/state/cu29/backup, never deleted. Run it again to update:
settings that you changed yourself are left alone.
"""
import argparse, datetime, hashlib, json, os, platform, shutil, subprocess, sys, tarfile, urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
HOME = Path.home()
APP = HOME / ".local/share/cu29"
STATE = HOME / ".local/state/cu29"
NOTE = STATE / "install.json"
CONFIG = HOME / ".config/cu29"
LOOK = "org.gnome.desktop.interface"
NEEDED = {"niri": "niri", "qs": "quickshell"}
USEFUL = {"foot": "foot", "fuzzel": "fuzzel", "swayidle": "swayidle", "swaylock": "swaylock", "playerctl": "playerctl", "brightnessctl": "brightnessctl",
          "pactl": "pulseaudio-utils", "wpctl": "wireplumber", "nmtui": "NetworkManager-tui", "secret-tool": "libsecret"}


def short(p):
    return str(p).replace(str(HOME), "~", 1)


def there(p):
    return os.path.lexists(p)


def digest(p):
    """What is in a file or folder, to see later whether you changed it."""
    if p.is_symlink():
        return "link " + os.readlink(p)
    if p.is_file():
        return hashlib.sha256(p.read_bytes()).hexdigest()
    return {str(f.relative_to(p)): digest(f) for f in sorted(p.rglob("*")) if f.is_symlink() or f.is_file()}


def remove(p):
    if p.is_symlink() or p.is_file():
        p.unlink()
    elif p.is_dir():
        shutil.rmtree(p)


def tell(*command):
    """Runs a command that may be missing or fail. Gives back what it said, or None."""
    try:
        r = subprocess.run(command, capture_output=True, text=True, timeout=20)
    except (OSError, subprocess.TimeoutExpired):
        return None
    return r.stdout.strip() if r.returncode == 0 else None


class Book:
    """What was installed. Written down before each step, so an install that broke off can be undone too."""

    def __init__(self, dry=False):
        self.dry = dry
        try:
            self.d = json.loads(NOTE.read_text())
        except FileNotFoundError:
            self.d = {"items": [], "folders": [], "look": {}, "services": []}

    def save(self):
        if self.dry:
            return
        STATE.mkdir(parents=True, exist_ok=True)
        new = NOTE.with_suffix(".new")
        new.write_text(json.dumps(self.d, indent=1))
        new.replace(NOTE)

    def item(self, path):
        return next((i for i in self.d["items"] if i["path"] == str(path)), None)

    def parents(self, path):
        missing = [p for p in path.parents if not p.exists()]
        self.d["folders"] += [str(p) for p in missing if str(p) not in self.d["folders"]]
        self.save()
        path.parent.mkdir(parents=True, exist_ok=True)

    def put(self, path, make, yours=False):
        """Places one thing. make(path) creates it. yours: a setting you may change, which an update leaves alone."""
        item = self.item(path)
        if item and there(path):
            if yours and item["was"] is not None and digest(path) != item["was"]:
                print(f"  kept     {short(path)}: you changed it")
                return
            if not self.dry:
                remove(path)
        elif there(path) and not item:
            backup = STATE / "backup" / path.relative_to(HOME)
            print(f"  move     {short(path)} -> {short(backup)}")
            if there(backup):
                sys.exit(f"There is already a backup at {backup}. Move it away first.")
            item = {"path": str(path), "backup": str(backup), "was": None}
            if not self.dry:
                self.d["items"].append(item)
                self.save()
                backup.parent.mkdir(parents=True, exist_ok=True)
                os.rename(path, backup)
        elif not item:
            item = {"path": str(path), "backup": None, "was": None}
            self.d["items"].append(item)
        print(f"  install  {short(path)}")
        if self.dry:
            return
        self.parents(path)
        make(path)
        item["was"] = digest(path)
        self.save()


    def settings(self, path, kind, changes, section=None):
        """Changes single settings in a file that belongs to another app. The rest of the file stays as it is."""
        try:
            old = path.read_text()
        except FileNotFoundError:
            old = None
        note = next((n for n in self.d.setdefault("settings", []) if n["path"] == str(path)), None)
        if note is None:
            note = {"path": str(path), "kind": kind, "before": old, "after": None, "keys": [], "exact": True}
        elif old != note["after"]:
            note["exact"] = False       # changed by you or the app in between: undo only takes out our own settings
        now = old or ""
        for key, value in changes.items():
            had = read_setting(now, kind, section, key)
            mine = next((k for k in note["keys"] if (k["section"], k["key"]) == (section, key)), None)
            if mine and had != mine["new"]:
                print(f"  kept     {short(path)}: {key}, you changed it")
                continue
            if had == value:
                continue
            if not mine:
                note["keys"].append({"section": section, "key": key, "old": had, "new": value})
            else:
                mine["new"] = value
            now = write_setting(now, kind, section, key, value)
        if now == (old or ""):
            return
        print(f"  settings {short(path)}: " + ", ".join(changes))
        if self.dry:
            return
        note["after"] = now
        if note not in self.d["settings"]:
            self.d["settings"].append(note)
        self.parents(path)          # also saves the note
        path.write_text(now)


# ------------------------------------------------- settings of other apps
# kind: json (RSCode), toml (RustyFiles, the part before its first table), ini (with sections), list (RSCode's list of extensions)
class Unreadable(Exception):
    pass


def ini_span(lines, section):
    """The lines that belong to a section, or None."""
    if section is None:
        return 0, next((i for i, l in enumerate(lines) if l.startswith("[")), len(lines))
    start = next((i for i, l in enumerate(lines) if l.strip() == f"[{section}]"), None)
    if start is None:
        return None
    return start + 1, next((i for i in range(start + 1, len(lines)) if lines[i].startswith("[")), len(lines))


def ini_line(lines, section, key):
    span = ini_span(lines, section)
    return next((i for i in range(*span) if lines[i].split("=")[0].strip() == key and "=" in lines[i]), None) if span else None


def load_json(now, empty):
    try:
        d = json.loads(now) if now.strip() else empty
    except ValueError:
        raise Unreadable
    if type(d) is not type(empty):
        raise Unreadable
    return d


def read_setting(now, kind, section, key):
    if kind == "json":
        return load_json(now, {}).get(key)
    if kind == "list":
        return next((e for e in load_json(now, []) if e.get("identifier", {}).get("id") == key), None)
    lines = now.split("\n")
    i = ini_line(lines, section, key)
    return None if i is None else lines[i].split("=", 1)[1].strip()


def write_setting(now, kind, section, key, value):
    """value None takes the setting out."""
    if kind == "json":
        d = load_json(now, {})
        d.pop(key, None) if value is None else d.update({key: value})
        tab = next((l[:len(l) - len(l.lstrip())] for l in now.split("\n") if l.startswith((" ", "\t"))), "    ")
        return json.dumps(d, indent=tab, ensure_ascii=False) + "\n"
    if kind == "list":
        d = [e for e in load_json(now, []) if e.get("identifier", {}).get("id") != key]
        return json.dumps(d + ([value] if value else []), ensure_ascii=False)
    gap = " = " if kind == "toml" else "="
    lines = now.split("\n")
    i = ini_line(lines, section, key)
    if i is not None:
        lines[i:i + 1] = [] if value is None else [f"{key}{gap}{value}"]
    elif value is not None:
        span = ini_span(lines, section)
        if span is None:
            while lines and not lines[-1].strip():
                lines.pop()
            lines += ([""] if lines else []) + [f"[{section}]", f"{key}{gap}{value}", ""]
        else:
            at = span[1]
            while at > span[0] and not lines[at - 1].strip():
                at -= 1
            lines.insert(at, f"{key}{gap}{value}")
    return "\n".join(lines)


def settings_back(note, dry):
    """Puts back what cu29 changed in another app's settings, and leaves what changed since."""
    path = Path(note["path"])
    if not path.exists():
        return
    now = path.read_text()
    print(f"  settings {short(path)}: back as they were")
    if note["exact"] and now == note["after"]:                # untouched since: exactly the old file
        new = note["before"]
    else:
        new = now
        for k in reversed(note["keys"]):
            try:
                if read_setting(new, note["kind"], k["section"], k["key"]) == k["new"]:
                    new = write_setting(new, note["kind"], k["section"], k["key"], k["old"])
            except Unreadable:
                print(f"  ! {short(path)} cannot be read. Take out yourself: {k['key']}")
        if note["before"] is None and new.strip() in ("", "{}", "[]"):
            new = None
    if dry:
        return
    path.unlink() if new is None else path.write_text(new)


# ------------------------------------------------------------------ install
def copy(source):
    def make(to):
        if source.is_dir():
            shutil.copytree(source, to, ignore=shutil.ignore_patterns(".git", "__pycache__", "README.md"))
        else:
            shutil.copy(source, to)
    return make


def link(target):
    return lambda to: to.symlink_to(target)


def text(what):
    return lambda to: to.write_text(what)


def program(to):
    shutil.copytree(HERE, to, ignore=shutil.ignore_patterns(".git", "__pycache__"))


def cursor(to):
    subprocess.run([sys.executable, str(HERE / "cursors/make_cursors.py"), str(to.parent), "Orbit"], check=True, stdout=subprocess.DEVNULL)


def choices(changes, dry):
    file = CONFIG / "settings.json"
    try:
        now = json.loads(file.read_text())
    except FileNotFoundError:
        now = {"city": "", "prayers": False, "slack": False, "icons": "cu29"}
    except ValueError:
        sys.exit(f"{file} has a mistake. Correct it, or move it away, and run this again.")
    now.update(changes)
    if not dry:
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(json.dumps(now, indent=2, ensure_ascii=False) + "\n")
    print(f"  settings {short(file)}: " + ", ".join(f"{k} {'on' if v is True else 'off' if v is False else v or 'not set'}" for k, v in now.items()))


def devices(speakers, mic):
    """The laptop's own speakers, headphones and microphone, as PipeWire names them."""
    def names(kind):
        try:
            return [d["name"] for d in json.loads(tell("pactl", "-f", "json", "list", kind) or "[]")]
        except (ValueError, KeyError):
            return []
    sinks, sources = names("sinks"), [n for n in names("sources") if not n.endswith(".monitor")]
    own = lambda all_, *words: next((n for w in words for n in all_ if ".pci-" in n and w in n), None)
    return (speakers or own(sinks, "Speaker", "analog-stereo"), own(sinks, "Headphones"), mic or own(sources, "Mic1", "Mic", "analog-stereo"))


GITHUB = "https://github.com/"
OURS = HOME / ".local/share/cu29-apps"
# What --rustyfiles and --rscode get: always these files, checked by their SHA-256.
GETS = {
    ("rustyfiles", "x86_64"): [("rustyfiles.AppImage", GITHUB + "gelenmedya/rustyfiles/releases/download/v1.3.5/rustyfiles-linux-x86_64.AppImage",
                                37497336, "fd18258de50565f97e1404b0da839b9158c31ed64d4e78282a43f6ff250cd618")],
    ("rustyfiles", "aarch64"): [("rustyfiles.AppImage", GITHUB + "gelenmedya/rustyfiles/releases/download/v1.3.5/rustyfiles-linux-aarch64.AppImage",
                                 35949064, "3c122c14bcad5bb6bbff34bfdbc95ea300fb0b5945ba1f43af4cb03aea230aad")],
    ("rscode", "x86_64"): [("rscode.AppImage", GITHUB + "rokartur/rscode/releases/download/v1.151.0.6/RSCode-1.151.0.6-linux-x64.AppImage",
                            232618488, "ebbd1751190905ffeedc9ebd03e3d43e48334c10611b4db7fcbadbc52ed2b373"),
                           ("right-bar", GITHUB + "sizif-22/cu29/releases/download/rscode-1.151.0.6/rscode-right-bar-1.151.0.6-x64.tar.xz",
                            39370568, "27aec901f50af2da257bfc3221050f1c4822c9e244e2eb93b857c1c248ba38b5")],
}
ROOM = {"rustyfiles": 200, "rscode": 1200}        # MB, unpacked


def sha(path):
    with open(path, "rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def get(o, b):
    """Downloads the apps you asked for, before anything else changes. Gives back where each file waits."""
    wanted = [n for n in ("rustyfiles", "rscode") if getattr(o, n)]
    waiting, lists = {}, {}
    for name in wanted:
        lists[name] = GETS.get((name, platform.machine()))
        if not lists[name]:
            sys.exit(f"There is no {name} of ours for {platform.machine()} computers. Nothing was changed. Leave out --{name}.")
    store = HOME / ".cache/cu29/downloads"
    for name in wanted:
        for file, url, size, good in lists[name]:
            item = b.item(OURS / name / file)
            if item and item.get("from") == good and there(OURS / name / file):
                continue        # already here
            if o.dry_run:
                print(f"  download {url} ({size // 1000000} MB)")
                waiting[name, file] = None
                continue
            to = store / url.rsplit("/", 1)[1]
            to.parent.mkdir(parents=True, exist_ok=True)
            given = Path(os.environ.get("CU29_DOWNLOADS") or store) / to.name      # a folder where the files are already
            if given.exists() and sha(given) == good:
                waiting[name, file] = given
                continue
            if shutil.disk_usage(HOME).free < (ROOM[name] * 1000000 + size):
                sys.exit(f"{name} needs about {ROOM[name]} MB of free space. Nothing was changed.")
            print(f"  download {url} ({size // 1000000} MB)", flush=True)
            part = to.with_name(to.name + ".part")
            try:
                with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "cu29"}), timeout=60) as r, open(part, "wb") as f:
                    shutil.copyfileobj(r, f, 1 << 20)
            except OSError as e:
                part.unlink(missing_ok=True)
                sys.exit(f"The download failed: {e}. Nothing was changed. Run this again.")
            if sha(part) != good:
                part.unlink()
                sys.exit("The download is not the file it should be. Nothing was changed.")
            part.rename(to)
            waiting[name, file] = to
    return waiting


def place(waiting, b):
    def app(source):
        def make(to):
            shutil.copyfile(source, to)
            to.chmod(0o755)
        return make

    def unpack(source):
        def make(to):
            to.mkdir()
            with tarfile.open(source) as t:
                t.extractall(to, filter="data")
        return make

    for (name, file), source in waiting.items():
        to = OURS / name / file
        b.put(to, unpack(source) if file == "right-bar" else app(source))
        if source:
            b.item(to)["from"] = sha(source)
            b.save()
            if source.parent == HOME / ".cache/cu29/downloads":
                source.unlink()


def runs(name):
    return tell("pgrep", "-x", "-u", str(os.getuid()), name) is not None


def apps(o, b):
    """The copper themes inside other apps, and what they open."""
    yard = HOME / ".local/share/rustyard/apps"
    ours = {n: getattr(o, n) or (OURS / n / f"{n}.AppImage").exists() for n in ("rscode", "rustyfiles")}
    has = {n: bool(ours[n] or shutil.which(n) or (yard / n / f"{n}.AppImage").exists() or folder.exists())
           for n, folder in {"rscode": HOME / ".rscode", "rustyfiles": HOME / ".config/rustyfiles"}.items()}

    def change(app, *a, **k):
        try:
            b.settings(*a, **k)
        except Unreadable:
            print(f"  ! {short(a[0])} has comments or a mistake, so it was left alone. See apps/README.md for {app}.")

    if has["rscode"] and not o.no_apps:
        theme = json.loads((HERE / "apps/rscode/copper-theme/package.json").read_text())
        folder = HOME / f".rscode/extensions/local.copper-theme-{theme['version']}"
        listed = folder.parent / "extensions.json"
        b.put(folder, copy(HERE / "apps/rscode/copper-theme"))
        if listed.exists():         # without this list RSCode looks at the folders itself
            change("RSCode", listed, "list", {"local.copper-theme": {
                "identifier": {"id": "local.copper-theme"}, "version": theme["version"],
                "location": {"$mid": 1, "path": str(folder), "scheme": "file"}, "relativeLocation": folder.name,
                "metadata": {"isApplicationScoped": False, "isMachineScoped": False, "isBuiltin": False, "pinned": False, "source": "vsix"}}})
        change("RSCode", HOME / ".rscode/User/settings.json", "json", {"workbench.colorTheme": "Copper", "workbench.secondarySideBar.showLabels": False})
    if has["rustyfiles"] and not o.no_apps:
        b.put(HOME / ".config/rustyfiles/themes/Copper", copy(HERE / "apps/rustyfiles/Copper"))
        if runs("rustyfiles"):
            print("  ! RustyFiles is open and would undo its new settings. Close it and run this again.")
        else:
            b.settings(HOME / ".config/rustyfiles/settings.toml", "toml", {"theme": '"dark"', "theme_folder": '"Copper"', "backdrop": '"acrylic"', "accent_color": '"#CF5F12"'})

    if o.default_apps or any(ours.values()):
        kinds = {}
        for app, id_ in {"rustyfiles": "com.rustyfiles.linux", "rscode": "com.rokartur.rscode"}.items():
            if not has[app]:
                if o.default_apps:
                    print(f"  skipped  {app} as a default app: it is not installed")
                continue
            if not (o.default_apps or ours[app]):
                continue
            launcher = (HERE / f"apps/launchers/{id_}.desktop").read_text()
            start = f"{HOME}/.local/lib/cu29/{app}"         # quotes only when needed: xdg-mime does not understand them
            launcher = launcher.replace(f"@LIB@/{app}", f'"{start}"' if " " in start else start)
            if ours[app]:               # no other launcher shows it
                launcher = launcher.replace("NoDisplay=true\n", "")
            b.put(HOME / f".local/share/applications/{id_}.desktop", text(launcher))
            if not o.default_apps:
                continue
            opens = next(l for l in launcher.split("\n") if l.startswith("MimeType="))[9:]
            kinds.update({m: id_ + ".desktop" for m in opens.split(";") if m})
        if has["rustyfiles"] and o.default_apps:       # "Show in folder" of other apps
            service = (HERE / "apps/launchers/org.rustyfiles.FileManager1.service").read_text().replace("@LIB@", str(HOME / ".local/lib/cu29"))
            b.put(HOME / ".local/share/dbus-1/services/org.rustyfiles.FileManager1.service", text(service))
        if kinds:
            b.settings(HOME / ".config/mimeapps.list", "ini", kinds, "Default Applications")

    if o.whatsapp:
        zap, home = "com.rtosta.zapzap", HOME / ".var/app/com.rtosta.zapzap"
        if tell("flatpak", "info", zap) is None:
            print(f"  skipped  WhatsApp: it needs ZapZap. flatpak install flathub {zap}")
        elif zap in (tell("flatpak", "ps", "--columns=application") or "").split():
            print(f"  ! WhatsApp is running, so it was left alone. Stop it (flatpak kill {zap}) and run this again.")
        else:
            b.put(home / "data/cu29/usercustomize.py", copy(HERE / "apps/whatsapp/usercustomize.py"))
            b.settings(HOME / f".local/share/flatpak/overrides/{zap}", "ini", {"PYTHONPATH": "/var/data/cu29", "QT_WAYLAND_DISABLE_WINDOWDECORATION": "1"}, "Environment")
            b.settings(home / "config/ZapZap/ZapZap.conf", "ini", {"csr": "true", "menubar": "false", "sidebar": "false"}, "system")
            b.put(HOME / f".config/autostart/{zap}.desktop", copy(HERE / f"apps/whatsapp/{zap}.desktop"), yours=True)


def install(o):
    if CONFIG.parent != Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config"):
        sys.exit("cu29 only works with the usual ~/.config folder. XDG_CONFIG_HOME points somewhere else.")
    missing = [p for c, p in NEEDED.items() if not shutil.which(c)]
    if missing:
        print("Missing: " + ", ".join(missing) + ". On Fedora: sudo dnf install " + " ".join(missing))
        if not (o.force or o.dry_run):
            sys.exit("Nothing was changed. Install them first, or add --force.")
    if HERE == APP:
        sys.exit("Run install.py from the folder you downloaded, not from the installed copy.")

    speakers = headphones = mic = None
    if o.sound:
        speakers, headphones, mic = devices(o.speakers, o.mic)
        if not speakers or not mic:
            sys.exit("No built-in speakers or microphone found. Nothing was changed. Name them yourself:\n"
                     "  pactl list short sinks; pactl list short sources\n  ./install.py --sound --speakers NAME --mic NAME")

    print("Installing cu29" + (" (dry run, nothing changes)" if o.dry_run else ""))
    b = Book(o.dry_run)
    waiting = get(o, b)
    b.put(APP, program)
    b.put(HOME / ".config/quickshell", link(APP / "shell"))
    niri = {f: (HERE / "niri" / f).read_text() for f in ("config.kdl", "tabs.kdl", "laptop-keys.kdl")}
    b.put(HOME / ".config/niri", lambda to: (to.mkdir(), [(to / f).write_text(t) for f, t in niri.items()]), yours=True)
    for name in ("foot", "fuzzel", "swaylock"):
        b.put(HOME / ".config" / name, copy(HERE / name), yours=True)
    b.put(HOME / ".config/gtk-3.0/gtk.css", copy(HERE / "gtk/gtk-3.css"), yours=True)
    b.put(HOME / ".config/gtk-4.0/gtk.css", copy(HERE / "gtk/gtk-4.css"), yours=True)
    b.put(HOME / ".local/share/icons/Copper", link(APP / "icons/Copper"))
    for name, target in {"lock": "lock/cu29-lock", "start-niri": "niri/patch/start-niri", "rscode": "sleep/unpacked", "rustyfiles": "sleep/unpacked"}.items():
        b.put(HOME / ".local/lib/cu29" / name, link(APP / target))
    look = {"icon-theme": "'Copper'", "color-scheme": "'prefer-dark'", "accent-color": "'orange'"}
    if tell(sys.executable, "-c", "import cairo, PIL") is not None:
        b.put(HOME / ".local/share/icons/Copper-Orbit", cursor)
        b.put(HOME / ".local/share/icons/default/index.theme", text("[Icon Theme]\nName=Default\nInherits=Copper-Orbit\n"), yours=True)
        look["cursor-theme"] = "'Copper-Orbit'"
    else:
        print("  skipped  the cursor: it needs python3-cairo and python3-pillow. Install them and run this again.")
    if (HOME / ".local/lib/cu29/niri").exists():      # built with niri/patch/build.sh
        b.put(HOME / ".config/systemd/user/niri.service.d/cu29.conf", text("[Service]\nExecStart=\nExecStart=%h/.local/lib/cu29/start-niri\n"))

    place(waiting, b)
    apps(o, b)
    if o.zsh:
        b.put(HOME / ".zshrc", copy(HERE / "zsh/zshrc"), yours=True)
    if o.touchpad:
        b.put(HOME / ".config/libinput/plugins/edge-drag.lua", link(APP / "touchpad/edge-drag.lua"))
    changes = {k: True for k in ("prayers", "slack") if getattr(o, k)}
    if o.city is not None:
        changes["city"] = o.city.strip()
    if o.icons:
        changes["icons"] = o.icons
    services = []
    if o.sound:
        filled = (HERE / "sound/cu29-sound.conf.in").read_text().replace("@SPEAKER@", speakers).replace("@MIC@", mic)
        if not o.dry_run:
            CONFIG.mkdir(parents=True, exist_ok=True)
            (CONFIG / "sound.conf").write_text(filled)
        changes.update(speakers=speakers, headphones=headphones or "")
        services.append("cu29-sound.service")
    if o.warm:
        services.append("cu29-warm.service")
    choices(changes, o.dry_run)
    for s in services:
        b.put(HOME / ".config/systemd/user" / s, copy(HERE / s.split("-")[1].split(".")[0] / s))
    if o.dry_run:
        return

    for key, value in look.items():
        old = tell("gsettings", "get", LOOK, key)
        if old is not None:
            b.d["look"].setdefault(key, old)
            b.save()
            tell("gsettings", "set", LOOK, key, value)
    tell("systemctl", "--user", "daemon-reload")
    for s in services:
        if s not in b.d["services"]:
            b.d["services"].append(s)
            b.save()
        if tell("systemctl", "--user", "enable", s) is None:
            print(f"  ! could not turn on {s}. After login: systemctl --user enable --now {s}")

    if shutil.which("niri") and tell("niri", "validate", "-c", str(HOME / ".config/niri/config.kdl")) is None:
        print("  ! niri does not accept ~/.config/niri/config.kdl. See: niri validate")
    lacking = [p for c, p in USEFUL.items() if not shutil.which(c)]
    if lacking:
        print("\nSome keys and panels need more. On Fedora: sudo dnf install " + " ".join(lacking))
    print("\nDone. Log out, and choose niri on the login screen.\nTo go back: ./install.py --undo")


# --------------------------------------------------------------------- undo
def undo(o):
    if not NOTE.exists():
        sys.exit("cu29 is not installed for this user.")
    b = Book(o.dry_run)
    kept = STATE / ("kept-" + datetime.datetime.now().strftime("%Y%m%d-%H%M%S"))

    def keep(path):
        """Your own changes are moved aside, not thrown away."""
        to = kept / path.relative_to(HOME)
        print(f"  keep     {short(path)} -> {short(to)}")
        if not o.dry_run:
            to.parent.mkdir(parents=True, exist_ok=True)
            os.rename(path, to)

    print("Taking cu29 out" + (" (dry run, nothing changes)" if o.dry_run else ""))
    if runs("rustyfiles") and any("rustyfiles" in n["path"] for n in b.d.get("settings", [])):
        sys.exit("RustyFiles is open and would write its old settings again. Close it first. Nothing was changed.")
    if not o.dry_run:
        for s in b.d["services"]:
            tell("systemctl", "--user", "disable", "--now", s)
        tell("systemctl", "--user", "disable", "--now", "cu29-louder.service")     # turned on in the sound panel, not here
        for key, old in b.d["look"].items():
            tell("gsettings", "set", LOOK, key, old)
    for note in reversed(list(b.d.get("settings", []))):
        settings_back(note, o.dry_run)
        if not o.dry_run:
            b.d["settings"].remove(note)
            b.save()
    for item in reversed(list(b.d["items"])):
        path, backup = Path(item["path"]), Path(item["backup"]) if item["backup"] else None
        if backup and not there(backup):        # broke off before the old one was moved: it is still in its place
            pass
        else:
            if there(path):
                if item["was"] is not None and digest(path) != item["was"]:
                    keep(path)
                else:
                    print(f"  remove   {short(path)}")
                    if not o.dry_run:
                        remove(path)
            if backup:
                print(f"  restore  {short(path)}")
                if not o.dry_run:
                    path.parent.mkdir(parents=True, exist_ok=True)
                    os.rename(backup, path)
        if not o.dry_run:
            b.d["items"].remove(item)
            b.save()
    if CONFIG.exists():
        keep(CONFIG)
    unpacked = HOME / ".cache/cu29"         # copies of the apps, made again when needed
    if unpacked.exists() and not o.dry_run and not runs("rustyfiles") and not runs("rscode"):
        remove(unpacked)
    if o.dry_run:
        return
    tell("systemctl", "--user", "daemon-reload")
    for f in sorted(b.d["folders"], key=len, reverse=True):
        try:
            Path(f).rmdir()         # only when empty
        except OSError:
            pass
    NOTE.unlink()
    for f, _, _ in os.walk(STATE / "backup", topdown=False):
        try:
            os.rmdir(f)
        except OSError:
            pass
    print("\nDone. Log out and in again." + (f"\nYour own settings are in {short(kept)}." if kept.exists() else ""))


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter, usage="./install.py [options]")
    for name in ("undo", "dry-run", "prayers", "slack", "sound", "zsh", "touchpad", "warm", "whatsapp", "rustyfiles", "rscode", "default-apps", "no-apps"):
        p.add_argument("--" + name, action="store_true", help=argparse.SUPPRESS)
    p.add_argument("--city", metavar="NAME", help="the city for the weather and prayers")
    p.add_argument("--icons", choices=("cu29", "copper", "color"), help="the apps' icons: drawn for cu29, or your apps' own")
    p.add_argument("--speakers", metavar="NAME", help="with --sound: the speakers, when they are not found by themselves")
    p.add_argument("--mic", metavar="NAME", help="with --sound: the microphone, likewise")
    p.add_argument("--force", action="store_true", help="go on without niri or Quickshell")
    o = p.parse_args()
    if os.geteuid() == 0:
        sys.exit("Run this as yourself, without sudo.")
    undo(o) if o.undo else install(o)
