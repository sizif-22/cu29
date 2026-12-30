#!/usr/bin/env python3
"""Installs cu29 for your user, and takes it out again. Never needs a password.

  ./install.py                  the desktop: bar, dock, panels, window settings, terminal, themes, icons, cursor
  ./install.py --dry-run        only say what would happen
  ./install.py --undo           put everything back as it was

Also, each only when you ask for it:
  --prayers     prayer times in the clock panel and the bar
  --city NAME   the city for the weather and prayers. Without it: the city of your time zone
  --slack       active or away from Slack's menu in the dock
  --sound       the filters "Clear microphone" and "Fuller speakers" (laptops with their own speakers)
  --zsh         the terminal's shell settings and prompt, as ~/.zshrc
  --touchpad    a drag goes on when the finger reaches the edge of the touchpad
  --warm        loads everyday apps into memory after login, for a slow disk

What was there before is moved to ~/.local/state/cu29/backup, never deleted. Run it again to update:
settings that you changed yourself are left alone.
"""
import argparse, datetime, hashlib, json, os, shutil, subprocess, sys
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
        now = {"city": "", "prayers": False, "slack": False}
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

    if o.zsh:
        b.put(HOME / ".zshrc", copy(HERE / "zsh/zshrc"), yours=True)
    if o.touchpad:
        b.put(HOME / ".config/libinput/plugins/edge-drag.lua", link(APP / "touchpad/edge-drag.lua"))
    changes = {k: True for k in ("prayers", "slack") if getattr(o, k)}
    if o.city is not None:
        changes["city"] = o.city.strip()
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
    if not o.dry_run:
        for s in b.d["services"]:
            tell("systemctl", "--user", "disable", "--now", s)
        for key, old in b.d["look"].items():
            tell("gsettings", "set", LOOK, key, old)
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
    for name in ("undo", "dry-run", "prayers", "slack", "sound", "zsh", "touchpad", "warm"):
        p.add_argument("--" + name, action="store_true", help=argparse.SUPPRESS)
    p.add_argument("--city", metavar="NAME", help="the city for the weather and prayers")
    p.add_argument("--speakers", metavar="NAME", help="with --sound: the speakers, when they are not found by themselves")
    p.add_argument("--mic", metavar="NAME", help="with --sound: the microphone, likewise")
    p.add_argument("--force", action="store_true", help="go on without niri or Quickshell")
    o = p.parse_args()
    if os.geteuid() == 0:
        sys.exit("Run this as yourself, without sudo.")
    undo(o) if o.undo else install(o)
