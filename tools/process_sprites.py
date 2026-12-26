import os
from pathlib import Path
from PIL import Image

ARTIFACT_DIR = Path(r"C:\Users\user\.gemini\antigravity\brain\d9cbfcac-28a1-4c03-9a73-58e2710675ac")
OUT_DIR = Path(r"d:\project\scrap-ascent\assets\sprites\mech")
OUT_DIR.mkdir(parents=True, exist_ok=True)

SHEETS = {
    "idle": ARTIFACT_DIR / "scrap_mecha_idle_sheet_1798285896109.jpg",
    "walk": ARTIFACT_DIR / "mecha_walk_cycle_sheet_1798285890016.jpg",
    "slide": ARTIFACT_DIR / "mecha_dash_boost_sheet_v2_1798285914167.jpg",
    "shoot": ARTIFACT_DIR / "scrap_mecha_shooting_spritesheet_1798285902537.jpg",
    "jump": ARTIFACT_DIR / "scrap_mecha_jump_sheet_1798286017227.jpg",
    "hover": ARTIFACT_DIR / "mecha_jet_hover_spritesheet_1798286009303.jpg",
}

FRAME_SIZE = 160
BASELINE_Y = 148  # Feet baseline on 160x160 canvas


def chroma_key_magenta(img: Image.Image) -> Image.Image:
    """Remove #FF00FF background and suppress magenta fringe on anti-aliased edges."""
    rgba = img.convert("RGBA")
    px = rgba.load()
    w, h = rgba.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            # How "magenta" is this pixel? (high R & B, low G)
            m_excess = min(r, b) - g
            if m_excess > 65 and r > 150 and b > 150:
                px[x, y] = (0, 0, 0, 0)
            elif m_excess > 25 and r > 110 and b > 110:
                # Edge feathering + despill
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


def process_strip(name: str, src_path: Path) -> None:
    if not src_path.exists():
        print(f"[SKIP] Missing {src_path}")
        return
    im = Image.open(src_path)
    w, h = im.size
    col_w = w // 4
    preserve_v = name in ("jump", "hover", "slide")

    slices = []
    bottoms = []
    for i in range(4):
        x0 = i * col_w
        x1 = w if i == 3 else (i + 1) * col_w
        sl = chroma_key_magenta(im.crop((x0, 0, x1, h)))
        slices.append(sl)
        bb = sl.getbbox()
        if bb:
            bottoms.append(bb[3])

    ref_bottom = max(bottoms) if bottoms else h
    strip = Image.new("RGBA", (FRAME_SIZE * 4, FRAME_SIZE), (0, 0, 0, 0))
    for i, sl in enumerate(slices):
        frame = fit_frame(sl, preserve_vertical_offset=preserve_v, ref_bottom=ref_bottom)
        strip.paste(frame, (i * FRAME_SIZE, 0), frame)

    out_path = OUT_DIR / f"{name}.png"
    strip.save(out_path, "PNG")
    print(f"[OK] Saved {out_path} ({strip.size})")


def main() -> None:
    # Master still
    master_src = ARTIFACT_DIR / "candidate_4_1798285438827.jpg"
    if master_src.exists():
        m_rgba = chroma_key_magenta(Image.open(master_src))
        m_frame = fit_frame(m_rgba)
        m_frame.save(OUT_DIR / "master_still.png", "PNG")
        print(f"[OK] Saved {OUT_DIR / 'master_still.png'}")

    for name, path in SHEETS.items():
        process_strip(name, path)


if __name__ == "__main__":
    main()
