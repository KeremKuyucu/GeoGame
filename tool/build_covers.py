"""Oyun kapaklarını (assets/images/<oyun>.webp) uygulamanın kendi verisinden çizer.

    python tool/build_covers.py                  # hepsi
    python tool/build_covers.py flag borderline  # yalnızca bunlar

Stil: tek renk zemin, düz renkler, krem ana şekil, sarı ve mercan vurgu; altta ince
kalınlık ve yumuşak gölge. Parıltı, bulut, yazı yok.
Kartlar görseli yanlardan kırpar ve yazıyı alta koyar; ana nesne ortadaki üçte
ikide ve yukarıda durmalı. Zemin rengi, game_metadata.dart'taki oyun rengine yakındır.

findmap ve daily burada yok: aynı stilde yapay zekâya çizdirildiler, promptları
tool/cover_prompts.md içinde.
Gereken: Pillow.
"""
import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ASSETS = Path(__file__).resolve().parents[1] / "assets"
W, H, K = 1376, 768, 2  # K: kenar yumuşatma için büyük çizim katsayısı
SIZE = (W * K, H * K)
CREAM, YELLOW, CORAL = "#FFF3DA", "#FFC53D", "#FF6B5E"


# --- Renk ve harita verisi ---

def mix(color, other, t):
    a, b = (tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) for c in (color, other))
    return "#%02X%02X%02X" % tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def dark(color, t):
    return mix(color, "#000000", t)


def light(color, t):
    return mix(color, "#FFFFFF", t)


def rings(code):
    path = ASSETS / "geojson" / f"{code}.geojson"
    geo = json.loads(path.read_text("utf8"))["features"][0].get("geometry")
    if not geo:
        return []
    polys = [geo["coordinates"]] if geo["type"] == "Polygon" else geo["coordinates"]
    return [[(q[0], q[1]) for q in p[0]] for p in polys]


def mercator(lon, lat):
    lat = max(-80, min(83.5, lat))
    return math.radians(lon), math.log(math.tan(math.pi / 4 + math.radians(lat) / 2))


def map_view(lon, lat, span, at):
    """[lon, lat] noktasını [at] (0-1) konumuna koyan, [span] derece genişlikte harita."""
    s = W * K / math.radians(span)
    x0, y0 = mercator(lon, lat)

    def project(lo, la):
        x, y = mercator(lo, la)
        return W * K * at[0] + (x - x0) * s, H * K * at[1] - (y - y0) * s

    return project


def fit_shape(code, box, min_part):
    """Ülkeyi [box] (sol, üst, genişlik, yükseklik) içine sığdırır; küçük adaları atar."""
    parts = [[mercator(*q) for q in r] for r in rings(code)]
    size = lambda r: max(p[0] for p in r) - min(p[0] for p in r)
    main = max(parts, key=size)
    parts = [r for r in parts if size(r) > min_part * size(main)]
    xs, ys = [p[0] for r in parts for p in r], [p[1] for r in parts for p in r]
    left, top, w, h = (v * K for v in box)
    s = min(w / (max(xs) - min(xs)), h / (max(ys) - min(ys)))
    ox = left + (w - (max(xs) - min(xs)) * s) / 2 - min(xs) * s
    oy = top + (h - (max(ys) - min(ys)) * s) / 2 + max(ys) * s
    return [[(ox + x * s, oy - y * s) for x, y in r] for r in parts]


# --- Çizim araçları (maske: 0-255 arası tek kanallı resim) ---

def canvas(color):
    im = Image.new("RGB", SIZE, color)
    return im, ImageDraw.Draw(im)


def mask_of(polys):
    mask = Image.new("L", SIZE, 0)
    d = ImageDraw.Draw(mask)
    for p in polys:
        if len(p) > 2:
            d.polygon(p, fill=255)
    return mask


def blur(mask, r):
    return mask.filter(ImageFilter.GaussianBlur(r * K))


def cut(mask, level):
    return mask.point(lambda v: 255 if v > level else 0)


def smooth(mask, r):
    """Dar koylardaki çapakları temizler."""
    return cut(blur(mask, r), 127)


def moved(mask, x, y):
    out = Image.new("L", SIZE, 0)
    out.paste(mask, (round(x * K), round(y * K)))
    return out


def shadow(im, mask, bg, x=5, y=14, r=11, alpha=0.5):
    soft = blur(moved(mask, x, y), r).point(lambda v: int(v * alpha))
    im.paste(dark(bg, 0.72), (0, 0), soft)


def thicken(im, mask, color, depth):
    """Şeklin altına koyu bir kenar ekler; şekil hafifçe yükselmiş görünür."""
    for i in range(depth * K, 0, -1):
        im.paste(color, (0, 0), moved(mask, 0, i / K))


def lift(im, mask, color, bg, depth):
    shadow(im, mask, bg)
    thicken(im, mask, dark(color, 0.24), depth)
    im.paste(color, (0, 0), mask)


def dot(d, p, r, color):
    d.ellipse((p[0] - r * K, p[1] - r * K, p[0] + r * K, p[1] + r * K), fill=color)


def disc(c, r):
    mask = Image.new("L", SIZE, 0)
    dot(ImageDraw.Draw(mask), c, r, 255)
    return mask


def badge(im, c, r, color, bg):
    """Sağ altı koyu, gölgeli yuvarlak. [bg]: gölgenin düştüğü renk."""
    mask = disc(c, r)
    shadow(im, mask, bg, 3, 8, 8)
    im.paste(dark(color, 0.16), (0, 0), mask)
    lit = disc((c[0] - r * 0.13 * K, c[1] - r * 0.10 * K), r)
    im.paste(color, (0, 0), ImageChops.multiply(mask, lit))


def pin(im, tip, h):
    """Ucu [tip] noktasında, [h] yüksekliğinde mercan konum iğnesi."""
    r = h * 0.345
    cy = tip[1] - (h - r) * K
    ang = math.acos(r * K / (tip[1] - cy))  # uçtan daireye teğet
    dx, dy = r * K * math.sin(ang), r * K * math.cos(ang)

    def body(ox=0):
        x = tip[0] + ox
        mask = disc((x, cy), r)
        ImageDraw.Draw(mask).polygon([(x - dx, cy + dy), (x + dx, cy + dy), tip], fill=255)
        return mask

    ground = Image.new("L", SIZE, 0)
    ImageDraw.Draw(ground).ellipse((tip[0] - h * 0.17 * K, tip[1] - h * 0.03 * K,
                                    tip[0] + h * 0.17 * K, tip[1] + h * 0.04 * K), fill=150)
    im.paste("#1B1B1B", (0, 0), blur(ground, h * 0.02))
    im.paste(dark(CORAL, 0.17), (0, 0), body())
    im.paste(CORAL, (0, 0), ImageChops.multiply(body(), body(-r * 0.22 * K)))
    dot(ImageDraw.Draw(im), (tip[0], cy), r * 0.48, CREAM)


def stroke(im, pts, width, color):
    d = ImageDraw.Draw(im)
    pts = [(x * K, y * K) for x, y in pts]
    d.line(pts, fill=color, width=width * K, joint="curve")
    for p in pts:
        dot(d, p, width / 2, color)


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


def world(bg, project, colors):
    """Zemin renginin açık tonunda harita; [colors] içindeki ülkeler öne çıkar."""
    im, d = canvas(bg)
    for path in sorted((ASSETS / "geojson").glob("*.geojson")):
        for ring in rings(path.stem):
            pts = [project(*q) for q in ring]
            xs, ys = [p[0] for p in pts], [p[1] for p in pts]
            if len(pts) < 3 or max(xs) < 0 or min(xs) > W * K or max(ys) < 0 or min(ys) > H * K:
                continue
            d.polygon(pts, fill=light(bg, 0.16), outline=light(bg, 0.36), width=2 * K)

    shapes = {c: [[project(*q) for q in r] for r in rings(c) if len(r) > 2] for c in colors}
    masks = {c: smooth(mask_of(s), 1) for c, s in shapes.items()}
    union = Image.new("L", SIZE, 0)
    for mask in masks.values():
        union = ImageChops.lighter(union, mask)
    shadow(im, union, bg)
    for code, mask in masks.items():
        thicken(im, mask, dark(colors[code], 0.24), 7)
    for code, mask in masks.items():
        im.paste(colors[code], (0, 0), mask)
    if len(colors) > 1:
        for pts in (p for s in shapes.values() for p in s):
            d.line(pts + pts[:1], fill=dark(bg, 0.05), width=3 * K, joint="curve")
    return im, d


# --- Kapaklar ---

def capital():
    project = map_view(2.6, 46.75, 36, (0.5, 0.38))
    im, d = world("#6A1B9A", project, {"fra": CREAM})
    paris = project(2.35, 48.86)
    badge(im, paris, 70, CORAL, "#8A7A60")
    star(d, (paris[0] - 3 * K, paris[1] - K), 47, YELLOW)
    return im


def flag():
    bg = "#2E7D32"
    im, _ = canvas(bg)
    rows = [["de", "br", "jp", "ca"], ["gr", "tr", "za", "kr"], ["in", "se", "jm", "gb"]]
    fw, fh, gap = 430 * K, 287 * K, 34 * K
    layer = Image.new("RGBA", (int(W * K * 1.5), int(H * K * 1.7)), (0, 0, 0, 0))
    mask = Image.new("L", (fw, fh), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, fw - 1, fh - 1), 30 * K, fill=255)
    for r, row in enumerate(rows):
        for c, code in enumerate(row):
            f = Image.open(ASSETS / "flags" / f"{code}.webp").convert("RGB")
            s = max(fw / f.width, fh / f.height)
            f = f.resize((math.ceil(f.width * s), math.ceil(f.height * s)), Image.LANCZOS)
            l, t = (f.width - fw) // 2, (f.height - fh) // 2
            f = f.crop((l, t, l + fw, t + fh))
            x = layer.width // 2 + int((c - 1.5) * (fw + gap)) - fw // 2 + (r - 1) * 90 * K
            y = layer.height // 2 + (r - 1) * (fh + gap) - fh // 2 - 90 * K
            edge = Image.blend(f, Image.new("RGB", f.size, "black"), 0.3)
            for i in range(9 * K, 0, -2):
                layer.paste(edge, (x, y + i), mask)
            layer.paste(f, (x, y), mask)
    layer = layer.rotate(8, Image.BICUBIC)
    at = ((W * K - layer.width) // 2, (H * K - layer.height) // 2)
    cards = Image.new("L", SIZE, 0)
    cards.paste(layer.getchannel("A"), at)
    shadow(im, cards, bg, r=10, alpha=0.55)
    im.paste(layer, at, layer)
    return im


def distance():
    project = map_view(10.2, 42.5, 60, (0.5, 0.41))
    im, d = world("#1565C0", project, {"esp": CREAM, "rou": CREAM})
    a, b = project(-3.7, 40.4), project(25.0, 45.6)
    c = ((a[0] + b[0]) / 2, a[1] - 470 * K)
    arc = [((1 - t) ** 2 * a[0] + 2 * t * (1 - t) * c[0] + t * t * b[0],
            (1 - t) ** 2 * a[1] + 2 * t * (1 - t) * c[1] + t * t * b[1])
           for t in (i / 2000 for i in range(1860))]  # sonu iğnenin arkasında kalır
    dashed(d, arc, "white", 14, 11)
    badge(im, a, 27, YELLOW, "#8A7A60")
    dot(d, a, 10, CREAM)
    pin(im, b, 165)
    return im


def borderline():
    bg, fill = "#283593", "#4A5BD0"
    im, _ = canvas(bg)
    soft = blur(smooth(mask_of(fit_shape("tur", (303, 105, 770, 390), 0.03)), 2), 7.5)
    outer, inner = cut(soft, 35), cut(soft, 218)
    shadow(im, outer, bg, 6, 18, 13, 0.6)
    thicken(im, outer, dark(YELLOW, 0.28), 10)
    im.paste(YELLOW, (0, 0), outer)
    im.paste(dark(fill, 0.22), (0, 0), inner)
    im.paste(fill, (0, 0), ImageChops.multiply(inner, moved(inner, 0, 8)))
    return im


def borderpath():
    line = "#6E1B03"
    project = map_view(10.5, 16, 78, (0.5, 0.45))
    im, d = world("#BF360C", project,
                  {"sen": YELLOW, "mli": CREAM, "ner": CREAM, "tcd": CREAM, "sdn": YELLOW})
    stops = [project(*p) for p in
             [(-14.6, 14.6), (-2.5, 17.8), (9.5, 17), (18.6, 14.8), (30, 14.6)]]
    dashed(d, segments(stops), line, 13, 19)
    for p in stops[:-1]:
        dot(d, p, 22, line)
        dot(d, p, 11, "white")
    pin(im, stops[-1], 165)
    return im


def coatofarms():
    bg = "#A87400"
    im, _ = canvas(bg)
    for code, cx, h in (("de", 425, 350), ("cz", 951, 350), ("fi", 688, 460)):
        arms = Image.open(ASSETS / "coat_of_arms" / f"{code}.webp").convert("RGBA")
        arms = arms.resize((arms.width * h * K // arms.height, h * K), Image.LANCZOS)
        at = (cx * K - arms.width // 2, (285 - h // 2) * K)
        mask = Image.new("L", SIZE, 0)
        mask.paste(arms.getchannel("A"), at)
        lift(im, cut(blur(mask, 5), 22), CREAM, bg, 8)
        im.paste(arms, at, arms)
    return im


def higherlower():
    """İki ülke aynı ölçekte: alanları gerçekten bu oranda."""
    bg = "#AD1457"
    im, _ = canvas(bg)
    scale = 12.2  # derece başına piksel
    for code, lon0, lat0, x, color in (("aus", 134, -27, 432, CREAM), ("mex", -102, 24, 992, YELLOW)):
        parts = [[((x + (lo - lon0) * math.cos(math.radians(la)) * scale) * K,
                   (285 - (la - lat0) * scale) * K) for lo, la in r] for r in rings(code)]
        # Küçük adalar ve uzaktaki Macquarie Adası kartta leke gibi duruyor.
        parts = [p for p in parts if max(q[0] for q in p) - min(q[0] for q in p) > 8 * K
                 and max(q[1] for q in p) < 560 * K]
        lift(im, smooth(mask_of(parts), 1), color, bg, 9)
    badge(im, (744 * K, 285 * K), 66, CORAL, bg)
    stroke(im, [(726, 253), (762, 285), (726, 317)], 18, CREAM)
    return im


def notneighbor():
    project = map_view(10.5, 47.6, 72, (0.5, 0.425))
    near = {c: CREAM for c in
            ("fra", "bel", "nld", "lux", "dnk", "pol", "cze", "aut", "che")}
    im, _ = world("#00695C", project, {**near, "deu": YELLOW, "ita": CORAL})
    x, y = project(12.4, 43.0)
    badge(im, (x, y), 36, CREAM, "#7A2A22")
    x, y = x / K, y / K
    for e in (1, -1):
        stroke(im, [(x - 13, y - 13 * e), (x + 13, y + 13 * e)], 11, CORAL)
    return im


COVERS = {f.__name__: f for f in (capital, flag, distance, borderline, borderpath,
                                  coatofarms, higherlower, notneighbor)}

if __name__ == "__main__":
    names = sys.argv[1:] or list(COVERS)
    for name in names:
        out = ASSETS / "images" / f"{name}.webp"
        COVERS[name]().resize((W, H), Image.LANCZOS).save(out, quality=88, method=6)
        print(f"{out.name}: {out.stat().st_size // 1024} KB")
