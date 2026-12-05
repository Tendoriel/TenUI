"""Bake the tintable TenUI status bars. Requires NumPy and Pillow."""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "TenUI" / "Media" / "BarFX"
# Colors run along the length of the fill. The final color lights the surface.
PALETTES = {
    "void":   ("351858", "7537ba", "424bc4", "c58dff"),
    "shadow": ("292044", "5b2879", "864da6", "bc8bd5"),
    "fire":   ("ab3022", "f36a23", "f0a43d", "ffe39a"),
    "ice":    ("4368ab", "78b9df", "b3dedf", "e9f6ff"),
    "light":  ("bc8050", "e6b878", "f4dfaf", "fff5db"),
    "nature": ("206965", "3e9d71", "a6ca68", "ddf6b0"),
    "unholy": ("573773", "81834d", "bcce65", "d8efa4"),
    "frost":  ("364598", "427fb3", "64d9dd", "d3fbff"),
    "chaos":  ("692f80", "b23377", "ee6839", "ffbf87"),
    "cosmic": ("5938ad", "5963c9", "239ec2", "c7edff"),
}


def smooth(t):
    t = np.clip(t, 0, 1)
    return t*t*(3-2*t)


def mix(a, b, weight):
    return a + (b-a)*weight[..., None]


def surface(name):
    rng = np.random.default_rng(sum(map(ord, name)))
    y, x = np.mgrid[0:64, 0:512]
    x, y = (x+.5)/512, (y+.5)/64

    def noise(u, v):
        grid = rng.uniform(-1, 1, (32, 32))
        ix, iy = np.floor(u).astype(int), np.floor(v).astype(int)
        tx, ty = smooth(u-ix), smooth(v-iy)
        top = (1-tx)*grid[iy%32, ix%32] + tx*grid[iy%32, (ix+1)%32]
        bottom = (1-tx)*grid[(iy+1)%32, ix%32] + tx*grid[(iy+1)%32, (ix+1)%32]
        return (1-ty)*top + ty*bottom

    drift = noise(x*3.6, y*.85)
    flow = y + .34*drift + .20*np.sin(6*x + rng.uniform(0, 6))
    cloud = noise(x*7 + 1.5*drift, flow*2.7)
    mist = noise(x*16, flow*5 + .65*cloud)
    colors = [np.array(list(bytes.fromhex(c)), dtype=float)/255 for c in PALETTES[name]]
    progress = x + .09*drift + .06*(.5-y)
    base = mix(colors[0], colors[1], smooth(progress/.62))
    base = mix(base, colors[2], smooth((progress-.40)/.60))

    def ribbon(center, width):
        return np.exp(-((flow-center)/width)**2)

    if name in ("fire", "chaos"):
        vein = flow + .17*cloud + .045*mist
        light = .42*np.exp(-((vein-.47)/.14)**2) + .26*np.exp(-((vein-.64)/.039)**2)
    elif name == "ice":
        facets = abs(noise(x*4.5 + .75*y, y*1.2))
        light = .32*ribbon(.38, .22) + .21*smooth((facets-.35)/.11)
    elif name in ("cosmic", "void"):
        light = .39*ribbon(.45+.13*cloud, .19) + .18*ribbon(.66+.07*cloud, .056)
    elif name in ("nature", "frost"):
        light = .36*ribbon(.48, .32) + .18*ribbon(.32+.09*cloud, .12)
    elif name == "light":
        light = .45*ribbon(.36, .37) + .16*ribbon(.66, .18)
    else:
        light = .33*ribbon(.46+.17*cloud, .25) + .16*smooth(cloud+.27*mist)

    rgb = mix(base, colors[3], np.clip(light*(.78+.22*cloud), 0, 1))
    # Shallow bevel keeps the fill legible even at a height of ten screen pixels.
    shade = .97 + .085*cloud + .032*mist - .23*y**2 + .06*np.exp(-((y-.18)/.17)**2)
    rgb *= shade[..., None]
    if name in ("fire", "chaos", "cosmic", "void", "frost"):
        for _ in range(65 if name == "cosmic" else 24):
            cx, cy = rng.random(2)
            radius = rng.uniform(.55, 1.6)
            speck = np.exp(-(((x-cx)*512)**2 + ((y-cy)*64)**2)/radius**2)
            rgb = mix(rgb, colors[3], rng.uniform(.4, .95)*speck)
    rgb += rng.normal(0, .0035, x.shape)[..., None]
    return Image.fromarray(np.uint8(np.clip(rgb, 0, 1)*255 + .5)).convert("RGBA")


if __name__ == "__main__":
    for name in PALETTES:
        surface(name).save(OUT / (name+".tga"))
