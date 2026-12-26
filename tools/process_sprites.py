from pathlib import Path
from PIL import Image

ROOT_DIR = Path(r"d:\project\scrap-ascent")
SOURCE_DIR = ROOT_DIR / "assets" / "sprites" / "source"
OUT_MECH_DIR = ROOT_DIR / "assets" / "sprites" / "mech"
OUT_PARTS_DIR = ROOT_DIR / "assets" / "sprites" / "parts"

OUT_MECH_DIR.mkdir(parents=True, exist_ok=True)
OUT_PARTS_DIR.mkdir(parents=True, exist_ok=True)

FRAME_SIZE = 64
BASELINE_Y = 60  # Feet baseline on 64x64 pixel canvas

# Unified 24-color Scrap Ascent pixel palette (16-32 colors per image-generation.md)
PALETTE_HEX = [
    "#14101a",  # 0: Dark outline
    "#262230",  # 1: Deep shadow
    "#3e4452",  # 2: Dark steel
    "#64748b",  # 3: Mid steel
    "#94a3b8",  # 4: Light steel
    "#cbd5e1",  # 5: Highlight steel
    "#45271d",  # 6: Dark rust
    "#7c3f26",  # 7: Mid rust
    "#a85a32",  # 8: Warm rust / copper
    "#c97a4b",  # 9: Light copper
    "#9e281d",  # 10: Dark orange-red (chest shadow)
    "#d94e28",  # 11: Orange-red (chest focal)
    "#f27d42",  # 12: Bright orange-red highlight
    "#0e7490",  # 13: Dark cyan (visor shadow)
    "#38bdf8",  # 14: Cyan visor
    "#a5f3fc",  # 15: Visor highlight
    "#b45309",  # 16: Dark amber
    "#f59e0b",  # 17: Amber / thruster flame
    "#fde047",  # 18: Bright yellow core / spark
    "#fef9c3",  # 19: White-yellow flash
    "#1e3a8a",  # 20: Shield dark blue
    "#3b82f6",  # 21: Shield mid blue
    "#93c5fd",  # 22: Shield light blue
    "#525b6e",  # 23: Cool dark-mid steel
]

PALETTE_RGB = [
    (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16)) for h in PALETTE_HEX
]
OUTLINE_RGB = PALETTE_RGB[0]

ANIM_SPECS = {
    "idle": (SOURCE_DIR / "idle_sheet.jpg", 4, False),
    "walk": (SOURCE_DIR / "walk_sheet.jpg", 4, False),
    "slide": (SOURCE_DIR / "slide_sheet.jpg", 4, True),
    "shoot": (SOURCE_DIR / "shoot_sheet.jpg", 4, False),
    "jump": (SOURCE_DIR / "jump_sheet.jpg", 4, True),
    "hover": (SOURCE_DIR / "hover_sheet.jpg", 4, True),
    "hurt": (SOURCE_DIR / "hurt_sheet.jpg", 2, False),
}

PART_SPECS = {
    "arm_rifle": SOURCE_DIR / "part_arm_rifle.jpg",
    "arm_shotgun": SOURCE_DIR / "part_arm_shotgun.jpg",
    "leg_standard_jump": SOURCE_DIR / "part_leg_standard_jump.jpg",
    "leg_slide_thruster": SOURCE_DIR / "part_leg_slide_thruster.jpg",
    "backpack_jet_hover": SOURCE_DIR / "part_backpack_jet_hover.jpg",
    "backpack_shield": SOURCE_DIR / "part_backpack_shield.jpg",
}


def chroma_key_magenta(img: Image.Image) -> Image.Image:
    """Remove #FF00FF background cleanly."""
    rgba = img.convert("RGBA")
    px = rgba.load()
    w, h = rgba.size
    for y in range(h):
        for x in range(w):
            r, g, b, _ = px[x, y]
            m_excess = min(r, b) - g
            if m_excess > 45 and r > 130 and b > 130:
                px[x, y] = (0, 0, 0, 0)
    return rgba


def nearest_palette_color(r: int, g: int, b: int) -> tuple[int, int, int]:
    best_dist = 10**9
    best_col = PALETTE_RGB[0]
    for pr, pg, pb in PALETTE_RGB:
        dr = r - pr
        dg = g - pg
        db = b - pb
        # Perceptual weighting
        d = dr * dr * 3 + dg * dg * 4 + db * db * 2
        if d < best_dist:
            best_dist = d
            best_col = (pr, pg, pb)
    return best_col


def pixelize_canvas(canvas: Image.Image, add_outline: bool = True) -> Image.Image:
    """Hard-threshold alpha, quantize to unified 24-color palette, and add 1px dark outline."""
    w, h = canvas.size
    px = canvas.load()
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    opx = out.load()

    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a >= 140:
                # Reject residual magenta-tinted edge pixels
                if min(r, b) - g > 30 and r > 120 and b > 120:
                    continue
                qr, qg, qb = nearest_palette_color(r, g, b)
                opx[x, y] = (qr, qg, qb, 255)

    if add_outline:
        outlined = out.copy()
        fpx = outlined.load()
        for y in range(h):
            for x in range(w):
                if opx[x, y][3] == 0:
                    # Check 4-connected neighbors
                    has_neighbor = False
                    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < w and 0 <= ny < h and opx[nx, ny][3] == 255:
                            has_neighbor = True
                            break
                    if has_neighbor:
                        fpx[x, y] = (OUTLINE_RGB[0], OUTLINE_RGB[1], OUTLINE_RGB[2], 255)
        return outlined
    return out


def fit_pixel_frame(rgba_slice: Image.Image, preserve_vertical_offset: bool = False, ref_bottom: int = 0) -> Image.Image:
    bbox = rgba_slice.getbbox()
    canvas = Image.new("RGBA", (FRAME_SIZE, FRAME_SIZE), (0, 0, 0, 0))
    if not bbox:
        return canvas

    crop = rgba_slice.crop(bbox)
    cw, ch = crop.size
    max_dim = FRAME_SIZE - 8  # Leave room for 1px outline + margin
    scale = min(max_dim / float(cw), max_dim / float(ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    # BOX/BILINEAR downscale before palette quantization gives clean pixel clusters
    resized = crop.resize((nw, nh), Image.Resampling.BILINEAR)

    dest_x = (FRAME_SIZE - nw) // 2
    if preserve_vertical_offset and ref_bottom > 0:
        lift = int(round((ref_bottom - bbox[3]) * scale))
        dest_y = max(2, BASELINE_Y - nh - lift)
    else:
        dest_y = BASELINE_Y - nh

    canvas.paste(resized, (dest_x, dest_y), resized)
    return pixelize_canvas(canvas, add_outline=True)


def process_strip(name: str, src_path: Path, frame_count: int, preserve_v: bool) -> None:
    if not src_path.exists():
        print(f"[SKIP] Missing {src_path.name}")
        return
    im = Image.open(src_path)
    w, h = im.size
    col_w = w // frame_count

    slices = []
    bottoms = []
    for i in range(frame_count):
        x0 = i * col_w
        x1 = w if i == frame_count - 1 else (i + 1) * col_w
        sl = chroma_key_magenta(im.crop((x0, 0, x1, h)))
        slices.append(sl)
        bb = sl.getbbox()
        if bb:
            bottoms.append(bb[3])

    ref_bottom = max(bottoms) if bottoms else h
    strip = Image.new("RGBA", (FRAME_SIZE * frame_count, FRAME_SIZE), (0, 0, 0, 0))
    for i, sl in enumerate(slices):
        frame = fit_pixel_frame(sl, preserve_vertical_offset=preserve_v, ref_bottom=ref_bottom)
        strip.paste(frame, (i * FRAME_SIZE, 0), frame)

    out_path = OUT_MECH_DIR / f"{name}.png"
    strip.save(out_path, "PNG")
    print(f"[OK] Saved pixel strip {out_path} ({strip.size})")


def process_parts() -> None:
    for part_id, src_path in PART_SPECS.items():
        if not src_path.exists():
            continue
        rgba = chroma_key_magenta(Image.open(src_path))
        resized = rgba.resize((FRAME_SIZE, FRAME_SIZE), Image.Resampling.BILINEAR)
        px_part = pixelize_canvas(resized, add_outline=True)
        out_path = OUT_PARTS_DIR / f"{part_id}.png"
        px_part.save(out_path, "PNG")
        print(f"[OK] Saved pixel part {out_path}")


def main() -> None:
    master_src = SOURCE_DIR / "master_still_1024.jpg"
    if master_src.exists():
        m_rgba = chroma_key_magenta(Image.open(master_src))
        m_frame = fit_pixel_frame(m_rgba)
        m_frame.save(OUT_MECH_DIR / "master_still.png", "PNG")
        print(f"[OK] Saved {OUT_MECH_DIR / 'master_still.png'} ({m_frame.size})")

    for name, (path, count, preserve_v) in ANIM_SPECS.items():
        process_strip(name, path, count, preserve_v)

    process_parts()


if __name__ == "__main__":
    main()
