"""Bake the ten tintable TenUI status-bar surfaces. Requires NumPy and Pillow."""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "TenUI" / "Media" / "BarFX"
y, x = np.mgrid[0:64, 0:512]
x = (x + .5) / 64
y = (y + .5) / 64
tau = 2 * np.pi


def line(distance, width):
    return np.exp(-(distance / width) ** 2)


def band(center, width=.045):
    return line(y - center, width)


def wave(period, offset=0):
    return np.sin(tau * x / period + offset)


def facet(period, skew, width):
    phase = x / period + skew * y
    return line((phase + .5) % 1 - .5, width)


def surface(name):
    # The center carries the fill color. High-frequency detail sits away from the value text.
    grain = .015 * wave(.63, 5*y) + .013 * wave(2.17, -8*y)
    base = .56 + .19 * (1-y) + .14 * band(.20, .24) + grain
    if name == "void":
        lens = np.sqrt(((x % 1.85 - .93) * .93)**2 + ((y - .5) * 1.5)**2)
        pattern = .32*line(lens-.49, .055) - .22*line(lens, .34) + .11*band(.45+.19*wave(1.85),.075)
        tint = (.91, .84, 1)
    elif name == "shadow":
        pattern = .19*band(.28+.19*wave(3.4), .12) - .21*band(.57+.17*wave(2.2), .14) + .13*band(.72+.11*wave(2.2), .045)
        tint = (.90, .85, 1)
    elif name == "fire":
        tongue = .23*wave(1.12, 1.8*y) + .13*wave(.61, 3*y)
        pattern = .27*band(.58+tongue, .10) + .15*band(.65+tongue, .22) - .15*band(.35+tongue, .10)
        tint = (1, .85, .73)
    elif name == "ice":
        pattern = .17*facet(1.37, .55, .032) + .23*facet(1.37,-.71,.06) - .16*((x/1.37+.55*y)%1)
        tint = (.79, .93, 1)
    elif name == "frost":
        phase = x % 1.45 - .725
        branch = np.abs(phase) + .64 * y
        pattern = .21*line(phase+.18*(y-.5),.036) + .23*line(branch%.30-.15,.037)*line(phase,.42)
        tint = (.85, .98, 1)
    elif name == "light":
        phase = np.abs(x%1.65-.825)
        pattern = .28*line(phase+.66*np.abs(y-.5)-.41,.044) + .13*band(.19,.045) + .12*band(.81,.045)
        tint = (1, .95, .77)
    elif name == "nature":
        stem = .51+.10*wave(2.8)
        leaf = np.sin(np.pi*(x%.83)/.83)**1.6
        side = np.where((np.floor(x/.83).astype(int)%2)==0, 1, -1)
        pattern = .20*band(stem,.035) + .23*band(stem+side*.27*leaf,.048) + .12*band(stem+side*.12*leaf,.058)
        tint = (.86, 1, .79)
    elif name == "unholy":
        cell = np.sqrt(((x%.83-.415)*2.1)**2 + ((y-.51-.12*wave(2.49))*1.8)**2)
        pattern = .25*line(cell-.53,.10) - .19*line(cell,.34) + .09*facet(1.66,.35,.09)
        tint = (.91, 1, .72)
    elif name == "chaos":
        fault = .23+.48*np.abs((x/1.2)%1*2-1) + .05*wave(.4)
        pattern = .35*band(fault,.058) - .20*band(fault+.09,.077) + .13*facet(1.2,.63,.07)
        tint = (.86, 1, .83)
    else:  # cosmic: a starfield joined by two faint orbital arcs
        pattern = .14*band(.48+.28*wave(3.75),.038)+.10*band(.52+.21*wave(2.7),.05)
        rng = np.random.default_rng(31)
        for cx,cy in zip(rng.uniform(0,8,24),rng.uniform(.12,.88,24)):
            dx,dy=x-cx,y-cy
            pattern += .42*line(dx,.033)*line(dy,.12)+.31*line(dx,.10)*line(dy,.035)
        tint = (.84, .91, 1)
    # Fine engraving follows each motif. Vary its strength along the strip to keep
    # the short-height version readable without a row of identical bright glyphs.
    accent = .75 + .17*wave(3.7) + .08*wave(1.53, 1)
    if name == "fire":
        pattern += .12*band(.43+.21*wave(.73, 2*y)+.09*wave(.32),.036)
    elif name == "chaos":
        pattern += .18*facet(1.23,.91,.042)*line(y-fault,.26)
    elif name == "nature":
        pattern += .12*facet(.23,side*.68,.05)*line(y-stem-side*.14*leaf,.1)
    elif name == "ice":
        pattern += .11*facet(2.21,-1.20,.045)*(.5+.5*wave(1.7))
    elif name == "void":
        pattern += .16*band(.5+.22*wave(1.85,.6),.032)
    elif name == "unholy":
        pattern += .16*line(cell-.28,.067)*(.5+.5*wave(2))
    elif name == "light":
        pattern += .14*line(phase+.66*np.abs(y-.5)-.28,.034)
    fill = base + accent*pattern + .13*band(.035,.026) - .21*band(.978,.045)
    return Image.fromarray(np.uint8(np.clip(fill[...,None]*tint,0,1)*255)).convert("RGBA")


if __name__ == "__main__":
    for theme in ("void","shadow","fire","ice","light","nature","unholy","frost","chaos","cosmic"):
        surface(theme).save(OUT / (theme+".tga"))
