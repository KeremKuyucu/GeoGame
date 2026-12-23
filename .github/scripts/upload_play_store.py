#!/usr/bin/env python3
"""
Google Play Console AAB Yükleme Scripti (Android Publisher API v3)

Bu script, derlenen Android App Bundle (.aab) dosyasını Google Play Console'a
Service Account kimlik doğrulaması ile otomatik olarak yükler, RELEASE_PLAY_STORE_*.md
dosyasındaki çok dilli sürüm notlarını ayrıştırıp ilgili sürüme ekler ve
belirlenen kanala (internal, alpha, beta, production) dağıtır.

--promote-version-code ile yeni yükleme yapmadan, internal kanalında test edilmiş
bir sürümü sürüm notlarıyla birlikte başka bir kanala geçirir.
"""

import argparse
import base64
import json
import os
import re
import socket
import sys
import time
from typing import Dict, List, Optional

try:
    from google.oauth2 import service_account
    from googleapiclient.discovery import build
    from googleapiclient.errors import HttpError
    from googleapiclient.http import MediaFileUpload
except ImportError as e:
    print(f"[X] HATA: Gerekli Google API kütüphaneleri eksik: {e}", file=sys.stderr)
    print("    Yüklemek için: pip install google-api-python-client google-auth", file=sys.stderr)
    sys.exit(1)

SCOPES = ["https://www.googleapis.com/auth/androidpublisher"]
DEFAULT_TIMEOUT_SECONDS = 300  # 5 dakika (varsayılan 60s yerine)
DEFAULT_CHUNK_SIZE_MB = 8      # 8 MB (256 KB'nin katı, HTTP gidiş-dönüş sayısını 4 kat azaltır)


def parse_release_notes(notes_file: str) -> List[Dict[str, str]]:
    """
    RELEASE_PLAY_STORE_*.md dosyasından <locale>...</locale> etiketleri arasındaki
    metinleri okur ve Google Play Console API formatına dönüştürür.
    Maksimum 500 Unicode karakter sınırı uygulanır.
    """
    if not os.path.isfile(notes_file):
        print(f"   [!] UYARI: Sürüm notu dosyası bulunamadı: {notes_file}")
        return []

    try:
        with open(notes_file, "r", encoding="utf-8-sig") as f:
            content = f.read()
    except Exception as e:
        print(f"   [!] UYARI: Sürüm notu dosyası okunamadı: {e}")
        return []

    # <en-US>, <tr-TR>, <es-419>, <zh-Hans-CN> gibi BCP-47 etiketlerini eşleştir
    pattern = r"<([a-zA-Z]{2,3}-(?:[a-zA-Z]{2,4}|[0-9]{3})(?:-[a-zA-Z0-9]{2,4})?)>\s*(.*?)\s*</\1>"
    matches = re.findall(pattern, content, re.DOTALL)

    release_notes = []
    for lang, text in matches:
        clean_text = text.strip()
        char_len = len(clean_text)

        if char_len > 500:
            print(f"   [!] UYARI: [{lang}] sürüm notu 500 karakterden uzun ({char_len}), ilk 500 karaktere kırpılıyor...")
            clean_text = clean_text[:500]

        if clean_text:
            release_notes.append({
                "language": lang,
                "text": clean_text
            })
            print(f"   [i] Sürüm notu eklendi: [{lang}] ({len(clean_text)} karakter)")

    return release_notes


def load_service_account_info(service_account_path: str) -> Dict:
    """
    Service Account JSON dosyasını güvenli ve esnek bir şekilde okur.
    UTF-8 BOM, UTF-16 BOM, baştaki/sondaki boşluklar ve olası Base64 kodlamalarını
    otomatik temizleyerek doğrulanmış Python sözlüğü (dict) döndürür.
    """
    with open(service_account_path, "rb") as f:
        raw_bytes = f.read()

    if raw_bytes.startswith(b"\xef\xbb\xbf"):
        raw_bytes = raw_bytes[3:]
    elif raw_bytes.startswith(b"\xff\xfe"):
        raw_bytes = raw_bytes[2:].decode("utf-16-le", errors="replace").encode("utf-8")
    elif raw_bytes.startswith(b"\xfe\xff"):
        raw_bytes = raw_bytes[2:].decode("utf-16-be", errors="replace").encode("utf-8")

    text = raw_bytes.decode("utf-8-sig", errors="replace").strip().lstrip("\ufeff")

    if not text.startswith("{"):
        try:
            decoded = base64.b64decode(text).decode("utf-8-sig", errors="replace").strip().lstrip("\ufeff")
            if decoded.startswith("{"):
                text = decoded
        except Exception:
            pass

    return json.loads(text)


def connect(service_account_path: str):
    """Google Play API istemcisini oluşturur."""
    print(">> Google Play Console Bağlantısı Kuruluyor...")
    sa_info = load_service_account_info(service_account_path)
    credentials = service_account.Credentials.from_service_account_info(
        sa_info,
        scopes=SCOPES
    )
    service = build("androidpublisher", "v3", credentials=credentials, cache_discovery=False)
    print(f"   [OK] Kimlik doğrulandı: {sa_info.get('client_email', 'bilinmiyor')}")
    return service


def print_http_error(e: HttpError) -> None:
    print(f"\n[X] Google Play API Hatası (HTTP {e.resp.status})", flush=True)
    try:
        err_data = json.loads(e.content.decode("utf-8"))
        print(f"   Hata Mesajı: {err_data.get('error', {}).get('message', str(e))}")
    except Exception:
        print(f"   Detay: {e}")


def discard_edit(service, package_name: str, edit_id: str) -> None:
    """Commit edilmemiş açık bir edit kaldıysa temizler."""
    try:
        print("   [i] Açık kalan edit oturumu temizleniyor...")
        service.edits().delete(packageName=package_name, editId=edit_id).execute()
    except Exception:
        pass


def promote_version(
    service_account_path: str,
    package_name: str,
    version_code: int,
    track: str,
    source_track: str = "internal",
    timeout: int = DEFAULT_TIMEOUT_SECONDS
) -> int:
    """
    source_track kanalındaki sürümü yeniden yüklemeden track kanalına geçirir.
    Sürüm kaynak kanalda yayında değilse hiçbir şeyi değiştirmeden hata döner.
    """
    socket.setdefaulttimeout(timeout)
    try:
        service = connect(service_account_path)
    except Exception as e:
        print(f"[X] HATA: Kimlik doğrulama veya API bağlantısı başarısız: {e}", file=sys.stderr)
        return 1

    edit_id = None
    try:
        edit_id = service.edits().insert(packageName=package_name, body={}).execute(num_retries=3)["id"]
        source = service.edits().tracks().get(
            packageName=package_name,
            editId=edit_id,
            track=source_track
        ).execute(num_retries=3)
        tested = next(
            (
                r for r in source.get("releases", [])
                if r.get("status") == "completed" and str(version_code) in r.get("versionCodes", [])
            ),
            None
        )
        if tested is None:
            print(f"[X] HATA: v{version_code} '{source_track}' kanalında yayında değil; geçiş yapılmadı.", file=sys.stderr)
            return 1

        release_data = {"versionCodes": [str(version_code)], "status": "completed"}
        if tested.get("releaseNotes"):
            release_data["releaseNotes"] = tested["releaseNotes"]

        print(f">> v{version_code}: '{source_track}' → '{track}' geçiriliyor...")
        service.edits().tracks().update(
            packageName=package_name,
            editId=edit_id,
            track=track,
            body={"track": track, "releases": [release_data]}
        ).execute(num_retries=3)
        service.edits().commit(packageName=package_name, editId=edit_id).execute(num_retries=3)
        edit_id = None
        print(f"\n[OK] v{version_code} '{track}' kanalına geçirildi.")
        return 0
    except HttpError as e:
        print_http_error(e)
        return 1
    except Exception as e:
        print(f"\n[X] Beklenmeyen Hata: {e}", flush=True)
        return 1
    finally:
        if edit_id:
            discard_edit(service, package_name, edit_id)


def upload_aab(
    service_account_path: str,
    package_name: str,
    aab_path: str,
    track: str = "production",
    status: str = "completed",
    release_notes_path: Optional[str] = None,
    user_fraction: Optional[float] = None,
    chunk_size_mb: int = DEFAULT_CHUNK_SIZE_MB,
    timeout: int = DEFAULT_TIMEOUT_SECONDS,
    max_retries: int = 5
) -> int:
    """
    AAB dosyasını Google Play Console'a yükler ve sürüm notlarıyla birlikte yayınlar.
    Ağ kesintilerine ve socket zaman aşımlarına karşı otomatik kaldığı yerden devam (resumable)
    ve üstel geri çekilme (exponential backoff) mekanizmasına sahiptir.
    """
    if not os.path.isfile(service_account_path):
        print(f"[X] HATA: Service account dosyası bulunamadı: {service_account_path}", file=sys.stderr)
        return 1

    if not os.path.isfile(aab_path):
        print(f"[X] HATA: AAB dosyası bulunamadı: {aab_path}", file=sys.stderr)
        return 1

    if status == "inProgress":
        if user_fraction is None or not (0.0 < user_fraction < 1.0):
            print("[X] HATA: --status inProgress için --user-fraction değeri 0.0 ile 1.0 arasında olmalıdır.", file=sys.stderr)
            return 1

    # Soket zaman aşımını genişlet (60s yerine 300s)
    socket.setdefaulttimeout(timeout)

    try:
        service = connect(service_account_path)
    except Exception as e:
        print(f"[X] HATA: Kimlik doğrulama veya API bağlantısı başarısız: {e}", file=sys.stderr)
        return 1

    edit_id = None
    try:
        # 1. Yeni bir edit oluştur
        print(f"   [i] Edit oluşturuluyor: Paket = {package_name}")
        edit_request = service.edits().insert(packageName=package_name, body={})
        edit_response = edit_request.execute(num_retries=3)
        edit_id = edit_response["id"]
        print(f"   [OK] Edit ID: {edit_id}")

        # 2. AAB dosyasını yükle (Resumable Upload)
        file_size_mb = os.path.getsize(aab_path) / (1024 * 1024)
        chunksize_bytes = max(1, chunk_size_mb) * 1024 * 1024  # 256KB katı garantilenir
        print(f">> AAB Yükleniyor: {os.path.basename(aab_path)} ({file_size_mb:.2f} MB, {chunk_size_mb} MB parçalar)...")

        media = MediaFileUpload(
            aab_path,
            mimetype="application/octet-stream",
            resumable=True,
            chunksize=chunksize_bytes
        )

        upload_req = service.edits().bundles().upload(
            packageName=package_name,
            editId=edit_id,
            media_body=media
        )

        response = None
        last_pct = -1
        retry_count = 0
        base_delay = 5  # saniye

        while response is None:
            try:
                upload_status, response = upload_req.next_chunk(num_retries=3)
                if upload_status:
                    pct = int(upload_status.progress() * 100)
                    if pct != last_pct:
                        uploaded_mb = getattr(upload_status, "resumable_progress", 0) / (1024 * 1024)
                        if uploaded_mb > 0:
                            print(f"   ... Yükleme: %{pct} ({uploaded_mb:.1f} / {file_size_mb:.1f} MB)", flush=True)
                        else:
                            print(f"   ... Yükleme: %{pct}", flush=True)
                        last_pct = pct
                # Başarılı chunk sonrasında retry sayacını sıfırla
                retry_count = 0
            except HttpError as e:
                # Kalıcı HTTP istemci hatalarında doğrudan sonlandır
                if e.resp.status in [400, 401, 403, 404]:
                    raise
                retry_count += 1
                if retry_count > max_retries:
                    print(f"\n[X] Maksimum yeniden deneme sayısına ({max_retries}) ulaşıldı.", flush=True)
                    raise
                sleep_sec = base_delay * (2 ** (retry_count - 1))
                print(f"\n   [!] Geçici API Hatası (HTTP {e.resp.status}). {sleep_sec}s sonra tekrar deneniyor... ({retry_count}/{max_retries})", flush=True)
                time.sleep(sleep_sec)
            except Exception as e:
                # Socket timeout ("The read operation timed out"), SSL EOF, ağ kopması vb.
                retry_count += 1
                if retry_count > max_retries:
                    print(f"\n[X] Maksimum yeniden deneme sayısına ({max_retries}) ulaşıldı.", flush=True)
                    raise
                sleep_sec = base_delay * (2 ** (retry_count - 1))
                print(f"\n   [!] Ağ / Zaman aşımı hatası: {e}. {sleep_sec}s sonra kaldığı yerden tekrar deneniyor... ({retry_count}/{max_retries})", flush=True)
                time.sleep(sleep_sec)

        if last_pct < 100:
            print(f"   ... Yükleme: %100 ({file_size_mb:.1f} / {file_size_mb:.1f} MB)", flush=True)

        version_code = response.get("versionCode") if isinstance(response, dict) else None
        if version_code is None:
            print(f"[X] HATA: Google Play API yanıtından versionCode alınamadı: {response}", file=sys.stderr)
            return 1

        print(f"   [OK] AAB başarıyla yüklendi! Sürüm Kodu (VersionCode): {version_code}")

        # 3. Sürüm notlarını hazırla
        release_notes = []
        if release_notes_path:
            print(">> Sürüm Notları Ayrıştırılıyor...")
            release_notes = parse_release_notes(release_notes_path)

        # 4. Kanal (Track) bilgilerini yapılandır
        print(f">> Kanal Güncelleniyor: '{track}' (Durum: {status})...")
        release_data = {
            "versionCodes": [str(version_code)],
            "status": status,
        }

        if release_notes:
            release_data["releaseNotes"] = release_notes

        if status == "inProgress" and user_fraction is not None:
            release_data["userFraction"] = user_fraction

        track_body = {
            "track": track,
            "releases": [release_data]
        }

        service.edits().tracks().update(
            packageName=package_name,
            editId=edit_id,
            track=track,
            body=track_body
        ).execute(num_retries=3)
        print(f"   [OK] '{track}' kanalı güncellendi.")

        # 5. Değişiklikleri onayla (Commit)
        print(">> Değişiklikler Google Play'e Onaylanıyor (Commit)...")
        commit_request = service.edits().commit(
            packageName=package_name,
            editId=edit_id
        )
        commit_request.execute(num_retries=3)
        edit_id = None  # Başarıyla commit edildi, delete çağrısına gerek yok

        print(f"\n[OK] TEBRİKLER! v{version_code} başarıyla Google Play Console '{track}' kanalına yüklendi!")
        return 0

    except HttpError as e:
        print_http_error(e)
        return 1
    except Exception as e:
        print(f"\n[X] Beklenmeyen Hata: {e}", flush=True)
        return 1
    finally:
        if edit_id:
            discard_edit(service, package_name, edit_id)


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    if hasattr(sys.stderr, "reconfigure"):
        sys.stderr.reconfigure(encoding="utf-8")

    parser = argparse.ArgumentParser(
        description="Google Play Console AAB Yükleme ve Dağıtım Aracı"
    )
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument(
        "--aab",
        help="Yüklenecek .aab dosyasının yolu"
    )
    source.add_argument(
        "--promote-version-code",
        type=int,
        help="Yükleme yapmadan internal kanalından --track kanalına geçirilecek sürüm kodu"
    )
    parser.add_argument(
        "--service-account",
        required=True,
        help="Google Play Service Account JSON dosyasının yolu"
    )
    parser.add_argument(
        "--package-name",
        required=True,
        help="Uygulama paket adı (ör: com.keremkuyucu.geogame)"
    )
    parser.add_argument(
        "--track",
        default="production",
        choices=["internal", "alpha", "beta", "production"],
        help="Yayın kanalı: internal, alpha, beta, production (Varsayılan: production)"
    )
    parser.add_argument(
        "--status",
        default="completed",
        choices=["completed", "draft", "inProgress", "halted"],
        help="Yayın durumu: completed, draft, inProgress, halted (Varsayılan: completed)"
    )
    parser.add_argument(
        "--release-notes",
        help="RELEASE_PLAY_STORE_*.md dosyasının yolu (çok dilli sürüm notları için)"
    )
    parser.add_argument(
        "--user-fraction",
        type=float,
        help="Kademeli dağıtım oranı (0.0 - 1.0) - yalnızca inProgress durumu için"
    )
    parser.add_argument(
        "--chunk-size-mb",
        type=int,
        default=DEFAULT_CHUNK_SIZE_MB,
        help=f"Yükleme parçası boyutu MB cinsinden (Varsayılan: {DEFAULT_CHUNK_SIZE_MB} MB)"
    )
    parser.add_argument(
        "--timeout",
        type=int,
        default=DEFAULT_TIMEOUT_SECONDS,
        help=f"Ağ zaman aşımı süresi saniye cinsinden (Varsayılan: {DEFAULT_TIMEOUT_SECONDS} sn)"
    )
    parser.add_argument(
        "--max-retries",
        type=int,
        default=5,
        help="Geçici ağ/zaman aşımı hatalarında yeniden deneme sayısı (Varsayılan: 5)"
    )

    args = parser.parse_args()

    if args.promote_version_code is not None:
        sys.exit(promote_version(
            service_account_path=args.service_account,
            package_name=args.package_name,
            version_code=args.promote_version_code,
            track=args.track,
            timeout=args.timeout
        ))

    exit_code = upload_aab(
        service_account_path=args.service_account,
        package_name=args.package_name,
        aab_path=args.aab,
        track=args.track,
        status=args.status,
        release_notes_path=args.release_notes,
        user_fraction=args.user_fraction,
        chunk_size_mb=args.chunk_size_mb,
        timeout=args.timeout,
        max_retries=args.max_retries
    )
    sys.exit(exit_code)


if __name__ == "__main__":
    main()