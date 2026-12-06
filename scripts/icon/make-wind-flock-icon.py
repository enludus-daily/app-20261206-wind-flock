#!/usr/bin/env python3
"""わたりかぜのアイコン（1024x1024、透過なし）。夕方へ向かう高い空・沈む日・白い風の流線・V 字の渡り鳥"""
from PIL import Image, ImageDraw, ImageFilter
import math, os
S = 1024
img = Image.new('RGB', (S, S))
top, bot = (78, 143, 207), (243, 212, 156)
for y in range(S):
    t = y / S
    img.paste(tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)), (0, y, S, y + 1))
d = ImageDraw.Draw(img)
# 日
glow = Image.new('L', (S, S), 0)
ImageDraw.Draw(glow).ellipse([560, 560, 980, 980], fill=170)
glow = glow.filter(ImageFilter.GaussianBlur(70))
img.paste((255, 227, 163), (0, 0), glow)
d.ellipse([660, 660, 880, 880], fill=(242, 181, 68))
# 遠くの丘
d.polygon([(0, 900), (260, 820), (520, 880), (780, 830), (1024, 880), (1024, 1024), (0, 1024)], fill=(111, 154, 92))
# 雲
def cloud(x, y, w, col):
    h = w * 0.42
    d.rounded_rectangle([x + w * 0.05, y + h * 0.45, x + w * 0.95, y + h * 0.9], radius=int(h * 0.22), fill=col)
    d.ellipse([x + w * 0.12, y + h * 0.25, x + w * 0.52, y + h * 0.8], fill=col)
    d.ellipse([x + w * 0.36, y + h * 0.08, x + w * 0.78, y + h * 0.74], fill=col)
    d.ellipse([x + w * 0.6, y + h * 0.32, x + w * 0.9, y + h * 0.77], fill=col)
cloud(40, 120, 360, (245, 248, 252))
cloud(620, 300, 300, (236, 242, 248))
# 風の流線
for k, (y0, amp) in enumerate([(560, 50), (630, 40)]):
    pts = [(80 + i * 8, y0 - amp * math.sin(i / 100 * math.pi * 1.2) - i * 2.2) for i in range(101)]
    d.line(pts, fill=(255, 255, 255), width=22 if k == 0 else 14, joint='curve')
tip = pts[-1] if False else (80 + 800, 560 - 50 * math.sin(math.pi * 1.2) - 220)
# 鳥（V 字）
def bird(cx, cy, s):
    body = (40, 46, 70)
    d.ellipse([cx - s * 0.3, cy - s * 0.1, cx + s * 0.22, cy + s * 0.12], fill=body)
    d.ellipse([cx + s * 0.12, cy - s * 0.16, cx + s * 0.3, cy + 0.01 * s], fill=body)
    d.polygon([(cx + s * 0.28, cy - s * 0.1), (cx + s * 0.42, cy - s * 0.05), (cx + s * 0.27, cy - s * 0.02)], fill=(242, 181, 68))
    d.polygon([(cx - s * 0.02, cy - s * 0.04), (cx - s * 0.3, cy - s * 0.62), (cx - s * 0.12, cy - s * 0.6), (cx + s * 0.14, cy - s * 0.02)], fill=(70, 78, 104))
    d.polygon([(cx - s * 0.12, cy + s * 0.02), (cx - s * 0.5, cy + s * 0.42), (cx - s * 0.3, cy + s * 0.42), (cx + s * 0.06, cy + s * 0.04)], fill=body)
    d.polygon([(cx - s * 0.26, cy - s * 0.04), (cx - s * 0.46, cy - s * 0.12), (cx - s * 0.44, cy + s * 0.06)], fill=body)
    d.line([(cx - s * 0.22, cy + s * 0.06), (cx + s * 0.16, cy + s * 0.03)], fill=(250, 246, 238), width=max(3, int(s * 0.05)))
for i in range(7):
    k = (i + 1) // 2
    side = -1 if i % 2 else 1
    bird(560 - k * 120, 400 + side * k * 95, 200 - k * 12)
img.save(os.path.join(os.path.dirname(__file__), '../../App/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png'))
