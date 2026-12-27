#!/usr/bin/env python3
"""Turn RPG Maker MV animation sheets into effect SpriteFrames (scenes/fx/<sheet name>.tres).

    python tools/import_mv_animations.py              asks you everything
    python tools/import_mv_animations.py <folder>     starts with that folder

MV sheets are 192x192 cells, 5 across. Empty cells at the end are left out; empty ones in the middle stay (timing).
Open the project in Godot after, so it imports the new pictures.
Needs Pillow: pip install pillow
"""
import shutil
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
IMAGES = ROOT / "images" / "effect_animations"
FX = ROOT / "scenes" / "fx"
CELL = 192
COLS = 5


def frame_cells(png):
    """(cells up to the last one with anything in it, how many at the end were left out)."""
    with Image.open(png) as im:
        w, h = im.size
        if w != CELL * COLS or h % CELL:
            raise ValueError(f"{w}x{h} is not an MV sheet (want {CELL * COLS} wide, rows of {CELL})")
        alpha = im.convert("RGBA").getchannel("A")
    cells = [(x, y) for y in range(0, h, CELL) for x in range(0, w, CELL)]
    used = [i for i, (x, y) in enumerate(cells) if alpha.crop((x, y, x + CELL, y + CELL)).getbbox()]
    if not used:
        raise ValueError("sheet is fully see-through")
    kept = cells[: used[-1] + 1]
    return kept, len(cells) - len(kept)


def tres(png_name, cells, fps):
    out = ['[gd_resource type="SpriteFrames" format=3]', "",
           f'[ext_resource type="Texture2D" path="res://images/effect_animations/{png_name}" id="1"]', ""]
    for i, (x, y) in enumerate(cells):
        out += [f'[sub_resource type="AtlasTexture" id="f{i}"]', 'atlas = ExtResource("1")',
                f"region = Rect2({x}, {y}, {CELL}, {CELL})", ""]
    frames = ", ".join(f'{{\n"duration": 1.0,\n"texture": SubResource("f{i}")\n}}' for i in range(len(cells)))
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


def import_sheet(src, fps):
    """Make one effect. Returns (frames, empty end cells left out)."""
    name = src.stem
    if '"' in name or "\\" in name:
        raise ValueError("quote or backslash in file name")
    cells, empty = frame_cells(src)
    image = IMAGES / f"{name}.png"
    if src.resolve() != image.resolve():
        shutil.copyfile(src, image)
    (FX / f"{name}.tres").write_text(tres(image.name, cells, fps), encoding="utf-8", newline="\n")
    return len(cells), empty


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
    fps = ask_fps()

    made, failed = [], []
    for src in picked:
        try:
            frames, empty = import_sheet(src, fps)
            made.append((src.stem, frames, empty))
        except (OSError, ValueError) as e:
            failed.append((src.stem, str(e)))

    print("\n=== Report ===")
    if made:
        print(f"{'Animation':32}{'Frames':>7}{'End trimmed':>15}{'Seconds':>9}")
        for name, frames, empty in made:
            print(f"{name:32}{frames:7}{empty:15}{frames / fps:9.2f}")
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
