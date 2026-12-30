#!/usr/bin/env python3
"""Draws the sounds of the island: soft bell notes, made here from plain sines."""
import math, os, struct, wave
RATE = 48000
OUT = os.environ.get("OUT") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "../shell/sounds")


def bell(freq, at, length, loud):
    """A rounded start, a few quiet overtones that fade sooner than the note."""
    for i in range(int(length * RATE)):
        t = i / RATE
        v = sum(a * math.sin(2 * math.pi * freq * k * t) * math.exp(-t * d) for k, a, d in ((1, 1, 7), (2, .22, 12), (3.01, .07, 20)))
        yield int(at * RATE) + i, loud * v * min(1, t / .006) * min(1, (length - t) / .05)


def save(name, notes, peak):
    n = max(int((at + length) * RATE) for _, at, length, _ in notes) + RATE // 50
    s = [0.0] * n
    for note in notes:
        for i, v in bell(*note):
            s[i] += v
    top = max(map(abs, s))
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(v / top * peak * 32767)) for v in s))


os.makedirs(OUT, exist_ok=True)
save("message", [(659.26, 0, .55, .8), (987.77, .09, .75, 1)], .20)                        # E, B: a short rise
save("prayer", [(392.0, 0, 1.0, .9), (523.25, .22, 1.1, .9), (587.33, .44, 1.5, 1)], .22)  # G, C, D: slower and lower
save("plug", [(523.25, 0, .4, .8), (783.99, .1, .4, .9), (1046.5, .2, .9, 1)], .20)          # C, G, C: up, power comes in
save("unplug", [(783.99, 0, .4, .9), (523.25, .13, .8, 1)], .18)                           # G, C: down, shorter
save("low", [(440.0, 0, .45, 1), (349.23, .2, .5, 1), (440.0, .75, .45, 1), (349.23, .95, .9, 1)], .22)  # A, F, twice
