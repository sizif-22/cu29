#!/usr/bin/env python3
"""Makes apps open faster from the hard disk.

warm.py read    after login: reads the files your apps use into memory, at the lowest disk priority
warm.py learn   notes which program files the running apps use, for the next login
warm.py run     read, then learn every 20 minutes

The list is ~/.local/state/cu29-warm.json: file -> the day it was last in use. It holds program
files only, never documents. Files not used for 30 days drop out, and the total stays under LIMIT.
"""
import glob, json, os, pathlib, re, subprocess, sys, time

LIMIT = 1_300_000_000
LIST = pathlib.Path(os.environ.get("CU29_WARM_LIST", pathlib.Path.home() / ".local/state/cu29-warm.json"))
KEEP_FREE = 2_500_000_000       # stop reading when less memory than this is available
ROOTS = ("/usr/", "/opt/", "/var/lib/flatpak/", str(pathlib.Path.home() / ".local/share/rustyard/apps/"), str(pathlib.Path.home() / ".cache/cu29/unpacked/"),
         str(pathlib.Path.home() / ".local/share/flatpak/"), str(pathlib.Path.home() / ".local/bin/"))
SKIP = re.compile(r"/(podman|gcc|libexec/gcc|rustc|cc1|locale/locale-archive)")   # the last one is huge and hardly read


# Read by nearly every app at start, but not kept open, so learning from running apps misses them.
ALWAYS = ["/usr/lib64/libvulkan_*.so", "/usr/share/vulkan/**/*.json", "/etc/fonts/**/*.conf", "/var/cache/fontconfig/*", "~/.cache/fontconfig/*",
          "~/.local/share/fonts/**/*", "/usr/share/fonts/**/*"]


def load():
    try:
        return json.loads(LIST.read_text())
    except (OSError, ValueError):
        return {}


def available():
    for line in open("/proc/meminfo"):
        if line.startswith("MemAvailable"):
            return int(line.split()[1]) * 1024
    return 0


def in_use():
    """Program files mapped by this user's processes, as paths on the real disk."""
    found = set()
    for p in pathlib.Path("/proc").iterdir():
        if not p.name.isdigit():
            continue
        try:
            if p.stat().st_uid != os.getuid():
                continue
            maps = {l.split(None, 5)[5].strip() for l in open(p / "maps") if l.count("/") and len(l.split(None, 5)) == 6}
            env = dict(x.split("=", 1) for x in (p / "environ").read_text(errors="replace").split("\0") if "=" in x)
        except (OSError, ValueError):
            continue
        app = runtime = None
        try:                    # a flatpak app sees its own /app and /usr
            info = (p / "root/.flatpak-info").read_text()
            app = re.search(r"^app-path=(.+)$", info, re.M)
            runtime = re.search(r"^runtime-path=(.+)$", info, re.M)
        except OSError:
            pass
        if env.get("APPIMAGE"):  # an AppImage is one file
            found.add(env["APPIMAGE"])
        for m in maps:
            if app and m.startswith("/app/"):
                m = app[1] + m[4:]
            elif runtime and m.startswith("/usr/"):
                m = runtime[1] + m[4:]
            if m.startswith(ROOTS) and not SKIP.search(m) and os.path.isfile(m):
                found.add(m)
    return found


def learn():
    today = int(time.time() // 86400)
    files = {f: d for f, d in load().items() if today - d <= 30 and os.path.isfile(f)}
    files.update((f, today) for f in in_use())
    total, kept = 0, {}
    for f, d in sorted(files.items(), key=lambda x: (-x[1], os.path.getsize(x[0]))):
        total += os.path.getsize(f)
        if total > LIMIT:
            break
        kept[f] = d
    LIST.parent.mkdir(parents=True, exist_ok=True)
    tmp = LIST.with_suffix(".new")
    tmp.write_text(json.dumps(kept, indent=0))
    tmp.replace(LIST)
    return len(kept), min(total, LIMIT)


def read():
    size = 0
    always = [f for pattern in ALWAYS for f in glob.glob(os.path.expanduser(pattern), recursive=True) if os.path.isfile(f) and os.path.getsize(f) < 40_000_000]
    for f in dict.fromkeys(always + list(load())):
        if available() < KEEP_FREE:
            break
        try:
            with open(f, "rb", buffering=0) as h:
                while chunk := h.read(1 << 20):
                    size += len(chunk)
        except OSError:
            pass
    return size


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "run"
    if what in ("read", "run"):
        t = time.time()
        print(f"read {read() / 1e6:.0f} MB in {time.time() - t:.1f} s", flush=True)
    if what == "learn":
        print("%d files, %.0f MB" % ((r := learn())[0], r[1] / 1e6))
    while what == "run":
        time.sleep(1200)
        learn()
