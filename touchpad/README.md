# Dragging past the edge of the touchpad

`edge-drag.lua` is a plugin for libinput. While something is dragged (button held, or tap and drag) and the finger reaches the
edge of the touchpad, the pointer goes on in that direction, faster the nearer the finger is to the end.

- niri loads it at login from `~/.config/libinput/plugins/edge-drag.lua`, a link to this file (`install.py --touchpad`). Remove the link to turn it off.
- `EDGE`, `SLOW` and `FAST` at the top set the width of the edge and the speed. A change counts from the next login.
- `test/pad.c` runs the real libinput with a pretend finger:
  `gcc -rdynamic -o pad pad.c -linput -lm` in a container with libinput-devel, then `./pad ~/.config/libinput/plugins`.
  `LIVE=1` lets the resting finger report all the time.
