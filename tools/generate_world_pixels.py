from pathlib import Path
import random
from PIL import Image, ImageDraw

OUT_DIR = Path(r"d:\project\scrap-ascent\assets\sprites\world")
OUT_DIR.mkdir(parents=True, exist_ok=True)

O = (20, 16, 26, 255)        # #14101a outline
ASPHALT_D = (28, 29, 38, 255)
ASPHALT_M = (36, 38, 49, 255)
ASPHALT_L = (46, 49, 62, 255)
DS = (54, 58, 72, 255)       # dark steel
MS = (84, 94, 114, 255)      # mid steel
LS = (132, 145, 168, 255)    # light steel
HS = (172, 184, 204, 255)    # specular highlight steel
DR = (88, 44, 28, 255)       # dark rust
MR = (138, 70, 38, 255)      # mid rust
LR = (182, 104, 56, 255)     # light rust
AM = (218, 138, 18, 255)     # weathered amber
YL = (242, 206, 74, 255)     # muted yellow
DB = (36, 52, 82, 255)       # weathered dark steel-blue
MB = (58, 82, 122, 255)      # weathered mid steel-blue
LB = (88, 120, 164, 255)     # weathered light steel-blue
CY = (74, 174, 214, 255)     # muted cyan trim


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
    for variant in range(4):
        rng = random.Random(100 + variant * 37)
        img = Image.new("RGBA", (64, 64), ASPHALT_M)
        d = ImageDraw.Draw(img)

        for _ in range(140):
            x = rng.randint(0, 63)
            y = rng.randint(0, 63)
            col = rng.choice([ASPHALT_D, ASPHALT_L, ASPHALT_D])
            d.rectangle([x, y, min(63, x + rng.randint(0, 2)), min(63, y + rng.randint(0, 1))], fill=col)

        if variant == 1:
            # Weathered bolted steel plate with rust streak
            d.rectangle([10, 12, 50, 48], fill=O)
            d.rectangle([11, 13, 49, 47], fill=DS)
            d.rectangle([12, 14, 48, 45], fill=ASPHALT_L)
            d.rectangle([14, 16, 26, 27], fill=DR)
            d.rectangle([15, 17, 22, 22], fill=MR)
            d.line([12, 14, 48, 14], fill=MS)
            for rx, ry in ((13, 15), (46, 15), (13, 43), (46, 43)):
                d.point((rx, ry), fill=O)
                d.point((rx + 1, ry), fill=LS)
        elif variant == 2:
            # Cracked asphalt + oil stain
            d.ellipse([18, 22, 46, 44], fill=ASPHALT_D)
            d.line([6, 18, 24, 28, 42, 24, 58, 34], fill=ASPHALT_D, width=1)
            d.line([20, 40, 32, 54], fill=ASPHALT_D, width=1)
        elif variant == 3:
            # Scrap rebar & rust dust patch
            d.ellipse([12, 16, 36, 36], fill=(54, 38, 34, 255))
            d.line([16, 44, 46, 20], fill=O, width=3)
            d.line([16, 44, 46, 20], fill=DR, width=2)
            d.line([16, 43, 46, 19], fill=MR, width=1)
            d.rectangle([38, 40, 52, 50], fill=O)
            d.rectangle([39, 41, 51, 49], fill=DS)

        img.save(OUT_DIR / f"ground_tile_{variant}.png", "PNG")

    Image.open(OUT_DIR / "ground_tile_0.png").save(OUT_DIR / "ground_tile.png", "PNG")


def make_cover_scrap() -> None:
    """Organic jagged welded scrap-metal barricade matching mecha's cel-shaded pixel style."""
    rng = random.Random(77)
    img = Image.new("RGBA", (64, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # Irregular welded base silhouette (chamfered corners + stepped scrap plates)
    d.polygon([(5, 16), (58, 15), (61, 22), (60, 43), (56, 45), (6, 45), (3, 41), (3, 21)], fill=DS)
    # Beveled top scrap deck
    d.polygon([(6, 8), (34, 7), (38, 10), (57, 10), (59, 17), (5, 18), (4, 12)], fill=MS)
    d.line([7, 9, 33, 8], fill=HS)
    d.line([38, 11, 56, 11], fill=LS)

    # Welded copper-rust armor plate on left front
    d.rectangle([7, 22, 29, 41], fill=O)
    d.rectangle([8, 23, 28, 40], fill=MR)
    d.line([8, 23, 28, 23], fill=LR)
    d.rectangle([9, 34, 28, 40], fill=DR)
    # Scrap rivets
    for rx, ry in ((10, 25), (26, 25), (10, 38), (26, 38)):
        d.point((rx, ry), fill=O)
        d.point((rx + 1, ry), fill=LR)

    # Steel X-brace plate on right front
    d.rectangle([32, 23, 56, 41], fill=O)
    d.rectangle([33, 24, 55, 40], fill=ASPHALT_L)
    d.line([34, 25, 54, 39], fill=MS, width=2)
    d.line([34, 39, 54, 25], fill=DS, width=2)

    # Chipped hazard bar across upper rim
    for x in range(8, 54, 8):
        d.rectangle([x, 15, x + 3, 19], fill=AM)
        d.rectangle([x + 4, 15, x + 7, 19], fill=O)
    d.line([8, 15, 54, 15], fill=YL)

    # Angled scrap pipe/rebar sticking out top-right
    d.polygon([(46, 4), (53, 3), (55, 11), (48, 11)], fill=DR)
    d.line([47, 5, 52, 4], fill=LR)

    # Pixel weathering & rust dither
    for _ in range(30):
        rx, ry = rng.randint(6, 56), rng.randint(10, 42)
        d.point((rx, ry), fill=rng.choice([DR, ASPHALT_D, LS]))

    add_outline(img).save(OUT_DIR / "cover_scrap.png", "PNG")


def make_container(filename: str, top_col, dark_col, hi_col, trim_col, seed: int) -> None:
    """Beveled 45-deg shipping container with dithered rust, welded patches, and crisp inner seams."""
    rng = random.Random(seed)
    img = Image.new("RGBA", (114, 96), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # Chamfered container body (rounded/beveled 1px corners instead of harsh box)
    d.polygon([(4, 4), (109, 4), (111, 7), (111, 91), (108, 93), (5, 93), (2, 91), (2, 7)], fill=dark_col)

    # Front vertical wall with deep shadow base & recessed doors/ribs
    d.rectangle([2, 52, 111, 92], fill=dark_col)
    d.rectangle([2, 86, 111, 92], fill=ASPHALT_D)
    d.line([3, 52, 110, 52], fill=O)  # Roof-to-wall shadow seam
    for x in range(8, 106, 10):
        d.rectangle([x, 56, x + 4, 85], fill=ASPHALT_D)
        d.line([x + 5, 56, x + 5, 85], fill=top_col)
        d.line([x, 56, x + 4, 56], fill=O)

    # Top walkable roof with 45-deg top-left highlight & dithered shading
    d.polygon([(4, 4), (109, 4), (111, 7), (111, 51), (2, 51), (2, 7)], fill=top_col)
    d.line([4, 5, 109, 5], fill=HS)
    d.line([3, 6, 110, 6], fill=trim_col)
    d.line([3, 50, 110, 50], fill=trim_col)

    # Corrugated roof ribs with 2-tone bevel
    for x in range(12, 102, 10):
        d.line([x, 10, x, 46], fill=dark_col, width=2)
        d.line([x + 2, 10, x + 2, 46], fill=hi_col, width=1)

    # Welded scrap repair patch on roof + rust streaks
    px0 = 22 if seed == 11 else 66
    d.rectangle([px0, 18, px0 + 20, 34], fill=O)
    d.rectangle([px0 + 1, 19, px0 + 19, 33], fill=MR)
    d.line([px0 + 1, 19, px0 + 19, 19], fill=LR)
    d.rectangle([px0 + 3, 22, px0 + 15, 30], fill=DR)

    # Dithered rust & chipped paint clusters
    for _ in range(70):
        rx = rng.randint(5, 107)
        ry = rng.randint(8, 48)
        d.rectangle([rx, ry, rx + rng.randint(0, 2), ry + rng.randint(0, 1)], fill=rng.choice([DR, MR, dark_col, hi_col]))

    # Heavy corner casting locks with dark seams
    for cx, cy in ((3, 5), (106, 5), (3, 47), (106, 47)):
        d.rectangle([cx, cy, cx + 4, cy + 4], fill=O)
        d.rectangle([cx + 1, cy + 1, cx + 3, cy + 3], fill=YL)

    add_outline(img).save(OUT_DIR / filename, "PNG")


def main() -> None:
    make_ground_variants()
    make_cover_scrap()
    make_container("platform_blue.png", MB, DB, LB, CY, seed=11)
    make_container("platform_rust.png", MR, DR, LR, AM, seed=22)
    print("[OK] Generated cel-shaded pixel props in", OUT_DIR)


if __name__ == "__main__":
    main()
