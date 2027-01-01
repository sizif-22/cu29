#!/usr/bin/env python3
"""Writes cu29-louder.conf, the PipeWire filter behind "Louder sound" in the sound panel.

    make_louder.py > cu29-louder.conf

It sits between the apps and whatever speaker is in use. It measures how loud the sound is, as ears hear it,
lifts quiet sound to TARGET, and never makes anything quieter. A limiter looks ahead for peaks and turns down
just before them, so the lifted sound does not crackle. Everything is made of small filters that come with PipeWire.
"""
RATE = 48000
TARGET = -13.0      # LUFS. Music from streaming apps is about -14, a quiet call or video -30 and less
MOST = 10.0         # the most it lifts: 10 times is 20 dB. More would only bring up hiss
AHEAD = 512         # samples the limiter looks ahead: 11 ms, also how long the sound is delayed

nodes, links = [], []


def node(name, label, config="", kind="builtin", **control):
    parts = [f"type = {kind}", f"name = {name}", f"label = {label}"]
    if config:
        parts.append(f"config = {{ {config} }}")
    if control:
        parts.append("control = { " + ", ".join(f'"{k.replace("_", " ")}" = {v}' for k, v in control.items()) + " }")
    nodes.append("{ " + ", ".join(parts) + " }")


def link(a, b):
    links.append(f'{{ output = "{a}", input = "{b}" }}')


def delay(name, samples):
    # A quarter sample more, so rounding down does not lose one.
    nodes.append(f'{{ type = builtin, name = {name}, label = delay, config = {{ max-delay = {(samples + 2) / RATE:.7f} }}, control = {{ "Delay (s)" = {(samples + 0.25) / RATE:.8f} }} }}')


# How loud it is (the last 3 seconds) and how much to lift it. The low-pass turns the steps of the meter into a curve.
node("ear", "ebur128", kind="ebur128")
node("want", "lufs2gain", kind="ebur128", Target_LUFS=TARGET)
node("step", "linear", Mult=0.0, Add=1.0)
node("lift", "clamp", Min=1.0, Max=MOST)
node("calm", "bq_lowpass", Freq=20.0, Q=0.5)
link("ear:Shortterm LUFS", "want:LUFS")
link("want:Gain", "step:Add")
link("ear:Out FL", "step:In")
link("step:Out", "lift:In")
link("lift:Out", "calm:In")
for side in "LR":
    node(f"up{side}", "mult")
    node(f"abs{side}", "abs")
    link(f"ear:Out F{side}", f"up{side}:In 1")
    link("calm:Out", f"up{side}:In 2")
    link(f"up{side}:Out", f"abs{side}:In")

# The highest peak of the last 4096 samples (85 ms): 8 x 8 x 8 x 8. Holding it that long keeps bass clean.
node("peak0", "max")
link("absL:Out", "peak0:In 1")
link("absR:Out", "peak0:In 2")
for stage in range(4):
    here, there = f"peak{stage}", f"peak{stage + 1}"
    node(there, "max")
    link(f"{here}:Out", f"{there}:In 1")
    for i in range(1, 8):
        delay(f"d{stage}{i}", i * 8 ** stage)
        link(f"{here}:Out", f"d{stage}{i}:In")
        link(f"d{stage}{i}:Out", f"{there}:In {i + 1}")

# How much to turn down for it: top / peak, never up. "top:Mult" is the highest peak that may leave here.
# The shell lowers it when the volume is over 100%, which comes after this filter (see Sound.qml).
# The average of AHEAD samples makes it smooth and is all the way down when the delayed peak arrives.
node("some", "clamp", Min=0.001, Max=1000.0)
node("part", "recip")
node("top", "linear", Mult=0.97, Add=0.0)
node("down", "clamp", Min=0.0, Max=1.0)
node("soft", "convolver", config=f'filename = "/ir:{RATE}' + f",{1 / AHEAD:.9f}" * AHEAD + '"')
for a, b in zip(["peak4", "some", "part", "top", "down"], ["some", "part", "top", "down", "soft"]):
    link(f"{a}:Out", f"{b}:In")
for side in "LR":
    delay(f"late{side}", AHEAD - 1)
    node(f"out{side}", "mult")
    link(f"up{side}:Out", f"late{side}:In")
    link(f"late{side}:Out", f"out{side}:In 1")
    link("soft:Out", f"out{side}:In 2")

pad = "\n" + " " * 20
print(f"""# Louder sound: lifts quiet sound by itself. Made by make_louder.py, where it is explained: change it there.
context.properties = {{ log.level = 2 }}
context.spa-libs = {{ audio.convert.* = audioconvert/libspa-audioconvert, support.* = support/libspa-support }}
context.modules = [
    {{ name = libpipewire-module-rt, args = {{ nice.level = -11 }}, flags = [ ifexists nofail ] }}
    {{ name = libpipewire-module-protocol-native }}
    {{ name = libpipewire-module-client-node }}
    {{ name = libpipewire-module-adapter }}
    {{ name = libpipewire-module-filter-chain
        args = {{
            node.description = "Louder sound"
            media.name = "Louder sound"
            audio.rate = {RATE}
            audio.channels = 2
            audio.position = [ FL FR ]
            filter.graph = {{
                nodes = [{pad}{pad.join(nodes)}
                ]
                links = [{pad}{pad.join(links)}
                ]
                inputs = [ "ear:In FL" "ear:In FR" ]
                outputs = [ "outL:Out" "outR:Out" ]
            }}
            # A smart filter: WirePlumber puts it before the speaker in use, whichever that is, and it is never chosen itself.
            capture.props = {{ node.name = "cu29.louder", media.class = "Audio/Sink", filter.smart = true, filter.smart.name = "cu29.louder", priority.session = 1, priority.driver = 1 }}
            playback.props = {{ node.name = "cu29.louder.out", node.passive = true }}
        }}
    }}
]""")
