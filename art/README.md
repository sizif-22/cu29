Original wallpaper. Needs numpy, pycairo and Pillow.

    python astronaut.py shape.npz 2                                   # 3D shape, 2 samples per pixel
    python ink_palette.py shape.npz wall.png palettes/pal_copper.json # shading, outlines and light

`../shell/wallpaper/astronaut.png` is the finished picture in Copper, moved down 24 px so the light clears the bar.
The others are in `palettes/`: crimson, ice, olive and silver. To use one, copy it over that file in `~/.local/share/cu29/shell/wallpaper` and press Super + Shift + B. `ink.py` draws the earlier blue one.
