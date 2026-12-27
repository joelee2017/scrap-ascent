from pathlib import Path
import random
from PIL import Image, ImageDraw

OUT_DIR = Path(r"d:\project\scrap-ascent\assets\sprites\world")
OUT_DIR.mkdir(parents=True, exist_ok=True)

O = (20, 16, 26, 255)        # #14101a outline
ASPHALT_D = (28, 29, 38, 255)
ASPHALT_M = (36, 38, 49, 255)
ASPHALT_L = (46, 49, 62, 255)
DS = (58, 63, 76, 255)       # dark steel
MS = (86, 98, 118, 255)      # mid steel
LS = (128, 142, 164, 255)    # light steel
DR = (96, 48, 30, 255)       # dark rust
MR = (138, 72, 42, 255)      # mid rust
LR = (176, 102, 58, 255)     # light rust
AM = (217, 138, 16, 255)     # weathered hazard amber
YL = (238, 204, 68, 255)     # muted yellow
DB = (34, 52, 86, 255)       # weathered dark steel-blue
MB = (56, 84, 128, 255)      # weathered mid steel-blue
LB = (82, 118, 166, 255)     # weathered light steel-blue
CY = (56, 168, 216, 255)     # muted cyan trim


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


def make_ground_variants() -> None:
    # 4 varied 64x64 tiles (organic twilight scrapyard dirt/asphalt + buried metal plates, NO harsh grid)
    for variant in range(4):
        rng = random.Random(100 + variant * 37)
        img = Image.new("RGBA", (64, 64), ASPHALT_M)
        d = ImageDraw.Draw(img)

        # Subtle organic asphalt/dust noise
        for _ in range(140):
            x = rng.randint(0, 63)
            y = rng.randint(0, 63)
            col = rng.choice([ASPHALT_D, ASPHALT_L, ASPHALT_D])
            d.rectangle([x, y, min(63, x + rng.randint(0, 2)), min(63, y + rng.randint(0, 1))], fill=col)

        if variant == 1:
            # Buried rusted steel plate
            d.rectangle([10, 12, 50, 48], fill=DS)
            d.rectangle([12, 14, 48, 46], fill=ASPHALT_L)
            d.rectangle([14, 16, 26, 28], fill=DR)
            d.line([10, 12, 50, 12], fill=MS)
            for rx, ry in ((13, 15), (47, 15), (13, 44), (47, 44)):
                d.point((rx, ry), fill=O)
        elif variant == 2:
            # Cracked asphalt + oil stain
            d.ellipse([18, 22, 46, 44], fill=ASPHALT_D)
            d.line([6, 18, 24, 28, 42, 24, 58, 34], fill=ASPHALT_D, width=1)
            d.line([20, 40, 32, 54], fill=ASPHALT_D, width=1)
        elif variant == 3:
            # Scrap rebar & rust dust patch
            d.ellipse([12, 16, 36, 36], fill=(54, 38, 34, 255))
            d.line([16, 44, 46, 20], fill=DR, width=2)
            d.line([16, 43, 46, 19], fill=MR, width=1)
            d.rectangle([38, 40, 52, 50], fill=DS)

        img.save(OUT_DIR / f"ground_tile_{variant}.png", "PNG")

    # Keep ground_tile.png as variant 0 fallback
    Image.open(OUT_DIR / "ground_tile_0.png").save(OUT_DIR / "ground_tile.png", "PNG")


def make_cover_scrap() -> None:
    rng = random.Random(77)
    img = Image.new("RGBA", (64, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Front vertical face with depth & rust
    d.rectangle([2, 18, 61, 45], fill=DS)
    d.rectangle([2, 40, 61, 45], fill=ASPHALT_D)
    d.rectangle([6, 22, 28, 40], fill=DR)
    d.rectangle([8, 24, 24, 34], fill=MR)
    d.rectangle([32, 24, 57, 40], fill=ASPHALT_L)
    # Top beveled deck
    d.rectangle([2, 4, 61, 19], fill=MS)
    d.line([3, 5, 60, 5], fill=LS)
    d.line([3, 6, 60, 6], fill=LS)
    # Weathered hazard stripe
    for x in range(6, 56, 8):
        d.rectangle([x, 14, x + 3, 18], fill=AM)
        d.rectangle([x + 4, 14, x + 7, 18], fill=O)
    # Rust specks & dents
    for _ in range(25):
        rx, ry = rng.randint(4, 58), rng.randint(6, 42)
        d.point((rx, ry), fill=rng.choice([DR, ASPHALT_D, LS]))
    for bx in (6, 56):
        d.point((bx, 8), fill=O)
        d.point((bx, 38), fill=O)
    add_outline(img).save(OUT_DIR / "cover_scrap.png", "PNG")


def make_container(filename: str, top_col, dark_col, hi_col, trim_col, seed: int) -> None:
    rng = random.Random(seed)
    img = Image.new("RGBA", (114, 96), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # Front vertical wall (weathered shaded steel)
    d.rectangle([2, 52, 111, 93], fill=dark_col)
    d.rectangle([2, 86, 111, 93], fill=ASPHALT_D)
    for x in range(8, 108, 10):
        d.rectangle([x, 56, x + 4, 86], fill=O)
        d.line([x + 5, 56, x + 5, 86], fill=top_col)

    # Top walkable deck with 45-deg light gradient & dithered rust
    d.rectangle([2, 4, 111, 53], fill=top_col)
    d.rectangle([2, 4, 111, 8], fill=hi_col)
    d.line([2, 4, 111, 4], fill=trim_col)
    d.line([2, 51, 111, 51], fill=trim_col)
    d.line([2, 52, 111, 52], fill=dark_col)

    # Corrugated ribs with highlights & shadows
    for x in range(10, 106, 10):
        d.line([x, 10, x, 48], fill=dark_col, width=2)
        d.line([x + 2, 10, x + 2, 48], fill=hi_col, width=1)

    # Weathering rust patches on roof
    for _ in range(55):
        rx = rng.randint(5, 108)
        ry = rng.randint(8, 49)
        d.rectangle([rx, ry, rx + rng.randint(0, 2), ry + rng.randint(0, 1)], fill=rng.choice([DR, MR, dark_col]))

    # Corner locks
    for cx, cy in ((4, 6), (107, 6), (4, 48), (107, 48)):
        d.rectangle([cx, cy, cx + 3, cy + 3], fill=YL)

    add_outline(img).save(OUT_DIR / filename, "PNG")


def main() -> None:
    make_ground_variants()
    make_cover_scrap()
    make_container("platform_blue.png", MB, DB, LB, CY, seed=11)
    make_container("platform_rust.png", MR, DR, LR, AM, seed=22)
    print("[OK] Upgraded weathered pixel world textures in", OUT_DIR)


if __name__ == "__main__":
    main()
