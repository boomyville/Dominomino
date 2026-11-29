import os
import sys
from PIL import Image

# Exact 95-character order matching MicroWhite.png / Nano.png
# Note: Fixed ASCII 64 ('@') which was mistakenly set to 65 in microwhite.fnt
CHAR_IDS = [
    123, 125, 91, 93, 40, 41, 60, 62, 36, 42, 45, 43, 61, 47, 35, 95, 37, 94,
    64,  # '@' (was 65 in reference file)
    92, 38, 124, 126, 63, 39, 34, 96, 33, 44, 46, 59, 58,
    49, 50, 51, 52, 53, 54, 55, 56, 57, 48,  # 1-9, 0
    65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77,
    78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90,  # A-Z
    97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109,
    110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120, 121, 122,  # a-z
    32   # Space
]

def is_marker_pixel(rgba):
    """Detects magenta (#FF00FF) marker dots on row y=0."""
    r, g, b, a = rgba
    return a > 0 and r > 200 and g < 50 and b > 200

def find_marker_x_positions(img):
    """Scans row y=0 and returns the starting X coordinate of each marker dot."""
    width, _ = img.size
    pixels = img.load()
    positions = []
    in_marker = False

    for x in range(width):
        if is_marker_pixel(pixels[x, 0]):
            if not in_marker:
                positions.append(x)
                in_marker = True
        else:
            in_marker = False

    return positions

def generate_fnt(png_filename):
    img = Image.open(png_filename).convert("RGBA")
    scale_w, scale_h = img.size
    marker_xs = find_marker_x_positions(img)

    if not marker_xs:
        print(f"Error: No magenta (#FF00FF) marker dots found on row y=0 of '{png_filename}'.")
        return

    if len(marker_xs) != len(CHAR_IDS):
        print(
            f"Warning: Found {len(marker_xs)} marker dots, expected {len(CHAR_IDS)}. "
            "Mapping available dots in order..."
        )

    # Exclude the 1px top marker row so the magenta dots aren't rendered in-game
    glyph_y = 1
    glyph_h = max(1, scale_h - 1)

    font_name = os.path.splitext(png_filename)[0]
    fnt_filename = f"{font_name}.fnt"

    count = min(len(marker_xs), len(CHAR_IDS))
    lines = [
        f'info face="{font_name}" size={glyph_h} bold=0 italic=0 charset="" unicode=1 '
        f'stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=0,0 outline=0',
        f'common lineHeight={glyph_h} base=0 scaleW={scale_w} scaleH={scale_h} '
        f'pages=1 packed=0 alphaChnl=0 redChnl=0 greenChnl=0 blueChnl=0',
        f'page id=0 file="{png_filename}"',
        f'chars count={count}'
    ]

    for i in range(count):
        char_id = CHAR_IDS[i]
        x = marker_xs[i]

        if i + 1 < len(marker_xs):
            # Distance to the next marker dot (includes 1px spacing just like MicroWhite.fnt)
            advance = marker_xs[i + 1] - x
        else:
            # For the final character (Space), use remaining width or match previous char's advance
            remaining = scale_w - x
            prev_advance = (marker_xs[i] - marker_xs[i - 1]) if i > 0 else remaining
            advance = min(remaining, prev_advance) if remaining > 0 else prev_advance

        lines.append(
            f"char id={char_id} x={x} y={glyph_y} width={advance} height={glyph_h} "
            f"xoffset=0 yoffset=0 xadvance={advance} page=0 chnl=15"
        )

    lines.append("kernings count=0")

    with open(fnt_filename, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")

    print(f"Successfully generated '{fnt_filename}' ({count} characters, lineHeight={glyph_h}).")

def main():
    script_dir = os.path.dirname(os.path.abspath(__file__))
    os.chdir(script_dir)

    png_files = sorted(
        f for f in os.listdir(".")
        if f.lower().endswith(".png") and os.path.isfile(f)
    )

    if not png_files:
        print("No .png files found in the current directory.")
        sys.exit(1)

    print("Available PNG files:")
    for idx, filename in enumerate(png_files, start=1):
        print(f"  [{idx}] {filename}")

    while True:
        choice = input("\nSelect a file number (or 'q' to quit): ").strip()
        if choice.lower() == "q":
            return
        if choice.isdigit() and 1 <= int(choice) <= len(png_files):
            selected_file = png_files[int(choice) - 1]
            break
        print("Invalid selection. Please enter a valid number.")

    generate_fnt(selected_file)

if __name__ == "__main__":
    main()