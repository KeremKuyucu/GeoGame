#!/usr/bin/env python3
"""
Google Play mağaza sayfasını (metinler, öne çıkan görsel, ekran görüntüleri)
depodaki dosyalarla eşitler. Yalnızca Play'dekinden farklı olanları gönderir.

    metinler         store/store_listing.txt
    banner           store/images/<dil>/feature_graphic.png
    ekran görüntüsü  store/images/<dil>/1.png ... 8.png

Varsayılan olarak hiçbir şeyi değiştirmez, yalnızca farkları listeler.
Değişiklikleri göndermek için --publish gerekir.
"""

import argparse
import hashlib
import os
import re
import socket
import struct
import sys
from pathlib import Path
from typing import Dict, List

from upload_play_store import (
    DEFAULT_TIMEOUT_SECONDS,
    HttpError,
    MediaFileUpload,
    connect,
    discard_edit,
    print_http_error,
)

STORE = Path(__file__).resolve().parents[2] / "store"

# store_listing.txt'deki dil adı -> (görsel klasörü, Play dil kodu)
LANGUAGES = {
    "English (United States)": ("en", "en-US"),
    "Turkish": ("tr", "tr-TR"),
    "German": ("de", "de-DE"),
    "French": ("fr", "fr-FR"),
    "Spanish (Spain)": ("es", "es-ES"),
    "Portuguese (Brazil)": ("pt", "pt-BR"),
    "Russian": ("ru", "ru-RU"),
}
LIMITS = {"title": 30, "shortDescription": 80, "fullDescription": 4000}
FIELD_NAMES = {"title": "ad", "shortDescription": "kısa açıklama", "fullDescription": "uzun açıklama"}
MAX_SCREENSHOTS = 8


def normalize(text: str) -> str:
    return "\n".join(line.rstrip() for line in (text or "").replace("\r\n", "\n").split("\n")).strip()


def play_length(text: str) -> int:
    """Play gibi sayar: emojiler iki karakterdir."""
    return len(text.encode("utf-16-le")) // 2


def parse_listing(path: Path) -> Dict[str, Dict[str, str]]:
    """Metin dosyasını Play dil koduna göre ayırır; hatada ValueError atar."""
    text = path.read_text(encoding="utf-8-sig").replace("\r\n", "\n")
    listings = {}
    for block in re.split(r"(?m)^(?=Language: )", text):
        if not block.strip():
            continue
        m = re.match(
            r"Language: (.+)\nApp Name: (.+)\nShort Description: (.+)\nFull Description:\n(.*)", block, re.DOTALL)
        if not m:
            raise ValueError(f"Metin bölümü okunamadı: {block.splitlines()[0]!r}")
        name = m[1].strip()
        if name not in LANGUAGES:
            raise ValueError(f"Tanınmayan dil: {name!r}. LANGUAGES listesine ekleyin.")
        fields = {
            "title": m[2].strip(),
            "shortDescription": m[3].strip(),
            # Diller arasındaki ----- ayracı açıklamaya dahil değildir.
            "fullDescription": normalize(re.sub(r"\n-{10,}\s*$", "", m[4].rstrip())),
        }
        for key, limit in LIMITS.items():
            length = play_length(fields[key])
            if not 0 < length <= limit:
                raise ValueError(f"{name}: {FIELD_NAMES[key]} {length} karakter (en çok {limit}).")
        listings[LANGUAGES[name][1]] = fields
    if not listings:
        raise ValueError(f"{path} içinde metin yok.")
    return listings


def check_png(path: Path, size: tuple) -> None:
    head = path.read_bytes()[:26]
    if head[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{path}: PNG değil.")
    if struct.unpack(">II", head[16:24]) != size:
        raise ValueError(f"{path}: boyut {size[0]}x{size[1]} olmalı.")
    if head[25] in (4, 6):
        raise ValueError(f"{path}: saydamlık içeriyor, Play kabul etmez.")


def find_images(root: Path) -> Dict[str, Dict[str, List[Path]]]:
    """Klasörü olan her dilin görsellerini bulur ve denetler."""
    found = {}
    for folder, locale in LANGUAGES.values():
        directory = root / folder
        if not directory.is_dir():
            continue
        shots = sorted((p for p in directory.glob("*.png") if p.stem.isdigit()), key=lambda p: int(p.stem))
        if not 2 <= len(shots) <= MAX_SCREENSHOTS:
            raise ValueError(f"{directory}: {len(shots)} ekran görüntüsü var (2-{MAX_SCREENSHOTS} olmalı).")
        banner = directory / "feature_graphic.png"
        if not banner.is_file():
            raise ValueError(f"{banner} bulunamadı.")
        for shot in shots:
            check_png(shot, (1080, 1920))
        check_png(banner, (1024, 500))
        found[locale] = {"featureGraphic": [banner], "phoneScreenshots": shots}
    return found


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def sync(service, package: str, listings: Dict, images: Dict, publish: bool) -> List[str]:
    """Farkları bulur, publish ise gönderir. Değişikliklerin listesini döndürür."""
    edits = service.edits()
    changes: List[str] = []
    recompressed = False
    edit_id = edits.insert(packageName=package, body={}).execute(num_retries=3)["id"]
    try:
        base = {"packageName": package, "editId": edit_id}
        current = {
            item["language"]: item
            for item in edits.listings().list(**base).execute(num_retries=3).get("listings", [])
        }

        for locale, wanted in listings.items():
            live = current.get(locale)
            diff = {k: v for k, v in wanted.items() if live is None or normalize(live.get(k, "")) != v}
            if not diff:
                continue
            label = "yeni dil" if live is None else ", ".join(FIELD_NAMES[k] for k in diff)
            changes.append(f"{locale}: metin ({label})")
            if publish:
                # patch, burada olmayan alanlara (tanıtım videosu) dokunmaz.
                method = edits.listings().update if live is None else edits.listings().patch
                method(**base, language=locale, body={"language": locale, **diff}).execute(num_retries=3)

        for locale, by_type in images.items():
            if locale not in current and locale not in listings:
                raise ValueError(f"{locale}: görseli var ama mağaza metni yok.")
            for image_type, paths in by_type.items():
                target = {**base, "language": locale, "imageType": image_type}
                live = [] if locale not in current else (
                    edits.images().list(**target).execute(num_retries=3).get("images", []))
                hashes = [sha256(p) for p in paths]
                live_hashes = [(i.get("sha256") or "").lower() for i in live]
                # Play yeni görseli sona ekler; sıra bozulmasın diye ilk farklı
                # görselden sonrası yenilenir, öncesine dokunulmaz.
                keep = 0
                while keep < min(len(hashes), len(live_hashes)) and hashes[keep] == live_hashes[keep]:
                    keep += 1
                stale, new = live[keep:], paths[keep:]
                if not stale and not new:
                    continue
                name = "banner" if image_type == "featureGraphic" else "ekran görüntüsü"
                detail = ", ".join(p.name for p in new) or "fazlalar silinecek"
                changes.append(f"{locale}: {name} ({detail}; Play'den kaldırılan: {len(stale)})")
                if not publish:
                    continue
                for image in stale:
                    edits.images().delete(**target, imageId=image["id"]).execute(num_retries=3)
                for path, digest in zip(new, hashes[keep:]):
                    media = MediaFileUpload(str(path), mimetype="image/png")
                    sent = edits.images().upload(**target, media_body=media).execute(num_retries=3)
                    recompressed |= (sent.get("image", {}).get("sha256") or digest).lower() != digest

        if publish and changes:
            commit(edits, base)
            edit_id = None
            if recompressed:
                print("   [!] Play görselleri yeniden sıkıştırdı; sonraki çalıştırmada değişmemiş "
                      "görseller de farklı görünebilir.")
        return changes
    finally:
        if edit_id:
            discard_edit(service, package, edit_id)


def commit(edits, base: Dict) -> None:
    try:
        edits.commit(**base).execute(num_retries=3)
    except HttpError as e:
        if b"changesNotSentForReview" not in (e.content or b""):
            raise
        edits.commit(**base, changesNotSentForReview=True).execute(num_retries=3)
        print("   [!] Google otomatik incelemeye izin vermedi. Play Console > Yayınlamaya genel bakış "
              "sayfasından değişiklikleri incelemeye siz göndermelisiniz.")


def report(changes: List[str], publish: bool) -> None:
    if not changes:
        title = "Mağaza sayfası zaten güncel, bir şey gönderilmedi."
    elif publish:
        title = f"{len(changes)} değişiklik Google Play'e gönderildi."
    else:
        title = f"ÖNİZLEME: {len(changes)} değişiklik bulundu, hiçbiri gönderilmedi."
    print(f"\n{title}")
    for change in changes:
        print(f"   - {change}")
    if summary := os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(summary, "a", encoding="utf-8") as f:
            f.write(f"### {title}\n\n" + "".join(f"- {c}\n" for c in changes))


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--service-account", help="Service Account JSON dosyası")
    parser.add_argument("--package-name", default="com.keremkuyucu.geogame")
    parser.add_argument("--only", choices=["all", "text", "images"], default="all")
    parser.add_argument("--publish", action="store_true", help="Farkları Google Play'e gönder")
    parser.add_argument("--check", action="store_true", help="Yalnızca yerel dosyaları denetle")
    args = parser.parse_args()

    try:
        # Metinler her durumda okunur: görseller ancak metni olan dile yüklenebilir.
        listings = parse_listing(STORE / "store_listing.txt")
        images = find_images(STORE / "images") if args.only != "text" else {}
    except (ValueError, OSError) as e:
        print(f"[X] HATA: {e}", file=sys.stderr)
        return 1
    print(f"   [OK] {len(listings)} dilde metin, {len(images)} dilde görsel denetlendi.")
    if args.check:
        return 0
    if not args.service_account:
        parser.error("--service-account gerekli")

    socket.setdefaulttimeout(DEFAULT_TIMEOUT_SECONDS)
    try:
        service = connect(args.service_account)
        changes = sync(service, args.package_name, {} if args.only == "images" else listings,
                       images, args.publish)
    except HttpError as e:
        print_http_error(e)
        return 1
    except Exception as e:
        print(f"\n[X] HATA: {e}", file=sys.stderr)
        return 1
    report(changes, args.publish)
    return 0


if __name__ == "__main__":
    sys.exit(main())
