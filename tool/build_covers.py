"""Oyun kapaklarını (assets/images/<oyun>.webp) uygulamanın kendi verisinden çizer.

    python tool/build_covers.py                  # hepsi
    python tool/build_covers.py flag borderline  # yalnızca bunlar

Stil: tek renk zemin, düz renkler, krem ve sarı vurgu; gölge, parıltı, bulut yok.
Kartlar görseli yanlardan kırpar ve yazıyı alta koyar; ana nesne ortadaki üçte
ikide ve yukarıda durmalı. Zemin rengi, game_metadata.dart'taki oyun rengine yakındır.
Gereken: Pillow.
"""
import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ASSETS = Path(__file__).resolve().parents[1] / "assets"
W, H, K = 1376, 768, 2  # K: kenar yumuşatma için büyük çizim katsayısı
CREAM, YELLOW, RED = "#FFF3DA", "#FFC53D", "#FF6B5E"


def rings(code):
    path = ASSETS / "geojson" / f"{code}.geojson"
    geo = json.loads(path.read_text("utf8"))["features"][0].get("geometry")
    if not geo:
        return []
    polys = [geo["coordinates"]] if geo["type"] == "Polygon" else geo["coordinates"]
    return [[(q[0], q[1]) for q in p[0]] for p in polys]


ALL = sorted(p.stem for p in (ASSETS / "geojson").glob("*.geojson"))


def mercator(lon, lat):
    lat = max(-80, min(83.5, lat))
    return math.radians(lon), math.log(math.tan(math.pi / 4 + math.radians(lat) / 2))


def canvas(color):
    im = Image.new("RGB", (W * K, H * K), color)
    return im, ImageDraw.Draw(im)


def dot(d, p, r, color):
    d.ellipse((p[0] - r * K, p[1] - r * K, p[0] + r * K, p[1] + r * K), fill=color)


def map_view(lon, lat, span, at):
    """[lon, lat] noktasını [at] (0-1) konumuna koyan, [span] derece genişlikte harita."""
    s = W * K / math.radians(span)
    x0, y0 = mercator(lon, lat)

    def project(lo, la):
        x, y = mercator(lo, la)
        return W * K * at[0] + (x - x0) * s, H * K * at[1] - (y - y0) * s

    return project


def draw_map(d, project, land, line, colors, skip=()):
    for code in sorted((c for c in ALL if c not in skip), key=lambda c: c in colors):
        for ring in rings(code):
            pts = [project(*q) for q in ring]
            xs, ys = [p[0] for p in pts], [p[1] for p in pts]
            if len(pts) < 3 or max(xs) < 0 or min(xs) > W * K or max(ys) < 0 or min(ys) > H * K:
                continue
            d.polygon(pts, fill=colors.get(code, land), outline=line, width=2 * K)


def shape(code, box, project=mercator, min_part=0.05):
    """Ülkeyi [box] (sol, üst, genişlik, yükseklik) içine sığdırır; küçük adaları atar."""
    parts = [[project(*q) for q in r] for r in rings(code)]
    size = lambda r: max(p[0] for p in r) - min(p[0] for p in r)
    main = max(parts, key=size)
    cx = sum(p[0] for p in main) / len(main)
    parts = [r for r in parts if size(r) > min_part * size(main)
             and abs(r[0][0] - cx) < size(main)]
    xs, ys = [p[0] for r in parts for p in r], [p[1] for r in parts for p in r]
    left, top, w, h = (v * K for v in box)
    s = min(w / (max(xs) - min(xs)), h / (max(ys) - min(ys)))
    ox = left + (w - (max(xs) - min(xs)) * s) / 2 - min(xs) * s
    oy = top + (h - (max(ys) - min(ys)) * s) / 2 + max(ys) * s
    to = lambda p: (ox + p[0] * s, oy - p[1] * s)
    return [[to(p) for p in r] for r in parts], lambda lo, la: to(project(lo, la))


def outline(im, parts, color, width, fill):
    """Şekli yumuşatıp çizer; dar koylar çizgide çapak bırakmaz."""
    mask = Image.new("L", im.size, 0)
    for pts in parts:
        ImageDraw.Draw(mask).polygon(pts, fill=255)
    blur = lambda m, r: m.filter(ImageFilter.GaussianBlur(r * K))
    clean = blur(mask, 2).point(lambda v: 255 if v > 127 else 0)
    soft = blur(clean, width / 2)
    im.paste(color, (0, 0), soft.point(lambda v: 255 if v > 40 else 0))
    im.paste(fill, (0, 0), soft.point(lambda v: 255 if v > 215 else 0))


def dashed(d, pts, color, width, dashes):
    lengths = [0]
    for a, b in zip(pts, pts[1:]):
        lengths.append(lengths[-1] + math.dist(a, b))
    step = lengths[-1] / dashes
    for p, l in zip(pts, lengths):
        if 0.22 < (l % step) / step < 0.78:
            dot(d, p, width / 2, color)


def segments(points, n=600):
    return [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n)
            for a, b in zip(points, points[1:]) for i in range(n)]


def star(d, c, r, color):
    d.polygon([(c[0] + math.sin(i * math.pi / 5) * r * K * (1 if i % 2 == 0 else 0.45),
                c[1] - math.cos(i * math.pi / 5) * r * K * (1 if i % 2 == 0 else 0.45))
               for i in range(10)], fill=color)


def flag():
    im, _ = canvas("#1F6B2B")
    rows = [["de", "br", "jp", "ca"], ["gr", "tr", "za", "kr"], ["in", "se", "jm", "gb"]]
    fw, fh, gap = 470 * K, 313 * K, 26 * K
    layer = Image.new("RGBA", (int(W * K * 1.5), int(H * K * 1.7)), (0, 0, 0, 0))
    mask = Image.new("L", (fw, fh), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, fw - 1, fh - 1), 30 * K, fill=255)
    for r, row in enumerate(rows):
        for c, code in enumerate(row):
            f = Image.open(ASSETS / "flags" / f"{code}.webp").convert("RGB")
            s = max(fw / f.width, fh / f.height)
            f = f.resize((math.ceil(f.width * s), math.ceil(f.height * s)), Image.LANCZOS)
            l, t = (f.width - fw) // 2, (f.height - fh) // 2
            x = layer.width // 2 + int((c - 1.5) * (fw + gap)) - fw // 2 + (r - 1) * 90 * K
            y = layer.height // 2 + (r - 1) * (fh + gap) - fh // 2 - 70 * K
            layer.paste(f.crop((l, t, l + fw, t + fh)), (x, y), mask)
    layer = layer.rotate(8, Image.BICUBIC)
    im.paste(layer, ((W * K - layer.width) // 2, (H * K - layer.height) // 2), layer)
    return im


def borderline():
    im, _ = canvas("#26348F")
    parts, _ = shape("tur", (333, 125, 710, 360), min_part=0.03)
    outline(im, parts, YELLOW, 12, "#3B4DBA")
    return im


def distance():
    im, d = canvas("#1560B8")
    project = map_view(10.2, 42.5, 64, (0.5, 0.39))
    draw_map(d, project, "#2B77D0", "#1560B8", {"esp": YELLOW, "rou": YELLOW})
    a, b = project(-3.7, 40.4), project(26.1, 44.4)
    c = ((a[0] + b[0]) / 2, a[1] - 440 * K)
    arc = [((1 - t) ** 2 * a[0] + 2 * t * (1 - t) * c[0] + t * t * b[0],
            (1 - t) ** 2 * a[1] + 2 * t * (1 - t) * c[1] + t * t * b[1])
           for t in (i / 2000 for i in range(2001))]
    dashed(d, arc, "white", 13, 13)
    for p in (a, b):
        dot(d, p, 22, "#0C3F80")
        dot(d, p, 11, "white")
    return im


def capital():
    im, d = canvas("#6A1B9A")
    parts, at = shape("fra", (408, 45, 560, 540), min_part=0.05)
    for pts in parts:
        d.polygon(pts, fill=CREAM)
    paris = at(2.35, 48.86)
    dot(d, paris, 66, "#6A1B9A")
    star(d, paris, 50, YELLOW)
    return im


def borderpath():
    im, d = canvas("#BF360C")
    project = map_view(10.5, 16, 90, (0.5, 0.42))
    draw_map(d, project, "#D4552B", "#BF360C",
             {"sen": YELLOW, "mli": CREAM, "ner": CREAM, "tcd": CREAM, "sdn": YELLOW})
    stops = [project(*p) for p in
             [(-14.6, 14.6), (-2.5, 17.8), (9.5, 17), (18.6, 14.8), (30, 15.6)]]
    dashed(d, segments(stops), "#7A1F04", 13, 19)
    for p in stops:
        dot(d, p, 22, "#7A1F04")
        dot(d, p, 11, "white")
    return im


def findmap():
    im, d = canvas("#00838F")
    project = map_view(20, 27, 290, (0.5, 0.485))
    draw_map(d, project, "#33A3AC", "#00838F", {"egy": CREAM}, skip=("ata",))
    tip = project(29.5, 26.8)
    r, cy = 88 * K, tip[1] - 235 * K
    ang = math.acos(r / (tip[1] - cy))  # uçtan daireye teğet
    dx, dy = r * math.sin(ang), r * math.cos(ang)
    d.polygon([(tip[0] - dx, cy + dy), (tip[0] + dx, cy + dy), tip], fill=YELLOW)
    dot(d, (tip[0], cy), 88, YELLOW)
    dot(d, (tip[0], cy), 36, "#005F68")
    return im


def coatofarms():
    im, _ = canvas("#8D6200")
    arms = Image.open(ASSETS / "coat_of_arms" / "fi.webp").convert("RGBA")
    h = 480 * K
    arms = arms.resize((arms.width * h // arms.height, h), Image.LANCZOS)
    im.paste(arms, ((W * K - arms.width) // 2, 40 * K), arms)
    return im


def higherlower():
    """İki ülke aynı ölçekte: alanları gerçekten bu oranda."""
    im, d = canvas("#AD1457")
    scale = 10.2  # derece başına piksel
    for code, lon0, lat0, x, y, color in (
            ("bra", -53, -14, 465, 290, CREAM), ("mex", -102, 24, 975, 290, YELLOW)):
        for ring in rings(code):
            pts = [((x + (lo - lon0) * math.cos(math.radians(la)) * scale) * K,
                    (y - (la - lat0) * scale) * K) for lo, la in ring]
            d.polygon(pts, fill=color)
    d.line([(715 * K, 235 * K), (795 * K, 290 * K), (715 * K, 345 * K)],
           fill="white", width=26 * K, joint="curve")
    for p in ((715, 235), (795, 290), (715, 345)):
        dot(d, (p[0] * K, p[1] * K), 13, "white")
    return im


def notneighbor():
    im, d = canvas("#00695C")
    near = {c: CREAM for c in
            ("fra", "bel", "nld", "lux", "dnk", "pol", "cze", "aut", "che")}
    draw_map(d, map_view(10.5, 47.2, 56, (0.5, 0.42)), "#1E8375", "#00695C",
             {**near, "deu": YELLOW, "ita": RED})
    return im


def daily():
    im, d = canvas("#6200EE")
    x0, y0, x1, y1 = (v * K for v in (463, 58, 913, 508))
    d.rounded_rectangle((x0, y0, x1, y1), 48 * K, fill=CREAM)
    d.rounded_rectangle((x0, y0, x1, y0 + 130 * K), 48 * K, fill=YELLOW)
    d.rectangle((x0, y0 + 82 * K, x1, y0 + 130 * K), fill=CREAM)
    d.rectangle((x0, y0 + 50 * K, x1, y0 + 82 * K), fill=YELLOW)
    for x in (563, 813):
        d.rounded_rectangle(((x - 14) * K, 28 * K, (x + 14) * K, 106 * K), 14 * K, fill="#3A0091")
    c, r = (688 * K, 324 * K), 158 * K
    dot(d, c, 158, "#6200EE")
    lon0, lat0 = math.radians(18), math.radians(22)
    for code in ALL:
        for ring in rings(code):
            pts, seen = [], False
            for lo, la in ring:
                lo, la = math.radians(lo) - lon0, math.radians(la)
                x = math.cos(la) * math.sin(lo)
                y = math.cos(lat0) * math.sin(la) - math.sin(lat0) * math.cos(la) * math.cos(lo)
                z = math.sin(lat0) * math.sin(la) + math.cos(lat0) * math.cos(la) * math.cos(lo)
                if z < 0:  # arka yüzdeki noktaları kürenin kenarına taşı
                    n = math.hypot(x, y) or 1
                    x, y = x / n, y / n
                else:
                    seen = True
                pts.append((c[0] + x * r, c[1] - y * r))
            if seen and len(pts) > 2:
                d.polygon(pts, fill="#B794F6")
    return im


COVERS = {f.__name__: f for f in (capital, flag, distance, borderline, borderpath, findmap,
                                  coatofarms, higherlower, notneighbor, daily)}

if __name__ == "__main__":
    names = sys.argv[1:] or list(COVERS)
    for name in names:
        out = ASSETS / "images" / f"{name}.webp"
        COVERS[name]().resize((W, H), Image.LANCZOS).save(out, quality=88, method=6)
        print(f"{out.name}: {out.stat().st_size // 1024} KB")
