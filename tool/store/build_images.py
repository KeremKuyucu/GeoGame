"""Play Store görsellerini üretir.

    python tool/store/build_images.py                     # tr ve en
    python tool/store/build_images.py --langs tr,en,de    # başka diller
    python tool/store/build_images.py --no-capture        # ekranları yeniden çekme
    python tool/store/build_images.py clean a.png b.png   # telefon ekran
                                                          # görüntüsünü temizle
    python tool/store/build_images.py screenshots         # store/screenshots'ı
                                                          # yenile (README)
    python tool/store/build_images.py site                # web sitesi için
                                                          # 1920x1080 tanıtım resmi

Akış: capture_test.dart uygulamanın gerçek ekranlarını çeker, bu betik onları
8 parçalık tek bir panoramaya yerleştirir ve 1080x1920 parçalara keser. Böylece
renkler ve nesneler bir görselden diğerine kesintisiz akar.

Yazılar captions.json içinde. Çıktı: store/images/<dil>/1.png ... 8.png ve
feature_graphic.png (1024x500). Gerekenler: Chrome veya Edge, Pillow, Flutter.
"""
import argparse
import html
import json
import math
import os
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SHOTS = ROOT / "build/store/shots"
OUT = ROOT / "store/images"
CAPTIONS = json.loads((Path(__file__).parent / "captions.json").read_text("utf8"))
W, H, N = 1080, 1920, 8
SHOT_W, SHOT_H = 1200, 2580


def save(im, path):
    """Görüntü aynıysa dosyaya dokunmaz; git ve Play gereksiz değişiklik görmez."""
    im = im.convert("RGB")
    if path.exists():
        with Image.open(path) as old:
            if old.size == im.size and old.convert("RGB").tobytes() == im.tobytes():
                return
    im.save(path)


# ---------------------------------------------------------------- temizleme
def clean(paths, top, bottom):
    """Durum çubuğunu ve alttaki gezinme çubuğunu keser; aslına dokunmaz."""
    for p in map(Path, paths):
        im = Image.open(p).convert("RGB")
        w, h = im.size
        cut_top = round(h * 0.0567) if top is None else top
        cut_bottom = bottom
        if cut_bottom is None:
            # Gezinme çubuğu: kenar pikselleri alttan yukarı aynı kalan şerit.
            edge, cut_bottom = im.getpixel((2, h - 1)), 0
            while cut_bottom < h * 0.08 and im.getpixel((2, h - 1 - cut_bottom)) == edge:
                cut_bottom += 1
            if cut_bottom >= h * 0.08:  # çubuk değil, düz arka plan
                cut_bottom = 0
        out = p.with_name(p.stem + "_clean.png")
        im.crop((0, cut_top, w, h - cut_bottom)).save(out)
        print(f"{p.name}: üst {cut_top}px, alt {cut_bottom}px kesildi -> {out}")


# ---------------------------------------------------------------- yakalama
def capture(langs, groups=("lobby", "quiz", "geo")):
    flutter = shutil.which("flutter")
    if not flutter:
        sys.exit("flutter bulunamadı (PATH).")
    env = dict(os.environ)

    def run(scenes):
        return scenes, subprocess.run(
            [flutter, "test", "--no-pub", "tool/store/capture_test.dart",
             f"--dart-define=LANGS={','.join(langs)}",
             f"--dart-define=SCENES={scenes}"],
            cwd=ROOT, env=env, capture_output=True, text=True,
            encoding="utf8", errors="replace")

    with ThreadPoolExecutor(3) as pool:
        for scenes, r in pool.map(run, groups):
            if r.returncode:
                print(r.stdout[-3000:], r.stderr[-1000:])
                sys.exit(f"Ekranlar çekilemedi: {scenes}")
            print("çekildi:", scenes)


# README ve play_store_mockups.html bu dosya adlarını kullanır.
SCREENSHOTS = {
    "lobby": "mainlobi", "leaderboard": "leaderboard", "profile": "profile", "settings": "settings",
    **{g: g + "_game" for g in ("flag", "capital", "coatofarms", "borderline", "borderpath",
                                "distance", "findmap")},
}


def screenshots(lang):
    """store/screenshots içindeki düz ekran görüntülerini yeniler."""
    capture([lang], ("lobby,profile", "quiz", "geo"))
    for shot, name in SCREENSHOTS.items():
        save(Image.open(SHOTS / lang / f"{shot}.png"), ROOT / f"store/screenshots/{name}.png")
        print("yenilendi:", name)


# ---------------------------------------------------------------- HTML yardımcıları
def uri(p):
    return Path(p).resolve().as_uri()


def css(**k):
    return ";".join(f"{a.replace('_', '-')}:{v}" for a, v in k.items())


class Shots:
    def __init__(self, lang):
        self.dir = SHOTS / lang
        self.rects = {}
        for f in self.dir.glob("rects_*.json"):
            self.rects.update(json.loads(f.read_text("utf8")))

    def phone(self, name, x, y, w, rot=0, clip=""):
        """Telefon çerçevesi içinde ekran. x, y: sol üst; w: dış genişlik."""
        b = w * 0.026
        h = (w - 2 * b) * SHOT_H / SHOT_W + 2 * b
        return (
            f'<div class="phone" style="left:{x}px;top:{y}px;width:{w}px;height:{h}px;'
            f'border-radius:{w * .135}px;transform:rotate({rot}deg);{clip}">'
            f'<div style="position:absolute;inset:{b}px;border-radius:{w * .112}px;'
            f'background:url({uri(self.dir / (name + ".png"))}) 0 0/100% 100%"></div>'
            f'<i style="left:50%;top:{b + w * .022}px;width:{w * .036}px;height:{w * .036}px;'
            f'margin-left:{-w * .018}px"></i></div>'
        )

    def cut(self, name, part, x, y, w, rot=0, i=0, radius=16, trim=0):
        """Ekrandaki tek bir parçayı kesip havada duran kart yapar."""
        rx, ry, rw, rh = self.rects[name][part][i]
        rh -= trim
        s = w / rw
        return (
            f'<div class="cut" style="left:{x}px;top:{y}px;width:{w}px;height:{rh * s}px;'
            f"border-radius:{radius * 3 * s}px;transform:rotate({rot}deg);"
            f"background:url({uri(self.dir / (name + '.png'))}) "
            f'{-rx * s}px {-ry * s}px/{SHOT_W * s}px {SHOT_H * s}px"></div>'
        )

    def height(self, name, part, w, i=0):
        _, _, rw, rh = self.rects[name][part][i]
        return rh * w / rw


def flag(iso, x, y, w, rot):
    return (f'<img class="flag" src="{uri(ROOT / f"assets/flags/{iso}.webp")}" '
            f'style="left:{x}px;top:{y}px;width:{w}px;transform:rotate({rot}deg)">')


def silhouette(iso3, x, y, size, color, rot=0):
    """Ülke sınırından SVG çizer; uzaktaki küçük adaları atar."""
    data = json.loads((ROOT / f"assets/geojson/{iso3}.geojson").read_text("utf8"))
    rings = []
    for f in data["features"]:
        g = f["geometry"]
        polys = g["coordinates"] if g["type"] == "MultiPolygon" else [g["coordinates"]]
        rings += [p[0] for p in polys]
    lat = sum(p[1] for p in max(rings, key=len)) / len(max(rings, key=len))
    k = math.cos(math.radians(lat))
    rings = [[(a * k, -b) for a, b, *_ in r] for r in rings]
    area = lambda r: abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(r, r[1:]))) / 2
    big = max(map(area, rings))
    rings = [r for r in rings if area(r) > big * 0.01]
    xs = [p[0] for r in rings for p in r]
    ys = [p[1] for r in rings for p in r]
    s = 1000 / max(max(xs) - min(xs), max(ys) - min(ys))
    d = "".join("M" + "L".join(f"{(a - min(xs)) * s:.1f} {(b - min(ys)) * s:.1f}"
                               for a, b in r) + "Z" for r in rings)
    vw, vh = (max(xs) - min(xs)) * s, (max(ys) - min(ys)) * s
    return (f'<svg style="left:{x}px;top:{y}px;width:{size * vw / 1000}px;'
            f'transform:rotate({rot}deg)" viewBox="0 0 {vw:.0f} {vh:.0f}">'
            f'<path d="{d}" fill="{color}"/></svg>')


def head(n, text, color="#fff", sub="", top=110, height=350, clip=""):
    s = f'<p style="color:{color}">{html.escape(sub)}</p>' if sub else ""
    return (f'<div class="head" data-h="{height}" style="left:{n * W + 70}px;top:{top}px;'
            f'{clip}"><h1 style="color:{color}">{html.escape(text)}</h1>{s}</div>')


def ground():
    """Renk bölgeleri; sınırları görsel kenarlarının iki yanında kıvrılır."""
    colors = ["#160843", "#23753A", "#007C89", "#1560BD", "#BF360C", "#F7E3B0", "#DADDF8"]
    out = [f'<rect width="{W * N}" height="{H}" fill="{colors[0]}"/>']
    for i, c in enumerate(colors[1:], 1):
        x, d = i * W, 70 if i % 2 else -70
        out.append(f'<path fill="{c}" d="M{x + d} 0C{x - d * 2.2} {H * .33} {x + d * 2.2} '
                   f'{H * .66} {x - d} {H}H{W * N}V0Z"/>')
    x = 7 * W
    out.append(f'<path fill="#FFF" d="M{x} 0H{x + W}V{H}H{x}Z"/>')
    out.append(f'<path fill="#14101F" d="M{x + 700} 0H{x + W}V{H}H{x + 380}Z"/>')
    return f'<svg style="left:0;top:0" width="{W * N}" height="{H}">{"".join(out)}</svg>'


STYLE = """
@font-face{font-family:R;font-weight:900;src:url(%(black)s)}
@font-face{font-family:R;font-weight:500;src:url(%(medium)s)}
@font-face{font-family:N;font-weight:200 1000;src:url(%(heading)s)}
*{margin:0;box-sizing:border-box}
html,body{overflow:hidden;background:#160843}
body{position:relative;font-family:R}
body *{position:absolute}
.head{width:940px;text-align:center}
.head>*,.brand>*{position:static}
h1{font-family:N;font-weight:900;font-size:112px;line-height:1.04;letter-spacing:-.022em;text-wrap:balance}
p{font-weight:500;font-size:44px;margin-top:26px;opacity:.86;text-wrap:balance}
.phone{background:#0B0B10;box-shadow:0 0 0 3px #3b3b46,0 50px 90px rgba(0,0,0,.42)}
.phone i{background:#0B0B10;border-radius:50%%}
.cut{box-shadow:0 28px 60px rgba(0,0,0,.34)}
.flag{border-radius:12px;box-shadow:0 22px 44px rgba(0,0,0,.34)}
.clip{overflow:hidden;top:0;height:1920px;width:1080px}
.brand{font-family:N;display:flex;align-items:center;gap:20px;color:#fff;font-weight:900;letter-spacing:.09em}
"""
FIT = """<script>document.fonts.ready.then(()=>{for(const b of document.querySelectorAll('.head')){
const h=b.querySelector('h1');let s=parseFloat(getComputedStyle(h).fontSize);
while(s>50&&(b.offsetHeight>+b.dataset.h||h.scrollWidth>h.clientWidth))h.style.fontSize=(s-=2)+'px'}})</script>"""


def panorama(lang):
    t, s = CAPTIONS[lang], Shots(lang)
    logo = uri(ROOT / "assets/images/logo.webp")
    p = [ground()]

    # 1: açılış
    p.append(f'<div class="brand" style="left:0;top:100px;width:{W}px;justify-content:center;'
             'font-size:52px">GEOGAME</div>')
    p.append(f'<img src="{logo}" style="left:300px;top:440px;width:1000px;'
             'mask:radial-gradient(circle closest-side,#000 72%,transparent 98%)">')
    p.append(head(0, t["hero"], sub=t["hero_sub"], top=195, height=420))
    p.append(s.phone("lobby", 70, 930, 650, -9))

    # 2: bayraklar telefonun arkasından fışkırır
    x = W
    p += [flag("jp", x + 20, 640, 270, -16), flag("ca", x + 60, 900, 290, -9),
          flag("za", x - 30, 1180, 300, 8), flag("kr", x + 30, 1480, 270, -12),
          flag("mx", x + 790, 600, 280, 13), flag("gb", x + 800, 850, 300, -6),
          flag("in", x + 820, 1330, 280, 12), flag("tr", x + 770, 1600, 290, -8)]
    p.append(head(1, t["flag"]))
    p.append(s.phone("flag", x + 200, 540, 680))
    p.append(s.cut("flag", "options", x + 520, 1640, 480, -5, i=1))

    # 3: harita ve büyüteç
    x = 2 * W
    p.append(head(2, t["findmap"]))
    p.append(s.phone("findmap", x + 60, 560, 720, -5))
    z, cx, cy = 1.55, 770, 1500  # büyütme ve Mısır'ın ekrandaki yeri
    p.append(f'<div style="left:{x + 500}px;top:1090px;width:560px;height:560px;border-radius:50%;'
             'border:26px solid #fff;box-shadow:0 40px 80px rgba(0,0,0,.4);'
             f'background:url({uri(s.dir / "findmap.png")}) {254 - cx * z}px {254 - cy * z}px/'
             f'{SHOT_W * z}px"></div>')
    p.append(f'<svg style="left:{x + 705}px;top:1140px;width:150px" viewBox="0 0 24 34">'
             '<path fill="#E53935" d="M12 0a12 12 0 0 0-12 12c0 9 12 22 12 22s12-13 12-22'
             'A12 12 0 0 0 12 0z"/><circle cx="12" cy="12" r="5" fill="#fff"/></svg>')

    # 4: hedefe yaklaşan tahminler
    x = 3 * W
    p.append(head(3, t["distance"]))
    p.append(f'<svg style="left:{x}px;top:0" width="{W}" height="{H}"><g fill="none" '
             'stroke="#fff" stroke-opacity=".16" stroke-width="5">'
             + "".join(f'<circle cx="540" cy="1740" r="{r}"/>' for r in range(240, 1300, 200))
             + '</g><circle cx="540" cy="1740" r="125" fill="#fff"/><text x="540" y="1802" '
             'text-anchor="middle" font-size="175" font-weight="900" fill="#1560BD">?</text></svg>')
    y, margin = 500, 30  # kartın ekran görüntüsündeki alt boşluğu
    for i, w, rot, dx in ((4, 680, -4, -60), (3, 740, 3, 55), (2, 800, -2.5, -35), (1, 870, 2, 30), (0, 980, 0, 0)):
        p.append(s.cut("distance", "guesses", x + (W - w) / 2 + dx, y, w, rot, i=i, trim=margin))
        y += s.height("distance", "guesses", w, i) - margin + (34 if i == 1 else 12)

    # 5: sınır yolu, parçalarına ayrılmış ekran
    x = 4 * W
    p.append(head(4, t["borderpath"]))
    p.append(s.phone("borderpath", x + 170, 560, 740, 5))
    p.append(s.cut("borderpath", "header", x + 30, 765, 900, -4))
    p.append(s.cut("borderpath", "neighbors", x + 190, 1490, 860, -3))

    # 6: arma duvarı
    x = 5 * W
    arms = ["mx", "gb", "pt", "ke", "es", "hr", "pe", "rs", "au", "ec", "se", "at"]
    cards = "".join(
        f'<div style="left:{(i % 3) * 370}px;top:{(i // 3) * 400}px;width:340px;height:370px;'
        'background:#fff;border-radius:44px;box-shadow:0 18px 40px rgba(110,70,0,.2)">'
        f'<img src="{uri(ROOT / f"assets/coat_of_arms/{c}.webp")}" '
        'style="left:40px;top:40px;width:260px;height:290px;object-fit:contain"></div>'
        for i, c in enumerate(arms))
    p.append(f'<div class="clip" style="left:{x}px"><div style="left:0;top:560px;'
             f'transform:rotate(-7deg);transform-origin:50% 50%;width:1080px;height:1570px">{cards}</div></div>')
    p.append(head(5, t["coatofarms"], "#3B2A00"))
    p.append(s.cut("coatofarms", "options", x + 330, 1330, 560, -7, i=1))

    # 7: siluetler
    x, c = 6 * W, "#26318C"
    shapes = [silhouette("jpn", 10, 600, 270, c, -4), silhouette("aus", 800, 610, 270, c, 5),
              silhouette("bra", 0, 1050, 260, c), silhouette("ind", 805, 1010, 270, c, 4),
              silhouette("gbr", 40, 1470, 300, c, 4), silhouette("nor", 800, 1460, 330, c)]
    p.append(f'<div class="clip" style="left:{x}px">{"".join(shapes)}</div>')
    p.append(head(6, t["borderline"], "#141B57"))
    p.append(s.phone("borderline", x + 230, 540, 620))

    # 8: ikiye bölünmüş açık ve koyu tema
    x = 7 * W
    split = lambda ox, oy: (f"polygon({700 - ox}px {-oy}px,{W - ox}px {-oy}px,{W - ox}px {H - oy}px,"
                            f"{380 - ox}px {H - oy}px)")
    for color, clip in (("#1A1033", ""), ("#fff", f"clip-path:{split(70, 110)}")):
        p.append(head(7, t["themes"], color, t["themes_sub"], height=430, clip=clip))
    p.append(s.phone("capital", x + 180, 610, 720))
    p.append(s.phone("capital_dark", x + 180, 610, 720, clip=f"clip-path:{split(180, 610)}"))
    return "".join(p)


def feature(lang):
    t = CAPTIONS[lang]
    return (f'<img src="{uri(ROOT / "assets/images/logo.webp")}" style="left:500px;top:-60px;width:620px;'
            'mask:radial-gradient(circle closest-side,#000 70%,transparent 98%)">'
            '<div class="brand" style="left:64px;top:120px;font-size:30px">GEOGAME</div>'
            '<div class="head" data-h="230" style="left:64px;top:176px;width:480px;text-align:left">'
            f'<h1 style="color:#fff;font-size:66px">{html.escape(t["hero"])}</h1></div>')


def site(lang):
    """Yatay tanıtım resmi. Site kenarları kırptığı için içerik x=180-1700 arasındadır."""
    s = Shots(lang)
    return (
        '<svg style="left:0;top:0" width="1920" height="1080"><defs><radialGradient id="g" cx=".3" cy=".45" r=".8">'
        '<stop offset="0" stop-color="#4A1FA8"/><stop offset="1" stop-color="#160843"/></radialGradient></defs>'
        '<rect width="1920" height="1080" fill="url(#g)"/></svg>'
        f'<img src="{uri(ROOT / "assets/images/logo.webp")}" style="left:130px;top:140px;width:620px;'
        'mask:radial-gradient(circle closest-side,#000 68%,transparent 98%)">'
        '<div class="brand" style="left:130px;top:780px;width:620px;justify-content:center;font-size:88px">GEOGAME</div>'
        + s.phone("findmap", 1270, 250, 370, 9) + s.phone("lobby", 750, 250, 370, -9)
        + s.phone("flag", 990, 90, 415))


# ---------------------------------------------------------------- çizim
def browser():
    for c in (os.environ.get("CHROME"), shutil.which("chrome"), shutil.which("google-chrome"),
              r"C:\Program Files\Google\Chrome\Application\chrome.exe",
              r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
              "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"):
        if c and Path(c).exists():
            return c
    sys.exit("Chrome veya Edge bulunamadı; CHROME ortam değişkeniyle yolunu verin.")


def render(body, w, h, out):
    fonts = Path(shutil.which("flutter")).resolve().parent / "cache/artifacts/material_fonts"
    style = STYLE % {"black": uri(fonts / "roboto-black.ttf"), "medium": uri(fonts / "roboto-medium.ttf"),
                     "heading": uri(ROOT / "assets/fonts/Nunito.ttf")}
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        page = Path(tmp) / "page.html"
        page.write_text(f'<!doctype html><meta charset="utf8"><style>{style}</style>'
                        f'<body style="width:{w}px;height:{h}px">{body}{FIT}', "utf8")
        subprocess.run([browser(), "--headless=new", "--hide-scrollbars", "--allow-file-access-from-files",
                        "--force-device-scale-factor=1", f"--window-size={w},{h}",
                        "--virtual-time-budget=8000", f"--user-data-dir={tmp}/profile",
                        f"--screenshot={out}", page.as_uri()],
                       check=True, capture_output=True, timeout=120)


def build(lang):
    out = OUT / lang
    out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        pano, feat = Path(tmp) / "pano.png", Path(tmp) / "feature.png"
        render(panorama(lang), W * N, H, pano)
        render(feature(lang), 1024, 500, feat)
        # Play Store saydamlık kabul etmediği için RGB kaydedilir.
        im = Image.open(pano).convert("RGB")
        assert im.size == (W * N, H), im.size
        for i in range(N):
            save(im.crop((i * W, 0, (i + 1) * W, H)), out / f"{i + 1}.png")
        save(Image.open(feat), out / "feature_graphic.png")
    return lang


def main():
    if sys.argv[1:2] == ["clean"]:
        a = argparse.ArgumentParser(prog="build_images.py clean")
        a.add_argument("files", nargs="+")
        a.add_argument("--top", type=int, help="üstten kesilecek piksel")
        a.add_argument("--bottom", type=int, help="alttan kesilecek piksel")
        o = a.parse_args(sys.argv[2:])
        return clean(o.files, o.top, o.bottom)
    if sys.argv[1:2] == ["screenshots"]:
        return screenshots(sys.argv[2] if len(sys.argv) > 2 else "en")
    if sys.argv[1:2] == ["site"]:
        a = argparse.ArgumentParser(prog="build_images.py site")
        a.add_argument("--no-capture", action="store_true")
        if not a.parse_args(sys.argv[2:]).no_capture:
            capture(["en"])
        out = ROOT / "build/store/site.png"
        render(site("en"), 1920, 1080, out)
        save(Image.open(out), out)
        return print("hazır:", out)
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--langs", default="tr,en")
    a.add_argument("--no-capture", action="store_true")
    o = a.parse_args()
    langs = o.langs.split(",")
    if missing := [x for x in langs if x not in CAPTIONS]:
        sys.exit(f"captions.json içinde yok: {', '.join(missing)}")
    if not o.no_capture:
        capture(langs)
    with ThreadPoolExecutor(3) as pool:
        for lang in pool.map(build, langs):
            print("hazır:", OUT / lang)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf8")
    main()
