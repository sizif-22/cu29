#!/usr/bin/env python3
"""The laptop's screen and a second one, through niri. Prints what is connected as one JSON object.
  screens.py                            look
  screens.py first|second|mirror        one screen, or both: mirror keeps the second out of the pointer's way (shell/Mirror.qml fills it)
  screens.py extend right|left|above [SCALE]"""
import json, subprocess, sys, time

FAR = 30000     # a gap the pointer cannot cross


def niri(*a):
    return subprocess.run(["niri", "msg", *a], capture_output=True, text=True, timeout=5)


def look():
    out = []
    for o in json.loads(niri("-j", "outputs").stdout or "{}").values():
        mode = o["modes"][o["current_mode"]] if o.get("current_mode") is not None and o.get("modes") else None
        size = o.get("logical")
        make, model = (o.get("make") or "").strip(), (o.get("model") or "").strip()
        out.append({"id": o["name"], "own": o["name"].startswith(("eDP", "LVDS", "DSI")), "on": size is not None,
                    "name": model if model and not model.startswith("0x") else make or o["name"], "key": " ".join([make, model, o.get("serial") or ""]).strip(),
                    "mode": f"{mode['width']} × {mode['height']}" if mode else "", "x": size["x"] if size else 0, "y": size["y"] if size else 0,
                    "w": size["width"] if size else 0, "h": size["height"] if size else 0, "scale": size["scale"] if size else 1})
    return sorted(out, key=lambda o: (not o["own"], o["id"]))


def pair():
    all_ = look()
    return next((o for o in all_ if o["own"]), None), next((o for o in all_ if not o["own"]), None)


def turn_on(*screens):
    for o in screens:
        if not o["on"]:
            niri("output", o["id"], "on")
    for _ in range(20):         # until they really are
        own, other = pair()
        if all(x and x["on"] for x in (own, other) if x and x["id"] in [o["id"] for o in screens]):
            break
        time.sleep(0.1)


def apply(way, side="right", scale=None):
    own, other = pair()
    if own and (way == "first" or not other):
        turn_on(own)            # first on, then off: never both dark
        if other:
            niri("output", other["id"], "off")
    elif way == "second":
        turn_on(other)
        if own and next(o for o in look() if o["id"] == other["id"])["on"]:
            niri("output", own["id"], "off")
    elif own:
        turn_on(own, other)
        if way == "extend" and scale:
            niri("output", other["id"], "scale", str(scale))
            time.sleep(0.2)
        own, other = pair()
        x, y = {"right": (own["w"], 0), "left": (-other["w"], 0), "above": (0, -other["h"])}[side] if way == "extend" else (FAR, 0)
        niri("output", own["id"], "position", "set", "0", "0")
        niri("output", other["id"], "position", "set", "--", str(x), str(y))


if __name__ == "__main__":
    if len(sys.argv) > 1:
        apply(*sys.argv[1:4])
        time.sleep(0.15)
    print(json.dumps(look()))
