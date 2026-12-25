"""Builds the app's own icon font from the line drawings below.

    pip install fonttools shapely
    python tool/icons/build.py [preview.svg]

Writes assets/fonts/ThicketIcons.ttf and lib/styles/thicket_icons.dart.

Drawn on a 24x24 grid. Each icon is a list of SVG paths: plain ones are drawn
as a line WEIGHT wide with round ends, and ones starting with "f:" are filled.
Add new icons at the end, so the others keep their code points.
"""
import pathlib, sys
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.recordingPen import RecordingPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path
from shapely.geometry import LineString, Polygon
from shapely.geometry.polygon import orient
from shapely.ops import unary_union

ROOT = pathlib.Path(__file__).parents[2]
WEIGHT = 1.7
EM = 1024


def circle(x, y, r):
    return f"M{x - r} {y} A{r} {r} 0 1 0 {x + r} {y} A{r} {r} 0 1 0 {x - r} {y} Z"


def dot(x, y, r):
    return "f:" + circle(x, y, r)


HEART = "M12 20 C5.5 15.6 3.3 12.4 3.3 9 C3.3 6.4 5.3 4.5 7.6 4.5 C9.5 4.5 11 5.4 12 7.2 C13 5.4 14.5 4.5 16.4 4.5 C18.7 4.5 20.7 6.4 20.7 9 C20.7 12.4 18.5 15.6 12 20 Z"
POT = "M6.2 14 H17.8 L16.5 20.1 Q16.3 21 15.4 21 H8.6 Q7.7 21 7.5 20.1 Z"
ICONS = {
    "today": ["M12 21.5 V13", "M12 13.5 C8.8 10.6 8.8 6 12 2.5 C15.2 6 15.2 10.6 12 13.5 Z", "M12 18.3 C8.2 18.6 5 16.3 4 11.8 C7.8 11.6 11 13.8 12 18.3 Z", "M12 18.3 C15.8 18.6 19 16.3 20 11.8 C16.2 11.6 13 13.8 12 18.3 Z"],
    "plants": [POT, "M12 14 V8.6", "M12 11 C8.4 11.3 5.9 9 5.6 5 C9.4 4.9 11.9 7.2 12 11 Z", "M12 9 C11.9 5.2 14.2 2.9 18.3 2.8 C18.3 6.7 15.8 9.1 12 9 Z"],
    "diagnose": ["M5.2 18.8 C3.6 9.6 9.4 3.9 20.2 3.8 C20.6 14.7 14.5 20.5 5.2 18.8 Z", "M3 21 L11.5 12.5", dot(15.4, 8.6, 1.35), dot(10.6, 8.8, 1.0), dot(14.6, 13.7, 1.0)],
    "explore": [circle(10.6, 10.6, 7.2), "M16 16 L21 21", "M10.6 14.6 C7.4 12.1 7.4 9 10.6 6.4 C13.8 9 13.8 12.1 10.6 14.6 Z"],
    "add": ["M12 5 V19", "M5 12 H19"],
    "water": ["M12 3 C15.7 7.4 18.3 10.7 18.3 14.4 A6.3 6.3 0 0 1 5.7 14.4 C5.7 10.7 8.3 7.4 12 3 Z", "M9 14.8 C9.1 16.4 10.1 17.4 11.6 17.7"],
    "feed": ["M7.4 8 H16.6 L18 19.6 Q18.1 21 16.8 21 H7.2 Q5.9 21 6 19.6 Z", "M7.6 8 C7.9 6 7.5 4.5 6.6 3 H17.4 C16.5 4.5 16.1 6 16.4 8", "M12 18 C9.4 15.9 9.4 13.4 12 11.3 C14.6 13.4 14.6 15.9 12 18 Z"],
    "repot": ["M4.8 10.8 H19.2 V13.8 H4.8 Z", "M6.4 13.8 L7.6 20.1 Q7.8 21 8.7 21 H15.3 Q16.2 21 16.4 20.1 L17.6 13.8", "M12 10.5 V3", "M9 5.8 L12 2.8 L15 5.8"],
    "prune": [circle(6.8, 18, 2.8), circle(17.2, 18, 2.8), "M8.4 15.7 L16.6 3", "M15.6 15.7 L7.4 3"],
    "camera": ["M3.5 8.8 Q3.5 7 5.3 7 H8 L9.5 4.6 H14.5 L16 7 H18.7 Q20.5 7 20.5 8.8 V17.2 Q20.5 19 18.7 19 H5.3 Q3.5 19 3.5 17.2 Z", circle(12, 12.9, 3.5)],
    "gallery": ["M4 6.5 Q4 4.5 6 4.5 H18 Q20 4.5 20 6.5 V17.5 Q20 19.5 18 19.5 H6 Q4 19.5 4 17.5 Z", "M4.3 17 L9 12 L12.5 15.5 L15 13 L19.7 17.5", dot(15.3, 9, 1.5)],
    "space": ["M5 20.5 V10 A7 7 0 0 1 19 10 V20.5", "M2.8 20.5 H21.2", "M12 3 V20.5", "M5 12.2 H19"],
    "cutting": ["M7.6 11.5 H16.4 V19 Q16.4 21 14.4 21 H9.6 Q7.6 21 7.6 19 Z", "M7.6 15.4 H16.4", "M12 18.2 V6", "M12 8.6 C8.8 8.7 7 6.8 6.8 3.8 C9.9 3.7 11.8 5.5 12 8.6 Z", "M12 7 C12 4.2 13.8 2.6 17 2.6 C17 5.5 15 7.1 12 7 Z"],
    "pets": ["M12 12.4 C14.9 12.4 17.3 15.4 17.3 17.6 C17.3 19.4 16 20.2 14.6 20.2 C13.6 20.2 13 19.7 12 19.7 C11 19.7 10.4 20.2 9.4 20.2 C8 20.2 6.7 19.4 6.7 17.6 C6.7 15.4 9.1 12.4 12 12.4 Z", circle(4.9, 11, 1.6), circle(9, 6.3, 1.8), circle(15, 6.3, 1.8), circle(19.1, 11, 1.6)],
    "easy": [circle(12, 12, 8.6), "M8.2 13.8 C9.6 16.8 14.4 16.8 15.8 13.8", dot(9, 9.8, 1.15), dot(15, 9.8, 1.15)],
    "moon": ["M20 14.4 A8.4 8.4 0 1 1 9.6 4 A6.8 6.8 0 0 0 20 14.4 Z"],
    "sun": [circle(12, 12, 4.1), "M12 2.5 V4.6", "M12 19.4 V21.5", "M2.5 12 H4.6", "M19.4 12 H21.5", "M5.3 5.3 L6.8 6.8", "M17.2 17.2 L18.7 18.7", "M5.3 18.7 L6.8 17.2", "M17.2 6.8 L18.7 5.3"],
    "bug": ["M12 8 C15.2 8 16.8 10.6 16.8 14 C16.8 17.6 14.9 20.4 12 20.4 C9.1 20.4 7.2 17.6 7.2 14 C7.2 10.6 8.8 8 12 8 Z", "M12 8 V20.4", "M9 8.6 C9 6.2 10.2 5 12 5 C13.8 5 15 6.2 15 8.6", "M9.9 5.4 L8.4 3.2", "M14.1 5.4 L15.6 3.2", "M7.2 12 L4 10.4", "M7.2 15 H3.6", "M8 18 L5 19.8", "M16.8 12 L20 10.4", "M16.8 15 H20.4", "M16 18 L19 19.8"],
    "fungus": ["M4 12 C4 7 7.6 3.6 12 3.6 C16.4 3.6 20 7 20 12 Z", "M9.4 12 V18.4 Q9.4 20.6 12 20.6 Q14.6 20.6 14.6 18.4 V12", dot(9.2, 8.4, 1.1), dot(14.4, 7.6, 1.1)],
    "check": ["M5 12.6 L10 17.4 L19 6.8"],
    "chevron": ["M9.5 5.5 L15.8 12 L9.5 18.5"],
    "back": ["M14.8 4.8 L7.6 12 L14.8 19.2"],
    "close": ["M6 6 L18 18", "M18 6 L6 18"],
    "trash": ["M4.5 6.8 H19.5", "M9 6.6 V5 Q9 3.6 10.4 3.6 H13.6 Q15 3.6 15 5 V6.6", "M6.3 6.8 L7.1 18.8 Q7.2 20.6 9 20.6 H15 Q16.8 20.6 16.9 18.8 L17.7 6.8", "M10.2 10.8 V16.6", "M13.8 10.8 V16.6"],
    "edit": ["M4.2 19.8 L5.2 15.4 L15.8 4.8 Q17 3.6 18.2 4.8 L19.2 5.8 Q20.4 7 19.2 8.2 L8.6 18.8 Z", "M14 6.6 L17.4 10"],
    "more": [dot(5.4, 12, 1.6), dot(12, 12, 1.6), dot(18.6, 12, 1.6)],
    "sort": ["M7.5 4.5 V19", "M4.2 15.8 L7.5 19.2 L10.8 15.8", "M16.5 19.5 V5", "M13.2 8.2 L16.5 4.8 L19.8 8.2"],
    "heart": [HEART],
    "heartFilled": ["f:" + HEART, HEART],
    "person": [circle(12, 8, 4), "M4.6 20.5 C5 16.4 8 14.4 12 14.4 C16 14.4 19 16.4 19.4 20.5"],
    "bell": ["M5.4 17 C6.8 15.4 6.8 13.6 6.8 10.6 C6.8 7.2 9 5 12 5 C15 5 17.2 7.2 17.2 10.6 C17.2 13.6 17.2 15.4 18.6 17 Z", "M12 5 V3", "M9.8 20 C10.6 21.2 13.4 21.2 14.2 20"],
    "clock": [circle(12, 12, 8.6), "M12 7 V12.3 L15.4 14.4"],
    "calendar": ["M4 8 Q4 6 6 6 H18 Q20 6 20 8 V18.2 Q20 20.2 18 20.2 H6 Q4 20.2 4 18.2 Z", "M4 10.6 H20", "M8.4 3.6 V7.6", "M15.6 3.6 V7.6"],
    "book": ["M12 6.4 C9.8 4.8 6.8 4.4 3.6 4.8 V18.4 C6.8 18 9.8 18.4 12 20 C14.2 18.4 17.2 18 20.4 18.4 V4.8 C17.2 4.4 14.2 4.8 12 6.4 Z", "M12 6.4 V20"],
    "flower": [circle(12, 12, 2.3), *[f"M12 9.7 C9.2 8 9.4 3.6 12 3 C14.6 3.6 14.8 8 12 9.7 Z".replace("M12", "M12") if a == 0 else ("R", a) for a in range(0, 360, 72)]],
    "thermometer": ["M9.4 13.4 V5.6 A2.6 2.6 0 0 1 14.6 5.6 V13.4 A4.6 4.6 0 1 1 9.4 13.4 Z", dot(12, 17, 1.9), "M12 16.6 V9.6"],
    "humidity": ["M8.2 8.4 C10.4 11.2 11.8 13.2 11.8 15.4 A3.7 3.7 0 0 1 4.4 15.4 C4.4 13.2 5.9 11.2 8.2 8.4 Z", "M16.4 3.4 C18.2 5.6 19.4 7.3 19.4 9 A3 3 0 0 1 13.4 9 C13.4 7.3 14.6 5.6 16.4 3.4 Z"],
    "warning": ["M12 3.8 L21 19.6 H3 Z", "M12 9.8 V14", dot(12, 16.8, 1.0)],
    "sprout": ["M12 21 V11.5", "M12 13.5 C7.6 13.8 4.4 11 4 6 C8.8 5.8 11.8 8.6 12 13.5 Z", "M12 11.4 C11.9 6.8 14.8 4 20 3.8 C20 8.6 16.8 11.5 12 11.4 Z"],
    "snooze": [circle(12, 13, 7.8), "M9.6 10.4 H14.4 L9.6 15.8 H14.4", "M3.4 6.6 L6.6 3.8", "M20.6 6.6 L17.4 3.8"],
    "pot": [POT],
    "swap": ["M4 8.4 H18.6", "M15.2 4.8 L18.8 8.4 L15.2 12", "M20 15.6 H5.4", "M8.8 12 L5.2 15.6 L8.8 19.2"],
    "undo": ["M4.4 9.4 H14.2 A5.2 5.2 0 0 1 14.2 19.8 H8.4", "M8.2 5.4 L4.2 9.4 L8.2 13.4"],
}


def lines(d):
    """Path -> list of (points, closed), with curves cut into short lines."""
    pen = RecordingPen(); parse_path(d, pen)
    out, pts = [], []
    for op, a in pen.value:
        if op == "moveTo":
            pts = [a[0]]
        elif op == "lineTo":
            pts.append(a[0])
        elif op == "curveTo":
            p0 = pts[-1]
            for i in range(1, 15):
                t = i / 14; u = 1 - t
                pts.append(tuple(u**3 * p0[k] + 3 * u * u * t * a[0][k] + 3 * u * t * t * a[1][k] + t**3 * a[2][k] for k in (0, 1)))
        elif op == "qCurveTo":
            p0 = pts[-1]
            for i in range(1, 9):
                t = i / 8; u = 1 - t
                pts.append(tuple(u * u * p0[k] + 2 * u * t * a[0][k] + t * t * a[1][k] for k in (0, 1)))
        elif op in ("closePath", "endPath"):
            out.append((pts, op == "closePath"))
    return out


def shape(paths):
    from shapely.affinity import rotate
    parts, first = [], None
    for p in paths:
        if isinstance(p, tuple):  # ("R", angle): the last drawn path, turned
            parts.append(rotate(first, p[1], origin=(12, 12))); continue
        fill = p.startswith("f:")
        for pts, closed in lines(p[2:] if fill else p):
            if closed:
                pts = pts + [pts[0]]
            g = Polygon(pts).buffer(0) if fill else LineString(pts).buffer(WEIGHT / 2, quad_segs=6)
            parts.append(g); first = g
    g = unary_union(parts).simplify(0.012)
    return list(g.geoms) if g.geom_type == "MultiPolygon" else [g]


def glyph(polys):
    pen = TTGlyphPen(None)
    for poly in polys:
        poly = orient(poly, 1)  # turns clockwise once y is flipped
        for ring in (poly.exterior, *poly.interiors):
            c = [(round(x * EM / 24), round((24 - y) * EM / 24)) for x, y in ring.coords[:-1]]
            pen.moveTo(c[0]); [pen.lineTo(q) for q in c[1:]]; pen.closePath()
    return pen.glyph()


shapes = {n: shape(p) for n, p in ICONS.items()}
codes = {n: 0xE000 + i for i, n in enumerate(ICONS)}
fb = FontBuilder(EM, isTTF=True)
fb.setupGlyphOrder([".notdef", *ICONS])
fb.setupCharacterMap({c: n for n, c in codes.items()})
fb.setupGlyf({".notdef": TTGlyphPen(None).glyph(), **{n: glyph(s) for n, s in shapes.items()}})
# The left bearing has to match the drawing, or it is shifted to start at 0.
fb.setupHorizontalMetrics({n: (EM, getattr(fb.font["glyf"][n], "xMin", 0)) for n in [".notdef", *ICONS]})
fb.setupHorizontalHeader(ascent=EM, descent=0)
fb.setupNameTable({"familyName": "ThicketIcons", "styleName": "Regular"})
fb.setupOS2(sTypoAscender=EM, sTypoDescender=0, usWinAscent=EM, usWinDescent=0)
fb.setupPost()
fb.font["head"].created = fb.font["head"].modified = 0
fb.font.recalcTimestamp = False
fb.save(ROOT / "assets/fonts/ThicketIcons.ttf")

dart = ["// Generated by tool/icons/build.py. Edit the drawings there, not this file.", "import 'package:flutter/widgets.dart';", "",
        "/// Thicket's own icons: one line weight, and the logo's leaf wherever a leaf", "/// is drawn.", "abstract final class ThicketIcons {", "  static const _font = 'ThicketIcons';", ""]
dart += [f"  static const {n} = IconData(0x{c:x}, fontFamily: _font);" for n, c in codes.items()]
(ROOT / "lib/styles/thicket_icons.dart").write_text("\n".join(dart) + "\n}\n", "utf8", newline="\n")

if len(sys.argv) > 1:
    from PIL import Image, ImageDraw
    cols = 9; cell = 110; n = len(shapes)
    im = Image.new("RGB", (cols * cell * 2, (n + cols - 1) // cols * cell * 2), "#E7EDE6"); d = ImageDraw.Draw(im)
    for i, (name, polys) in enumerate(shapes.items()):
        ox, oy = i % cols * cell * 2 + 38, i // cols * cell * 2 + 20
        for p in polys:
            f = lambda r: [(ox + x * 6, oy + y * 6) for x, y in r.coords]
            d.polygon(f(p.exterior), "#1F4A36"); [d.polygon(f(r), "#E7EDE6") for r in p.interiors]
        d.text((ox, oy + 155), name, "#14201A")
    im.resize((im.width // 2, im.height // 2), Image.LANCZOS).save(sys.argv[1])
print(len(ICONS), "icons")
