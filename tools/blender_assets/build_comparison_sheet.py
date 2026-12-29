"""
将 Blender 渲染出的 96x80 / 128x96 / 160x120 两组像素化方式（直出关抗锯齿 vs 4倍最近邻缩小）
拼合为两张高清对比图：
  1. comparison_dark_wuwang.png   — 无妄坡深色夜景底，标出脚底锚点准星
  2. comparison_checkerboard.png  — 透明棋盘格底，标出脚底锚点准星
"""

from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

OUT_DIR = Path(r"D:\code\embersong\tools\blender_assets\spike_out")
REPORT_JSON = OUT_DIR / "spike_report.json"


def load_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        r"C:\Windows\Fonts\msyh.ttc",
        r"C:\Windows\Fonts\msyhbd.ttc",
        r"C:\Windows\Fonts\simhei.ttf",
        r"C:\Windows\Fonts\arial.ttf",
    ]
    for path in candidates:
        if Path(path).exists():
            try:
                return ImageFont.truetype(path, size)
            except Exception:
                pass
    return ImageFont.load_default()


def make_checkerboard(w: int, h: int, cell: int = 12) -> Image.Image:
    img = Image.new("RGBA", (w, h), (44, 46, 54, 255))
    draw = ImageDraw.Draw(img)
    c1 = (54, 57, 68, 255)
    c2 = (36, 38, 46, 255)
    for y in range(0, h, cell):
        for x in range(0, w, cell):
            color = c1 if ((x // cell) + (y // cell)) % 2 == 0 else c2
            draw.rectangle([x, y, min(x + cell - 1, w - 1), min(y + cell - 1, h - 1)], fill=color)
    return img


def make_wuwang_bg(w: int, h: int) -> Image.Image:
    """Close to Embersong's Wuwang Hill night courtyard palette (#14182a -> #212a3e)."""
    img = Image.new("RGBA", (w, h), (22, 26, 44, 255))
    px = img.load()
    for y in range(h):
        t = y / max(1, h - 1)
        r = int(18 + 16 * t)
        g = int(22 + 22 * t)
        b = int(38 + 24 * t)
        for x in range(w):
            px[x, y] = (r, g, b, 255)
    return img


def draw_anchor_marker(draw: ImageDraw.ImageDraw, ax: int, ay: int, box_w: int, box_h: int) -> None:
    # Subtle dashed ground line + bright crimson/gold foot anchor crosshair
    draw.line([(0, ay), (box_w - 1, ay)], fill=(255, 110, 88, 125), width=1)
    arm = 9
    draw.line([(ax - arm, ay), (ax + arm, ay)], fill=(255, 224, 96, 255), width=2)
    draw.line([(ax, ay - arm), (ax, ay + arm)], fill=(255, 224, 96, 255), width=2)
    draw.ellipse([(ax - 3, ay - 3), (ax + 3, ay + 3)], outline=(230, 57, 70, 255), width=2)


def compose_sheet(report: dict, bg_mode: str, out_path: Path) -> None:
    renders = report["renders"]
    # Two rows: Row 0 = Direct Low-Res No-AA, Row 1 = 4x Render + Nearest Downsample
    # Three columns: 96x80, 128x96, 160x120
    # Zoom each to a generous uniform display box (max width 480, height 360) with exact integer scale per canvas
    # Scale factors: 96x80 -> 4x (384x320), 128x96 -> 3x (384x288), 160x120 -> 3x (480x360)
    scales = {96: 4, 128: 3, 160: 3}

    col_w = 520
    row_h = 460
    pad_x = 36
    pad_top = 138
    pad_bottom = 36
    label_col_w = 210

    total_w = label_col_w + len(renders) * col_w + pad_x * 2
    total_h = pad_top + 2 * row_h + pad_bottom

    sheet = Image.new("RGBA", (total_w, total_h), (15, 16, 24, 255))
    draw = ImageDraw.Draw(sheet)
    font_title = load_font(28)
    font_sub = load_font(17)
    font_label = load_font(20)
    font_small = load_font(15)

    bg_label = "无妄坡深色夜景底" if bg_mode == "dark" else "透明棋盘格底（边缘/锯齿核查）"
    draw.text((pad_x, 24), f"《烬火长歌》胡桃官模 Blender 正交侧视像素验证 — {bg_label}", fill=(246, 234, 210, 255), font=font_title)
    draw.text(
        (pad_x, 62),
        "黄红十字准星 = 脚底接地锚点 (foot_anchor) ｜ 每格同时展示：左上 1:1 原始像素 + 中央整数倍放大像素",
        fill=(182, 192, 216, 255),
        font=font_sub,
    )

    row_titles = [
        ("方式 A\n直接低分辨率渲染\n(关闭抗锯齿\nfilter_size=0.01)", "direct_noaa"),
        ("方式 B\n4 倍超采样渲染\n+ 最近邻缩小\n(4x → Nearest)", "downsampled_nearest"),
    ]

    for r_idx, (r_title, key) in enumerate(row_titles):
        ry = pad_top + r_idx * row_h
        draw.multiline_text((pad_x, ry + 135), r_title, fill=(235, 224, 206, 255), font=font_label, spacing=8)

        for c_idx, item in enumerate(renders):
            w, h = item["size"]
            fx, fy = item["foot_anchor"]
            scale = scales.get(w, 3)
            cx = label_col_w + pad_x + c_idx * col_w

            # Column header (once)
            if r_idx == 0:
                header = f"画布 {w} × {h}  (放大 {scale}× ｜ 锚点 ({fx}, {fy}))"
                draw.text((cx + 8, pad_top - 30), header, fill=(255, 214, 130, 255), font=font_sub)

            src_img = Image.open(item[key]).convert("RGBA")
            zoom_w, zoom_h = w * scale, h * scale
            zoomed = src_img.resize((zoom_w, zoom_h), Image.Resampling.NEAREST)

            # Frame background box
            box_w, box_h = 490, 410
            panel = make_wuwang_bg(box_w, box_h) if bg_mode == "dark" else make_checkerboard(box_w, box_h, cell=12)
            pdraw = ImageDraw.Draw(panel)

            # Center zoomed sprite inside panel
            ox = (box_w - zoom_w) // 2
            oy = (box_h - zoom_h) // 2 + 12
            panel.alpha_composite(zoomed, (ox, oy))

            # Draw zoomed canvas border & foot anchor crosshair
            pdraw.rectangle([ox - 1, oy - 1, ox + zoom_w, oy + zoom_h], outline=(120, 132, 164, 140), width=1)
            ax = ox + int(round(fx * scale))
            ay = oy + int(round(fy * scale))
            draw_anchor_marker(pdraw, ax, ay, box_w, box_h)

            # Also paste 1:1 original pixel thumbnail in top-left corner of box
            tx, ty = 12, 12
            pdraw.rectangle([tx - 1, ty - 1, tx + w, ty + h], outline=(230, 175, 102, 180), width=1)
            panel.alpha_composite(src_img, (tx, ty))
            pdraw.text((tx, ty + h + 4), f"1:1 ({w}×{h})", fill=(224, 214, 196, 230), font=font_small)
            pdraw.text((box_w - 170, box_h - 24), f"foot=({fx},{fy})", fill=(255, 224, 120, 240), font=font_small)

            sheet.alpha_composite(panel, (cx, ry + 14))
            draw.rectangle([cx, ry + 14, cx + box_w, ry + 14 + box_h], outline=(76, 86, 118, 220), width=2)

    sheet.save(out_path, "PNG")
    print(f"[INFO] Saved comparison sheet: {out_path}")


def main() -> None:
    report = json.loads(REPORT_JSON.read_text(encoding="utf-8"))

    # First perform exact 4x -> Nearest downsample for all 3 canvas sizes
    for item in report["renders"]:
        w, h = item["size"]
        hi4x = Image.open(item["hi4x_src"]).convert("RGBA")
        down = hi4x.resize((w, h), Image.Resampling.NEAREST)
        down.save(item["downsampled_nearest"], "PNG")
        print(f"[INFO] Nearest-downsampled {hi4x.size} -> {down.size}: {item['downsampled_nearest']}")

    dark_out = OUT_DIR / "comparison_dark_wuwang.png"
    check_out = OUT_DIR / "comparison_checkerboard.png"
    compose_sheet(report, "dark", dark_out)
    compose_sheet(report, "checker", check_out)


if __name__ == "__main__":
    main()
