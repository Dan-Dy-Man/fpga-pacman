#!/usr/bin/env python3
"""Check and preview the 8x8 tile art in assets/.

    python scripts/tiles.py check              # validate every tile file
    python scripts/tiles.py sheet  [out.png]   # all tiles by global ID (default build/tiles.png)
    python scripts/tiles.py maze   [out.png]   # maze.hex drawn with the tiles (default build/maze.png)

Run from the project folder. Preview images need Pillow (pip install pillow).

Tile files: one row byte per line in hex, bit 7 = leftmost pixel, 8 rows per tile,
// comments allowed. Each file holds a fixed range of global tile IDs, the same
ranges rtl/video/art_rom.sv loads.
"""
import os
import re
import sys

# file -> (first ID, last ID), must match rtl/video/art_rom.sv
TILE_FILES = {
    "assets/maze_tiles.hex": (0x00, 0x0D),
    "assets/pacman_sprites.hex": (0x0E, 0x14),
    "assets/ghost_sprites.hex": (0x15, 0x1C),
    "assets/font_tiles.hex": (0x1D, 0x35),
    "assets/cherry_sprite.hex": (0x36, 0x36),
}
MAZE_FILE = "rtl/game/maze.hex"  # David's maze, 28 x 31 tile IDs
SCALE = 4


def read_values(path):
    """Hex values in a $readmemh file, comments stripped."""
    values = []
    for n, line in enumerate(open(path), 1):
        line = line.split("//")[0].strip()
        for tok in line.split():
            if not re.fullmatch(r"[0-9A-Fa-f]{1,2}", tok):
                raise ValueError(f"{path}:{n}: not a byte: {tok!r}")
            values.append(int(tok, 16))
    return values


def load_tiles():
    tiles = {}
    for path, (first, last) in TILE_FILES.items():
        rows = read_values(path)
        for i in range(last - first + 1):
            tiles[first + i] = rows[8 * i:8 * i + 8]
    return tiles


def check():
    ok = True
    for path, (first, last) in TILE_FILES.items():
        want = (last - first + 1) * 8
        try:
            got = len(read_values(path))
        except (OSError, ValueError) as e:
            print(f"FAIL {e}")
            ok = False
            continue
        if got == want:
            n = got // 8
            print(f"ok   {path}: {n} tile{'' if n == 1 else 's'} (IDs {first:02X}-{last:02X})")
        else:
            print(f"FAIL {path}: {got} rows, expected {want} ({last - first + 1} tiles)")
            ok = False
    if os.path.exists(MAZE_FILE):
        rows = [l.split() for l in open(MAZE_FILE) if l.split("//")[0].strip()]
        dots = sum(r.count("01") for r in rows)
        power = sum(r.count("02") for r in rows)
        shape = f"{len(rows)} rows x {set(len(r) for r in rows)} columns"
        good = len(rows) == 31 and all(len(r) == 28 for r in rows)
        print(f"{'ok  ' if good else 'FAIL'} {MAZE_FILE}: {shape}, {dots} pellets + {power} power "
              f"= {dots + power} (maze_map TOTAL_PELLETS)")
        ok &= good
    return ok


def draw_tile(img, tiles, tid, x0, y0, color):
    for r, byte in enumerate(tiles.get(tid, [0] * 8)):
        for c in range(8):
            if byte >> (7 - c) & 1:
                for dy in range(SCALE):
                    for dx in range(SCALE):
                        img.putpixel((x0 + c * SCALE + dx, y0 + r * SCALE + dy), color)


def tile_color(tid):  # same palette as rtl/video/tile_renderer.sv
    if tid in (1, 2):
        return (255, 255, 255)
    if tid == 3:
        return (255, 0, 255)
    if tid <= 0x0D:
        return (0, 0, 255)
    if 0x1D <= tid <= 0x35:
        return (255, 255, 255)
    if tid == 0x36:
        return (255, 0, 0)
    return (255, 255, 0)


def sheet(out):
    from PIL import Image, ImageDraw
    tiles = load_tiles()
    cell, cols = 8 * SCALE + 16, 10
    ids = sorted(tiles)
    img = Image.new("RGB", (cols * cell + 8, ((len(ids) + cols - 1) // cols) * (cell + 12) + 8))
    d = ImageDraw.Draw(img)
    for k, tid in enumerate(ids):
        x, y = 8 + (k % cols) * cell, 8 + (k // cols) * (cell + 12)
        d.rectangle([x - 1, y - 1, x + 8 * SCALE, y + 8 * SCALE], outline=(60, 60, 60))
        draw_tile(img, tiles, tid, x, y, tile_color(tid))
        d.text((x, y + 8 * SCALE + 2), f"{tid:02X}", fill=(160, 160, 160))
    img.save(out)
    print(f"wrote {out}")


def maze(out):
    from PIL import Image
    tiles = load_tiles()
    rows = [[int(t, 16) for t in l.split()] for l in open(MAZE_FILE) if l.split("//")[0].strip()]
    img = Image.new("RGB", (28 * 8 * SCALE, len(rows) * 8 * SCALE))
    for r, row in enumerate(rows):
        for c, tid in enumerate(row):
            if tid:
                draw_tile(img, tiles, tid, c * 8 * SCALE, r * 8 * SCALE, tile_color(tid))
    img.save(out)
    print(f"wrote {out}")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "check"
    out = sys.argv[2] if len(sys.argv) > 2 else f"build/{'tiles' if cmd == 'sheet' else 'maze'}.png"
    if cmd == "check":
        sys.exit(0 if check() else 1)
    os.makedirs(os.path.dirname(out) or ".", exist_ok=True)
    if cmd == "sheet":
        sheet(out)
    elif cmd == "maze":
        maze(out)
    else:
        sys.exit(__doc__)
