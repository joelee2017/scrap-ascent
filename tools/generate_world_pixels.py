from pathlib import Path
import random
from PIL import Image, ImageDraw

OUT_DIR = Path(r"d:\project\scrap-ascent\assets\sprites\world")
OUT_DIR.mkdir(parents=True, exist_ok=True)

O = (20, 16, 26, 255)        # #14101a outline
BG = (30, 34, 44, 255)       # #1e222c deep floor
BG2 = (38, 34, 48, 255)      # #262230 shadow plate
DS = (62, 68, 82, 255)       # #3e4452 dark steel
MS = (100, 116, 139, 255)    # #64748b mid steel
LS = (148, 163, 184, 255)    # #94a3b8 light steel
DR = (124, 63, 38, 255)      # #7c3f26 dark rust
MR = (168, 90, 50, 255)      # #a85a32 mid rust
LR = (201, 122, 75, 255)     # #c97a4b light rust
OR = (217, 78, 40, 255)      # #d94e28 orange-red
AM = (245, 158, 11, 255)     # #f59e0b hazard amber
YL = (253, 224, 71, 255)     # #fde047 yellow
DB = (30, 58, 138, 255)      # #1e3a8a dark container blue
MB = (59, 130, 246, 255)     # #3b82f6 mid container blue
CY = (56, 189, 248, 255)     # #38bdf8 cyan trim


def add_outline(img: Image.Image) -> Image.Image:
    px = img.load()
    w, h = img.size
    out = img.copy()
    opx = out.load()
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0:
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] > 0:
                        opx[x, y] = O
                        break
    return out


def make_ground_tile() -> None:
    rng = random.Random(42)
    img = Image.new("RGBA", (64, 64), BG)
    d = ImageDraw.Draw(img)
    # 2x2 metal floor plates
    for py in (0, 32):
        for px_ in (0, 32):
            d.rectangle([px_ + 1, py + 1, px_ + 30, py + 30], fill=BG2)
            d.line([px_ + 1, py + 1, px_ + 30, py + 1], fill=DS)
            d.line([px_ + 1, py + 1, px_ + 1, py + 30], fill=DS)
            # Corner rivets
            for rx, ry in ((px_ + 3, py + 3), (px_ + 28, py + 3), (px_ + 3, py + 28), (px_ + 28, py + 28)):
                d.point((rx, ry), fill=DS)
    # Subtle rust & wear specks (low contrast so bullets/enemies pop)
    for _ in range(28):
        x = rng.randint(2, 61)
        y = rng.randint(2, 61)
        col = rng.choice([DS, (55, 38, 34, 255), BG])
        d.rectangle([x, y, x + rng.randint(0, 2), y + rng.randint(0, 1)], fill=col)
    img.save(OUT_DIR / "ground_tile.png", "PNG")


def make_cover_scrap() -> None:
    img = Image.new("RGBA", (64, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Front vertical face
    d.rectangle([2, 18, 61, 45], fill=DS)
    d.rectangle([6, 22, 26, 42], fill=DR)
    d.rectangle([30, 24, 57, 42], fill=BG2)
    # Top deck
    d.rectangle([2, 4, 61, 20], fill=MS)
    d.line([3, 5, 60, 5], fill=LS)
    # Hazard stripe along top edge
    for x in range(6, 56, 8):
        d.rectangle([x, 14, x + 3, 18], fill=AM)
        d.rectangle([x + 4, 14, x + 7, 18], fill=O)
    # Bolts
    for bx in (6, 56):
        d.point((bx, 8), fill=O)
        d.point((bx, 40), fill=O)
    add_outline(img).save(OUT_DIR / "cover_scrap.png", "PNG")


def make_container(filename: str, top_col, dark_col, rib_col, trim_col) -> None:
    img = Image.new("RGBA", (114, 96), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Front vertical wall (2.5D height)
    d.rectangle([2, 52, 111, 93], fill=dark_col)
    for x in range(8, 108, 10):
        d.rectangle([x, 56, x + 4, 89], fill=O)
    # Top walkable deck
    d.rectangle([2, 4, 111, 54], fill=top_col)
    d.rectangle([2, 4, 111, 6], fill=trim_col)
    d.rectangle([2, 51, 111, 53], fill=trim_col)
    # Corrugated container ribs
    for x in range(10, 106, 10):
        d.line([x, 9, x, 48], fill=rib_col, width=2)
        d.line([x + 2, 9, x + 2, 48], fill=LS, width=1)
    # Corner locks
    for cx, cy in ((4, 6), (107, 6), (4, 49), (107, 49)):
        d.rectangle([cx, cy, cx + 3, cy + 3], fill=YL)
    add_outline(img).save(OUT_DIR / filename, "PNG")


def main() -> None:
    make_ground_tile()
    make_cover_scrap()
    make_container("platform_blue.png", MB, DB, DS, CY)
    make_container("platform_rust.png", MR, DR, BG2, AM)
    print("[OK] Generated world pixel textures in", OUT_DIR)


if __name__ == "__main__":
    main()
