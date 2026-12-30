#!/usr/bin/env python3
"""type.py TEXT [PID]: puts TEXT into the window in front, which belongs to process PID.

It makes a second keyboard whose keys are exactly the characters of TEXT (Wayland's virtual-keyboard protocol).
Apps built on Chromium (Claude, Slack, Discord) ignore most emoji from a keyboard. There it pastes the text and then
puts back what was in the clipboard.
"""
import array, os, select, socket, struct, sys, tempfile, time

KEYS = [*range(16, 26), *range(30, 39), *range(44, 51)]     # letter keys, so every app takes them as typing


def keymap(chars):
    codes = "".join(f"<K{i}> = {KEYS[i] + 8};\n" for i in range(len(chars)))
    signs = "".join(f"key <K{i}> {{[U{ord(c):04X}]}};\n" for i, c in enumerate(chars))
    return ('xkb_keymap {\nxkb_keycodes "emoji" {\nminimum = 8;\nmaximum = 255;\n' + codes + "};\n"
            'xkb_types "emoji" { include "complete" };\nxkb_compatibility "emoji" { include "complete" };\n'
            'xkb_symbols "emoji" {\n' + signs + "};\n};\n").encode() + b"\0"


class Wayland:
    def __init__(self):
        name = os.environ.get("WAYLAND_DISPLAY", "wayland-0")
        self.s = socket.socket(socket.AF_UNIX)
        self.s.connect(name if name.startswith("/") else os.path.join(os.environ["XDG_RUNTIME_DIR"], name))
        self.s.settimeout(3)
        self.buf, self.last, self.fds, self.on = b"", 1, [], {}     # on: object -> what to do with its events

    def new(self):
        self.last += 1
        return self.last

    def send(self, who, what, body=b"", fd=None):
        data = struct.pack("<II", who, ((8 + len(body)) << 16) | what) + body
        self.s.sendmsg([data], [(socket.SOL_SOCKET, socket.SCM_RIGHTS, array.array("i", [fd]))] if fd is not None else [])

    def read(self):
        more, fds, _, _ = socket.recv_fds(self.s, 65536, 16)
        if not more:
            sys.exit("connection closed")
        self.buf += more
        self.fds += fds

    def sync(self, wait=None):
        """Waits until everything sent so far is done. Returns the announced interfaces. With wait: until it is true."""
        done, seen = 0 if wait else self.new(), {}
        if not wait:
            self.send(1, 0, struct.pack("<I", done))
        while True:
            while len(self.buf) >= 8 and len(self.buf) >= struct.unpack("<I", self.buf[4:8])[0] >> 16:
                who, w = struct.unpack("<II", self.buf[:8])
                body, self.buf = self.buf[8:w >> 16], self.buf[w >> 16:]
                if who == done and not wait:
                    return seen
                if who == 1 and w & 0xFFFF == 0:
                    sys.exit("refused: " + body[12:].decode(errors="replace").strip("\0"))
                if who == 2 and w & 0xFFFF == 0:
                    n, size = struct.unpack("<II", body[:8])
                    seen[body[8:8 + size - 1].decode()] = n
                if who in self.on:
                    self.on[who](w & 0xFFFF, body)
            if wait:
                left = wait()
                if left <= 0:
                    return seen
                if select.select([self.s], [], [], left)[0]:
                    self.read()
            else:
                self.read()


def word(text):
    raw = text.encode() + b"\0"
    return struct.pack("<I", len(raw)) + raw + b"\0" * (-len(raw) % 4)


def said(body):
    return body[4:4 + struct.unpack("<I", body[:4])[0] - 1].decode(errors="replace")


def chromium(pid):
    try:
        home = os.path.dirname(os.readlink(f"/proc/{pid}/exe"))
        return any(os.path.exists(root + home + "/chrome_100_percent.pak") for root in ("", f"/proc/{pid}/root"))
    except OSError:
        return False


class Clipboard:
    LIMIT = 60_000_000

    def __init__(self, way, bind, seat):
        self.way, self.offers, self.now, self.served, self.gone = way, {}, 0, 0, False
        self.maker = bind("zwlr_data_control_manager_v1")
        self.device = way.new()
        way.on[self.device] = self.event
        way.send(self.maker, 1, struct.pack("<II", self.device, seat))
        way.sync()

    def event(self, what, body):
        if what in (0, 1):
            it = struct.unpack("<I", body[:4])[0]
            if what == 1:
                self.now = it
            else:
                kinds = self.offers[it] = []
                self.way.on[it] = lambda what, body: kinds.append(said(body))

    def keep(self):
        """Everything in the clipboard now, in all its forms. Of several picture forms only one, they are the same picture."""
        kinds, out, size, end = list(dict.fromkeys(self.offers.get(self.now, []))), {}, 0, time.monotonic() + 1.5
        pictures = [k for k in kinds if k.startswith("image/")]
        skip = set(pictures) - {"image/png" if "image/png" in pictures else pictures[0]} if pictures else set()
        for kind in kinds:
            if kind in skip:
                continue
            r, w = os.pipe()
            self.way.send(self.now, 0, word(kind), w)
            os.close(w)
            data = b""
            while size + len(data) < self.LIMIT and select.select([r], [], [], max(0, end - time.monotonic()))[0]:
                more = os.read(r, 1 << 20)
                if not more:
                    out[kind] = data
                    break
                data += more
            os.close(r)
            size += len(data)
        return out

    def put(self, what):
        """Offers what: a dict of form -> bytes."""
        self.gone = False
        if not what:
            self.way.send(self.device, 0, struct.pack("<I", 0))
            return self.way.sync()
        source = self.way.new()

        def event(op, body):
            if op == 1:
                self.gone = self.source == source
                return
            fd = self.way.fds.pop(0)
            if os.fork() == 0:          # a slow reader must not hold up the rest
                try:
                    with open(fd, "wb") as f:
                        f.write(what.get(said(body), b""))
                finally:
                    os._exit(0)
            os.close(fd)
            self.served = time.monotonic()
        self.source = source
        self.way.on[source] = event
        self.way.send(self.maker, 0, struct.pack("<I", source))
        for kind in what:
            self.way.send(source, 0, word(kind))
        self.way.send(self.device, 0, struct.pack("<I", source))
        self.way.sync()


PLAIN = b"""xkb_keymap { xkb_keycodes { include "evdev" }; xkb_types { include "complete" }; xkb_compatibility { include "complete" };
xkb_symbols { include "pc+us+inet(evdev)" }; };\0"""


def paste(way, bind, seat, press, text):
    board = Clipboard(way, bind, seat)
    before = board.keep()
    board.put({k: text.encode() for k in ("text/plain;charset=utf-8", "text/plain", "UTF8_STRING")})
    press()
    start = time.monotonic()
    # Until the app has read it, and a moment more for a second look. At most a second.
    way.sync(lambda: 0 if board.gone else (board.served + 0.12 if board.served else start + 1) - time.monotonic())
    if board.gone:                      # something else was copied meanwhile: leave it
        return
    board.put(before)
    if before and os.fork() == 0:       # stays behind to hand it out, until something else is copied
        os.setsid()
        null = os.open(os.devnull, os.O_RDWR)
        for fd in range(3):
            os.dup2(null, fd)
        import signal
        signal.signal(signal.SIGCHLD, signal.SIG_IGN)
        way.sync(lambda: 0 if board.gone else 3600)
        os._exit(0)


def main(text, pid=0):
    way = Wayland()
    registry = way.new()
    way.send(1, 1, struct.pack("<I", registry))
    names = way.sync()

    def bind(interface):
        me, raw = way.new(), interface.encode() + b"\0"
        way.send(registry, 0, struct.pack("<II", names[interface], len(raw)) + raw + b"\0" * (-len(raw) % 4) + struct.pack("<II", 1, me))
        return me

    seat, maker = bind("wl_seat"), bind("zwp_virtual_keyboard_manager_v1")
    board = way.new()
    way.send(maker, 0, struct.pack("<II", seat, board))
    now = lambda: int(time.monotonic() * 1000) & 0xFFFFFFFF

    def layout(data):
        with tempfile.TemporaryFile() as f:
            f.write(data)
            f.flush()
            way.send(board, 0, struct.pack("<II", 1, len(data)), f.fileno())
            way.sync()

    if pid and any(ord(c) > 0xFFFF for c in text) and chromium(pid):
        def press():                    # Ctrl + V
            layout(PLAIN)
            for key, down, held in ((29, 1, 4), (47, 1, 4), (47, 0, 4), (29, 0, 0)):
                way.send(board, 1, struct.pack("<III", now(), key, down))
                way.send(board, 2, struct.pack("<IIII", held, 0, 0, 0))
                way.sync()
                time.sleep(0.004)
        paste(way, bind, seat, press, text)
        os._exit(0)
    text = text[:len(KEYS)]
    chars = list(dict.fromkeys(text))
    layout(keymap(chars))
    way.send(board, 2, struct.pack("<IIII", 0, 0, 0, 0))
    for c in text:
        for down in (1, 0):
            way.send(board, 1, struct.pack("<III", now(), KEYS[chars.index(c)], down))
            way.sync()
            time.sleep(0.002)
    way.send(board, 3)
    way.sync()


if __name__ == "__main__":
    main(sys.argv[1], *map(int, sys.argv[2:3]))
