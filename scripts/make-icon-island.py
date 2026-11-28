#!/usr/bin/env python3
"""しまの郵便屋さんのアイコン（1024x1024、透過なし）。エメラルドの海の小島・白い家と赤い屋根・赤い破線の道順・封筒。
使い方: python3 scripts/make-icon-island.py（Pillow が要る）"""
import os
from PIL import Image, ImageDraw, ImageFilter

S = 2048
OUT = os.path.join(os.path.dirname(__file__), "..", "App", "Resources", "Assets.xcassets", "AppIcon.appiconset", "AppIcon.png")


def main():
    img = Image.new("RGB", (S, S), (31, 166, 168))
    d = ImageDraw.Draw(img)
    # 海のグラデーション（上が明るい）
    for y in range(S):
        t = y / S
        c = tuple(int(a + (b - a) * t) for a, b in zip((76, 201, 192), (11, 106, 122)))
        d.line([(0, y), (S, y)], fill=c)
    # ラグーン・泡・砂・草
    def blob(box, fill):
        d.rounded_rectangle(box, radius=int((box[2] - box[0]) * 0.42), fill=fill)
    blob((330, 470, 1720, 1660), (143, 227, 214))
    blob((420, 560, 1630, 1570), (244, 255, 252))
    blob((450, 590, 1600, 1540), (246, 232, 198))
    blob((560, 690, 1490, 1440), (147, 210, 113))
    # 道順（赤い破線、白い縁）
    pts = [(760, 1250), (760, 980), (1060, 980), (1060, 800), (1300, 800)]
    d.line(pts, fill=(255, 255, 255), width=110, joint="curve")
    for (a, b) in zip(pts, pts[1:]):
        n = 6
        for k in range(n):
            if k % 2 == 0:
                x0 = a[0] + (b[0] - a[0]) * k / n; y0 = a[1] + (b[1] - a[1]) * k / n
                x1 = a[0] + (b[0] - a[0]) * (k + 1) / n; y1 = a[1] + (b[1] - a[1]) * (k + 1) / n
                d.line([(x0, y0), (x1, y1)], fill=(226, 65, 47), width=58)
    # 郵便局（赤い屋根）
    d.rounded_rectangle((600, 1180, 920, 1400), radius=24, fill=(255, 253, 247))
    d.rounded_rectangle((570, 1100, 950, 1230), radius=36, fill=(226, 65, 47))
    # 家（白い壁・ターコイズの屋根）
    d.rounded_rectangle((1180, 760, 1440, 940), radius=20, fill=(255, 253, 247))
    d.polygon([(1140, 780), (1310, 620), (1480, 780)], fill=(242, 153, 74))
    # 封筒
    shadow = Image.new("L", (S, S), 0)
    ImageDraw.Draw(shadow).rounded_rectangle((1240, 1150, 1700, 1470), radius=40, fill=110)
    shadow = shadow.filter(ImageFilter.GaussianBlur(30))
    img.paste((8, 70, 80), (0, 30), shadow)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((1240, 1130, 1700, 1440), radius=40, fill=(255, 251, 242))
    d.line([(1260, 1150), (1470, 1310), (1680, 1150)], fill=(226, 65, 47), width=34, joint="curve")
    d.ellipse((1560, 1060, 1720, 1220), fill=(244, 182, 63))
    img.resize((1024, 1024), Image.LANCZOS).save(OUT)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
