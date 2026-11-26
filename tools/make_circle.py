"""圆形徽章裁切：AI 生图 -> 圆形头像 PNG（无自动抠图，固定几何裁剪，零精度问题）。

用法：
    python tools/make_circle.py <src.png> <out.png> [diameter=128] [margin=0.10]

margin: 圆内收缩比例（0.10 = 半径缩到 90%，留白防裁到主体边缘）。
"""
import sys
from PIL import Image, ImageDraw

def make_circle(src: str, out: str, diameter: int = 128, margin: float = 0.10):
    img = Image.open(src).convert("RGBA")
    w, h = img.size
    side = min(w, h)
    # 中心正方形裁剪
    left = (w - side) // 2
    top = (h - side) // 2
    img = img.crop((left, top, left + side, top + side)).resize((diameter, diameter), Image.LANCZOS)
    # 圆形 alpha mask（抗锯齿：mask 画在 4x 上再缩小）
    ss = 4
    mask = Image.new("L", (diameter * ss, diameter * ss), 0)
    d = ImageDraw.Draw(mask)
    r = (diameter * ss / 2) * (1.0 - margin)
    c = diameter * ss / 2
    d.ellipse([c - r, c - r, c + r, c + r], fill=255)
    mask = mask.resize((diameter, diameter), Image.LANCZOS)
    img.putalpha(mask)
    img.save(out)
    print(f"OK {src} -> {out} ({diameter}x{diameter}, margin={margin})")

if __name__ == "__main__":
    args = sys.argv[1:]
    if len(args) < 2:
        print(__doc__)
        sys.exit(1)
    d = int(args[2]) if len(args) > 2 else 128
    m = float(args[3]) if len(args) > 3 else 0.10
    make_circle(args[0], args[1], d, m)
