#!/usr/bin/env python3
"""Turn RPG Maker MV animation sheets into effect SpriteFrames (scenes/fx/<sheet name>.tres).

    python tools/import_mv_animations.py              asks you everything
    python tools/import_mv_animations.py <folder>     starts with that folder

MV sheets are 192x192 cells, 5 across. Empty cells at the end are left out; empty ones in the middle stay (timing).

Big effects spread one frame over several cells in a row, in reading order:
    2x1 (384x192)  left, right                    1x2 (192x384)  top, bottom
    2x2 (384x384)  top left, top right, bottom left, bottom right
These are spotted by the picture running on across the cell edges, and stitched into one picture per frame (the sheet copied
into the game is rebuilt, 5 frames across). Check the guess the tool shows and type another one if it is wrong. A big effect
that never touches a cell edge cannot be spotted. Sheets whose cells MV moves around freely (its Animations.json) fit no
layout: leave those 1x1.
Open the project in Godot after, so it imports the new pictures.
Needs Pillow: pip install pillow
"""
import shutil
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageFilter
from PIL.PngImagePlugin import PngInfo

ROOT = Path(__file__).resolve().parent.parent
IMAGES = ROOT / "images" / "effect_animations"
FX = ROOT / "scenes" / "fx"
CELL = 192
COLS = 5
LAYOUTS = {"1x1": (1, 1), "2x1": (2, 1), "1x2": (1, 2), "2x2": (2, 2)}     # cells per frame: across x down
MARK = "mv_layout"              # written into a stitched sheet, so it is not stitched a second time


def open_sheet(png):
    """(the sheet as RGBA, its cells' boxes in reading order)."""
    with Image.open(png) as im:
        if MARK in getattr(im, "text", {}):
            raise ValueError(f"already stitched as {im.text[MARK]}: import the original sheet instead")
        w, h = im.size
        if w != CELL * COLS or h % CELL:
            raise ValueError(f"{w}x{h} is not an MV sheet (want {CELL * COLS} wide, rows of {CELL})")
        rgba = im.convert("RGBA")
    return rgba, [(x, y, x + CELL, y + CELL) for y in range(0, h, CELL) for x in range(0, w, CELL)]


def seam(a, b):
    """Two 1 pixel strips of solid (255) / see-through (0) that would touch: (pixels that carry on, pixels drawn)."""
    drawn = a.histogram()[255] + b.histogram()[255]
    # A strip that is solid from end to end (a white flash) fits any neighbour, so it says nothing.
    if min(a.histogram()[255], b.histogram()[255]) >= CELL * 0.95:
        return 0, 0
    grow = ImageFilter.MaxFilter(3)
    met = sum(ImageChops.darker(one, other.filter(grow)).histogram()[255] for one, other in ((a, b), (b, a)))
    return met, drawn


def detect_layout(sheet, boxes):
    """Which layout makes the picture run on across the inner cell edges? "1x1" when nothing says otherwise."""
    solid = sheet.getchannel("A").point(lambda v: 255 if v > 40 else 0)
    cells = [solid.crop(box) for box in boxes]
    left, right = (0, 0, 1, CELL), (CELL - 1, 0, CELL, CELL)
    top, bottom = (0, 0, CELL, 1), (0, CELL - 1, CELL, CELL)

    def score(w, h):
        across, down = [0, 0], [0, 0]
        for g in range(0, len(cells) - w * h + 1, w * h):
            for r in range(h):
                for i in range(w):
                    here = cells[g + r * w + i]
                    if i + 1 < w:
                        met, drawn = seam(here.crop(right), cells[g + r * w + i + 1].crop(left))
                        across[0] += met
                        across[1] += drawn
                    if r + 1 < h:
                        below = cells[g + (r + 1) * w + i].crop(top).rotate(90, expand=True)
                        met, drawn = seam(here.crop(bottom).rotate(90, expand=True), below)
                        down[0] += met
                        down[1] += drawn
        return across, down

    def runs_on(s):
        return s[0] >= 40 and s[0] >= 0.8 * s[1]

    across4, down4 = score(2, 2)
    if runs_on(across4) and runs_on(down4):
        return "2x2"
    wide, tall = score(2, 1)[0], score(1, 2)[1]
    if runs_on(wide) and (not runs_on(tall) or wide[0] >= tall[0]):
        return "2x1"
    return "1x2" if runs_on(tall) else "1x1"


def stitch(sheet, boxes, layout):
    """The frames of a layout, each one picture (w x h cells). Cells missing at the end stay empty."""
    w, h = LAYOUTS[layout]
    frames = []
    for g in range(0, len(boxes), w * h):
        frame = Image.new("RGBA", (CELL * w, CELL * h))
        for i, box in enumerate(boxes[g:g + w * h]):
            frame.paste(sheet.crop(box), ((i % w) * CELL, (i // w) * CELL))
        frames.append(frame)
    return frames


def used_count(frames):
    """Frames up to the last one with anything in it."""
    used = [i for i, f in enumerate(frames) if f.getchannel("A").getbbox()]
    if not used:
        raise ValueError("sheet is fully see-through")
    return used[-1] + 1


def tres(png_name, regions, size, fps):
    out = ['[gd_resource type="SpriteFrames" format=3]', "",
           f'[ext_resource type="Texture2D" path="res://images/effect_animations/{png_name}" id="1"]', ""]
    for i, (x, y) in enumerate(regions):
        out += [f'[sub_resource type="AtlasTexture" id="f{i}"]', 'atlas = ExtResource("1")',
                f"region = Rect2({x}, {y}, {size[0]}, {size[1]})", ""]
    frames = ", ".join(f'{{\n"duration": 1.0,\n"texture": SubResource("f{i}")\n}}' for i in range(len(regions)))
    out += ["[resource]", "animations = [{", f'"frames": [{frames}],', '"loop": false,',
            '"name": &"play",', f'"speed": {float(fps)}', "}]", ""]
    return "\n".join(out)


def ask(question, default=""):
    hint = f" [{default}]" if default else ""
    return input(f"{question}{hint}: ").strip() or default


def ask_folder(start):
    while True:
        text = start or ask("Folder with sprite sheets")
        start = None
        folder = Path(text.strip("\"'")).expanduser()   # dragged-in paths come with quotes
        if text and folder.is_dir():
            sheets = sorted((p for p in folder.iterdir() if p.suffix.lower() == ".png"),
                            key=lambda p: p.name.lower())
            if sheets:
                return sheets
            print("No .png files in there.")
        else:
            print("Not a folder.")


def ask_pick(sheets):
    """Which sheets: enter = new ones, a = all, or numbers like 1,3,5-8."""
    new = [p for p in sheets if not (FX / f"{p.stem}.tres").exists()]
    while True:
        text = ask("Import which? (enter = new only, a = all, or 1,3,5-8, q = quit)").lower()
        if text == "q":
            sys.exit("Nothing done.")
        if text == "":
            return new
        if text == "a":
            return sheets
        try:
            picked = []
            for part in text.replace(" ", "").split(","):
                lo, _, hi = part.partition("-")
                lo, hi = int(lo), int(hi or lo)
                if not 1 <= lo <= hi <= len(sheets):
                    raise ValueError
                picked += sheets[lo - 1:hi]
            return list(dict.fromkeys(picked))
        except ValueError:
            print(f"Use numbers 1 to {len(sheets)}.")


def ask_fps():
    while True:
        try:
            fps = float(ask("Frames per second", "15"))
            if 0 < fps <= 120:
                return fps
        except ValueError:
            pass
        print("Give a number from 1 to 120.")


def ask_layouts(picked):
    """{name: layout} for the sheets, from the guesses, corrected by the person."""
    guesses = {}
    for src in picked:
        try:
            guesses[src.stem] = detect_layout(*open_sheet(src))
        except (OSError, ValueError):
            guesses[src.stem] = "1x1"            # import_sheet() reports what is wrong
    big = {n: g for n, g in guesses.items() if g != "1x1"}
    print("\nBig effects spotted: " + (", ".join(f"{n} {g}" for n, g in big.items()) or "none"))
    names = {n.lower(): n for n in guesses}
    while True:
        text = ask("Change any? (like Icicle=2x2, Gaia=1x1; enter = keep)")
        if not text:
            return guesses
        changes = {}
        for part in text.split(","):
            name, _, layout = (t.strip() for t in part.partition("="))
            if name.lower() not in names or layout.lower() not in LAYOUTS:
                print(f"Did not understand '{part.strip()}' (name=1x1, 2x1, 1x2 or 2x2).")
                break
            changes[names[name.lower()]] = layout.lower()
        else:
            guesses.update(changes)
            print(", ".join(f"{n} {g}" for n, g in changes.items()) + " set.")


def import_sheet(src, fps, layout=None):
    """Make one effect. layout: one of LAYOUTS, None = spot it. Returns (frames, empty frames left out at the end, layout)."""
    name = src.stem
    if '"' in name or "\\" in name:
        raise ValueError("quote or backslash in file name")
    sheet, boxes = open_sheet(src)
    layout = layout or detect_layout(sheet, boxes)
    frames = stitch(sheet, boxes, layout)
    count = used_count(frames)
    image = IMAGES / f"{name}.png"
    size = frames[0].size
    if layout == "1x1":
        if src.resolve() != image.resolve():
            shutil.copyfile(src, image)
        regions = [(box[0], box[1]) for box in boxes[:count]]
    else:
        regions = [((i % COLS) * size[0], (i // COLS) * size[1]) for i in range(count)]
        out = Image.new("RGBA", (COLS * size[0], ((count + COLS - 1) // COLS) * size[1]))
        for frame, at in zip(frames, regions):
            out.paste(frame, at)
        info = PngInfo()
        info.add_text(MARK, layout)
        out.save(image, pnginfo=info)
    target = FX / f"{name}.tres"
    text = tres(image.name, regions, size, fps)
    if target.exists():       # keep where the effect plays (set in the game's effect browser)
        old = target.read_text(encoding="utf-8").splitlines()
        text += "".join(line + "\n" for line in old if line.startswith("metadata/"))
    target.write_text(text, encoding="utf-8", newline="\n")
    return count, len(frames) - count, layout


def main():
    IMAGES.mkdir(parents=True, exist_ok=True)
    FX.mkdir(parents=True, exist_ok=True)
    sheets = ask_folder(sys.argv[1] if len(sys.argv) > 1 else None)

    print(f"\nFound {len(sheets)} sheet(s):")
    for i, p in enumerate(sheets, 1):
        state = "already in game" if (FX / f"{p.stem}.tres").exists() else "new"
        print(f"  {i:3}. {p.name:40} {state}")
    print()

    picked = ask_pick(sheets)
    if not picked:
        sys.exit("No sheets to import.")
    old = [p.stem for p in picked
           if (FX / f"{p.stem}.tres").exists() or (IMAGES / f"{p.stem}.png").exists()]
    if old:
        print("Already in game: " + ", ".join(old))
        if ask("Replace them? (y/n)", "n").lower() != "y":
            picked = [p for p in picked if p.stem not in old]
            if not picked:
                sys.exit("Nothing left to import.")
    layouts = ask_layouts(picked)
    fps = ask_fps()

    made, failed = [], []
    for src in picked:
        try:
            frames, empty, layout = import_sheet(src, fps, layouts[src.stem])
            made.append((src.stem, frames, empty, layout))
        except (OSError, ValueError) as e:
            failed.append((src.stem, str(e)))

    print("\n=== Report ===")
    if made:
        print(f"{'Animation':32}{'Layout':>7}{'Frames':>7}{'End trimmed':>15}{'Seconds':>9}")
        for name, frames, empty, layout in made:
            print(f"{name:32}{layout:>7}{frames:7}{empty:15}{frames / fps:9.2f}")
    for name, why in failed:
        print(f"FAILED {name}: {why}")
    print(f"\nMade {len(made)}, failed {len(failed)}, not picked {len(sheets) - len(picked)}.")

    effects = sorted((p.stem for p in FX.glob("*.tres")), key=str.lower)
    print(f"All effects in game now ({len(effects)}): {', '.join(effects)}")
    if made:
        print("Open Godot so it imports the new pictures.")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, EOFError):
        sys.exit("\nStopped.")
