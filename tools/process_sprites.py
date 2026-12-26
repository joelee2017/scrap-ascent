from pathlib import Path
from PIL import Image

ROOT_DIR = Path(r"d:\project\scrap-ascent")
SOURCE_DIR = ROOT_DIR / "assets" / "sprites" / "source"
OUT_MECH_DIR = ROOT_DIR / "assets" / "sprites" / "mech"
OUT_PARTS_DIR = ROOT_DIR / "assets" / "sprites" / "parts"

OUT_MECH_DIR.mkdir(parents=True, exist_ok=True)
OUT_PARTS_DIR.mkdir(parents=True, exist_ok=True)

FRAME_SIZE = 160
BASELINE_Y = 148  # Feet baseline on 160x160 canvas

# Map animation name -> (source file in assets/sprites/source, frame count, preserve vertical lift)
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
    """Remove #FF00FF background and suppress magenta fringe on anti-aliased edges."""
    rgba = img.convert("RGBA")
    px = rgba.load()
    w, h = rgba.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            m_excess = min(r, b) - g
            if m_excess > 65 and r > 150 and b > 150:
                px[x, y] = (0, 0, 0, 0)
            elif m_excess > 25 and r > 110 and b > 110:
                alpha = int(max(0, min(255, 255 * (1.0 - (m_excess - 25) / 40.0))))
                new_r = min(r, g + 20)
                new_b = min(b, g + 20)
                px[x, y] = (new_r, g, new_b, alpha)
    return rgba


def fit_frame(rgba_slice: Image.Image, preserve_vertical_offset: bool = False, ref_bottom: int = 0) -> Image.Image:
    bbox = rgba_slice.getbbox()
    canvas = Image.new("RGBA", (FRAME_SIZE, FRAME_SIZE), (0, 0, 0, 0))
    if not bbox:
        return canvas

    crop = rgba_slice.crop(bbox)
    cw, ch = crop.size
    max_dim = FRAME_SIZE - 20
    scale = min(max_dim / float(cw), max_dim / float(ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)

    dest_x = (FRAME_SIZE - nw) // 2
    if preserve_vertical_offset and ref_bottom > 0:
        lift = int(round((ref_bottom - bbox[3]) * scale))
        dest_y = max(4, BASELINE_Y - nh - lift)
    else:
        dest_y = BASELINE_Y - nh

    canvas.paste(resized, (dest_x, dest_y), resized)
    return canvas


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
        frame = fit_frame(sl, preserve_vertical_offset=preserve_v, ref_bottom=ref_bottom)
        strip.paste(frame, (i * FRAME_SIZE, 0), frame)

    out_path = OUT_MECH_DIR / f"{name}.png"
    strip.save(out_path, "PNG")
    print(f"[OK] Saved {out_path} ({strip.size})")


def process_parts() -> None:
    for part_id, src_path in PART_SPECS.items():
        if not src_path.exists():
            continue
        rgba = chroma_key_magenta(Image.open(src_path))
        resized = rgba.resize((FRAME_SIZE, FRAME_SIZE), Image.Resampling.LANCZOS)
        out_path = OUT_PARTS_DIR / f"{part_id}.png"
        resized.save(out_path, "PNG")
        print(f"[OK] Saved part {out_path}")


def main() -> None:
    master_src = SOURCE_DIR / "master_still_1024.jpg"
    if master_src.exists():
        m_rgba = chroma_key_magenta(Image.open(master_src))
        m_frame = fit_frame(m_rgba)
        m_frame.save(OUT_MECH_DIR / "master_still.png", "PNG")
        print(f"[OK] Saved {OUT_MECH_DIR / 'master_still.png'}")

    for name, (path, count, preserve_v) in ANIM_SPECS.items():
        process_strip(name, path, count, preserve_v)

    process_parts()


if __name__ == "__main__":
    main()
