"""Draws the logo's three leaves for the launch screens, Android and iOS,
for Android's home screen icon,
and for Android's status bar, which only shows an icon's outline.

    pip install pillow
    python tool/launch/build.py
"""
import math, pathlib
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).parents[2]
CREAM = (250, 247, 236)
S = 8  # drawn large, then shrunk for smooth edges


def leaf(cx, cy, turn, scale):
    pts = []
    for a, b, c, d in [((0, -27), (13, -16), (13, 14), (0, 27)), ((0, 27), (-13, 14), (-13, -16), (0, -27))]:
        for i in range(60):
            t = i / 60; k = ((1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t ** 3)
            pts.append([sum(w * p[j] for w, p in zip(k, (a, b, c, d))) * scale for j in (0, 1)])
    t = math.radians(turn)
    return [(cx + x * math.cos(t) - y * math.sin(t), cy + x * math.sin(t) + y * math.cos(t)) for x, y in pts]


def mark(px, unit):
    """A px-wide square with the mark in the middle; the logo's 100 units are `unit` px."""
    im = Image.new("RGBA", (px * S // 2,) * 2, CREAM + (0,))
    k = unit * S / 2 / 100; o = im.width / 2
    # As in assets/icon/icon-source.svg, with y centred.
    for x, y, turn, scale, alpha in [(38, 54.45, -24, .85, 140), (62, 54.45, 24, .85, 140), (50, 48.45, 0, 1.05, 255)]:
        layer = Image.new("RGBA", im.size, CREAM + (0,))
        ImageDraw.Draw(layer).polygon([(o + (a - 50) * k, o + (b - 50) * k) for a, b in leaf(x, y, turn, scale)], CREAM + (alpha,))
        im = Image.alpha_composite(im, layer)
    return im.resize((px, px), Image.LANCZOS)


res = ROOT / "android/app/src/main/res"
for name, k in [("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)]:
    (res / f"drawable-{name}").mkdir(exist_ok=True)
    # Android 12 and up shows a 288 dp picture cropped to the middle 192 dp.
    mark(int(288 * k), 210 * k).save(res / f"drawable-{name}/launch_mark.png", optimize=True)
    # 24 dp, filled to the edges, in white: any other colour is ignored.
    small = mark(int(24 * k), 40 * k)
    alpha = small.getchannel("A")
    white = Image.new("RGBA", small.size, (255, 255, 255, 0)); white.putalpha(alpha)
    white.save(res / f"drawable-{name}/ic_notification.png", optimize=True)
    # The home screen icon's front layer; phones cut the 108 dp to their own
    # shape and only promise to show the middle 66 dp.
    mark(int(108 * k), 92 * k).save(res / f"drawable-{name}/ic_launcher_front.png", optimize=True)
(res / "mipmap-anydpi-v26").mkdir(exist_ok=True)
(res / "mipmap-anydpi-v26/ic_launcher.xml").write_text('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/launch_background" />
    <foreground android:drawable="@drawable/ic_launcher_front" />
    <monochrome android:drawable="@drawable/ic_launcher_front" />
</adaptive-icon>
''', "utf8", newline="\n")
ios = ROOT / "ios/Runner/Assets.xcassets/LaunchImage.imageset"
for suffix, k in [("", 1), ("@2x", 2), ("@3x", 3)]:
    mark(168 * k, 210 * k).save(ios / f"LaunchImage{suffix}.png", optimize=True)
