#!/usr/bin/env python3
"""Draws images/window_skins/regal.png (needs Pillow): python3 tools/make_regal_skin.py

Same layout as the RPG Maker style skin walnut.png (192 x 96): a background tile on the left (96 x 96, not used by the game),
the window frame on the right (96 x 96, 9-slice, corners 32 px). Under it a second, smaller frame for buttons and small panels
(48 x 48 at x 96, y 96, corners 10 px). Every pixel of a frame that is transparent becomes the fill colour in the game
(ui_themes.gd), so the frames must be closed: the outer line has no gaps.
Each frame is drawn for its top-left corner only and mirrored."""
from PIL import Image
import os

OUT = (34, 20, 8, 255)
G0 = (92, 62, 14, 255)
G1 = (140, 98, 28, 255)
G2 = (201, 151, 52, 255)
G3 = (240, 205, 110, 255)
G4 = (255, 244, 196, 255)
RUBY_D = (88, 6, 24, 255)
RUBY = (168, 18, 42, 255)
RUBY_L = (238, 96, 110, 255)
T = (0, 0, 0, 0)


def mirror(q):
    n = q.size[0]
    full = Image.new("RGBA", (n * 2, n * 2), T)
    full.paste(q, (0, 0))
    full.paste(q.transpose(Image.FLIP_LEFT_RIGHT), (n, 0))
    full.paste(q.transpose(Image.FLIP_TOP_BOTTOM), (0, n))
    full.paste(q.transpose(Image.ROTATE_180), (n, n))
    return full


def diamond(q, cx, cy, layers):
    """layers: list of (radius, colour), biggest first."""
    for r, c in layers:
        for y in range(cy - r, cy + r + 1):
            for x in range(cx - r, cx + r + 1):
                if abs(x - cx) + abs(y - cy) <= r:
                    q.putpixel((x, y), c)


def window_frame():
    n = 48
    q = Image.new("RGBA", (n, n), T)
    band = [OUT, G1, G3, G4, G2, G1, OUT]
    for y in range(n):
        for x in range(n):
            m = min(x, y)
            if m < len(band):
                q.putpixel((x, y), band[m])
            elif m == 8:
                q.putpixel((x, y), G1)
    # inset line and its shade, running out from the corner
    for i in range(11, 29):
        for (x, y) in ((i, 11), (11, i)):
            q.putpixel((x, y), G2)
        for (x, y) in ((i, 12), (12, i)):
            q.putpixel((x, y), G0)
    for (x, y) in ((29, 11), (11, 29), (30, 11), (11, 30)):
        q.putpixel((x, y), G3)
    # scroll curls: a ring with a gap, a pearl in it, and a stem to the jewel (drawn once, copied across the diagonal)
    curl = Image.new("RGBA", (n, n), T)
    cx, cy = 26, 16
    ring = [(-3, 0), (-3, -1), (-2, -2), (-1, -3), (0, -3), (1, -3), (2, -2), (3, -1), (3, 0), (3, 1), (2, 2), (1, 3), (0, 3)]
    for dx, dy in ring:
        curl.putpixel((cx + dx, cy + dy), G2)
    curl.putpixel((cx, cy), G4)
    curl.putpixel((cx + 1, cy), G3)
    curl.putpixel((cx, cy - 1), G3)
    for x in range(22, cx - 3):
        curl.putpixel((x, cy), G2)
        curl.putpixel((x, cy + 1), G1)
    for y in range(n):
        for x in range(n):
            c = curl.getpixel((x, y))
            if c[3]:
                q.putpixel((x, y), c)
                q.putpixel((y, x), c)
    # the jewel: gold setting, ruby, a glint
    diamond(q, 15, 15, [(7, OUT), (6, G1), (5, G2), (4, G3), (3, RUBY_D), (2, RUBY), (1, RUBY_L)])
    q.putpixel((15, 15), RUBY)
    q.putpixel((14, 14), (255, 200, 205, 255))
    # pearls along the edge strips (the strip is tiled, so these repeat): offsets 10 and 29 of the 40 px strip
    for px in (38,):
        for (x, y) in ((px, 11), (px + 1, 11), (px, 12), (px + 1, 12), (11, px), (12, px), (11, px + 1), (12, px + 1)):
            q.putpixel((x, y), G4 if (x, y) in ((px, 11), (11, px)) else G3)
    return mirror(q)


def button_frame():
    n = 24
    q = Image.new("RGBA", (n, n), T)
    band = [OUT, G1, G3, G2, G1, OUT]
    for y in range(n):
        for x in range(n):
            m = min(x, y)
            if m < len(band):
                q.putpixel((x, y), band[m])
    diamond(q, 6, 6, [(4, OUT), (3, G3), (2, RUBY_D), (1, RUBY)])
    q.putpixel((5, 5), RUBY_L)
    return mirror(q)


def background_tile():
    t = Image.new("RGBA", (96, 96), (62, 12, 22, 255))
    for y in range(96):
        for x in range(96):
            u, v = x % 24, y % 24
            if abs(u - 12) + abs(v - 12) == 9 or (u == 12 and v == 12):
                t.putpixel((x, y), (112, 34, 44, 255))
            elif abs(u - 12) + abs(v - 12) == 10:
                t.putpixel((x, y), (46, 8, 16, 255))
    return t


sheet = Image.new("RGBA", (192, 144), T)
sheet.paste(background_tile(), (0, 0))
sheet.paste(window_frame(), (96, 0))
sheet.paste(button_frame(), (96, 96))
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "images", "window_skins", "regal.png")
sheet.save(path)
print("wrote", os.path.normpath(path))
