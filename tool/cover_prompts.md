# Yapay zekâyla çizilen kapakların promptları

`tool/build_covers.py` 8 kapağı oyunun kendi verisinden çizer. Aşağıdaki iki kapak ise
2 Ocak 2027'de yapay zekâya çizdirildi. Yeniden çizdirmek gerekirse bu promptları kullan;
sonuç her seferinde biraz farklı çıkar, harita doğruluğunu elle kontrol et.

Kapak dosyası: 1376x768, WebP (kalite 88), `assets/images/<oyun>.webp`.

## Haritada Bul (`findmap.webp`)

- **Araç:** ChatGPT, aynı sohbette üç mesaj.
- **Ek:** Eski ve yeni kapakları yan yana gösteren bir karşılaştırma görseli.
- **Sonradan yapılan:** Yalnızca 1376x768 boyutuna getirildi.

### 1. Bağlam

Asıl mesajda 10 oyunun hepsi anlatılıyordu; burada yalnızca ortak kurallar ve bu oyun var.

```text
GeoGame adlı mobil coğrafya bilgi oyunumun kapaklarını çizmeni istiyorum. Ben bir oyun adı yazacağım, sen yalnızca o oyunun kapağını çizeceksin. Her seferinde tek görsel üret. Bütün kapaklar aynı elden çıkmış bir set gibi durmalı.

UYGULAMA
GeoGame; ülkeleri, bayrakları, başkentleri ve haritaları öğreten, her yaşa uygun bir bilgi oyunu. Ana ekranda her oyunun bir kartı var, kapak o kartı dolduruyor. Oyuncu kapağa bakınca oyunda ne yapacağını bir saniyede anlamalı.

ESKİLERDE NEYİ BEĞENMEDİM
- Uçan ada, bulut, parıltı, altın süsleme, hazine sandığı gibi "yapay zekâ çizmiş" duran öğeler
- Uydurma ülke şekilleri, tekrar eden ya da yanlış bayraklar
- Küçük kartta seçilmeyen kalabalık sahneler

STİL
- Modern, sade vektör illüstrasyon; temiz kenarlar, büyük ve net şekiller
- Hafif derinlik olabilir: ince gölge, iki üç ton. Gerçekçi 3B render ya da fotoğraf olmasın
- Tek ana fikir, en fazla 2-3 öğe
- Zemin, oyunun kendi renginde ve sade
- Ortak vurgu renkleri: krem #FFF3DA, sarı #FFC53D, mercan kırmızısı #FF6B5E

YERLEŞİM
- Yatay 16:9 (hedef 1376x768)
- Telefonda kart yaklaşık 170x124 piksel: küçücükken de anlaşılmalı
- Kart görseli yanlardan kırpıyor: önemli her şey ortadaki üçte ikide kalsın
- Kartın altına koyu geçiş ve beyaz oyun adı geliyor: ana nesne üst-orta bölümde dursun, alttaki üçte birde yalnızca zemin ya da önemsiz detay olsun
- Görselde yazı, harf, sayı, logo, çerçeve ve filigran olmasın. Köşeleri yuvarlatma, uygulama bunu kendi yapıyor

DOĞRULUK
Bu bir coğrafya oyunu. Ülke şekilleri, sınırlar, konumlar, bayraklar ve armalar gerçek olmalı. Doğru çizemeyeceğin bir ülkeyi ya da bayrağı koyma, daha az ama doğru öğe kullan.

OYUN
Haritada Bul, zemin #00838F camgöbeği. Bir ülke adı verilir, oyuncu onu dünya haritasında bulup dokunur. Fikir: dünya haritası, tek vurgulu ülke ve büyüteç ya da iğne. Şu ankinde iğne vurgulanan ülkeyi kapatıyor; ülke büyük olsun ve tamamen görünsün.
```

### 2. İlk çizim

```text
Haritada Bul

Vurgulanan ülke Brezilya olsun: krem renkte, tamamı görünsün, üstünü hiçbir şey kapatmasın. Küçük sarı iğnenin ucu ülkenin ortasına değsin. Dünya haritasının geri kalanı zeminin daha açık bir tonunda ve sade kalsın. Brezilya'yı kadrajın üst-orta bölümüne getir; gerekirse haritayı ona doğru yakınlaştır.
```

### 3. Düzeltme (kullanılan kapak bunun sonucu)

İlk çizimde iğne küçük kartta görünmüyordu.

```text
Harita doğru, ülke şekillerini ve sınırları hiç değiştirme. Yalnızca şunları düzelt:

1. İğneyi büyüt: yüksekliği görselin yaklaşık üçte biri olsun. İçi dolu mercan kırmızısı #FF6B5E, ortasında krem bir daire bulunsun. Ucu Brezilya'nın tam ortasına değsin, gövdesi yukarı uzansın. Brezilya'nın kuzeyini biraz kapatabilir, ama ülkenin şekli tanınır kalsın.
2. Haritayı yaklaşık 1,3 kat yakınlaştır. Brezilya yatayda ortada, dikeyde üst-orta bölümde dursun ve tamamı kadrajda kalsın.
3. Hafif derinlik ekle: Brezilya'nın altına yumuşak, koyu camgöbeği bir gölge, iğnenin bir yanına koyu ton ve ucunun altına küçük bir gölge.

Alttaki üçte bir sade kalsın. Yazı, bulut, parıltı ekleme.
```

Bilinen kusur: Haritanın tamamı değil, Brezilya yaklaşık %20 büyüdü; Afrika aynı kaldı.

## Günlük Yarış (`daily.webp`)

- **Araç:** agy CLI, `image-generator` alt ajanı.
- **Ek:** `stil.png` adıyla Haritada Bul kapağı (`assets/images/findmap.webp`).
- **Sonradan yapılan:** 1344x756 çıktının sol 113, üst 76, sağ 1273, alt 724 alanı
  kesilip 1376x768 boyutuna getirildi; takvim büyüdü ve yukarı çıktı.

```text
image-generator alt ajanını kullanarak TEK bir görsel üret. Stil örneği olarak bu klasördeki stil.png dosyasını referans görsel ver: aynı çizim dili (düz renkli modern vektör illüstrasyon, krem #FFF3DA ana şekil, bir yanda koyu ton, altta yumuşak gölge, sade zemin). Haritayı, Brezilya'yı ve iğneyi kopyalama, yalnızca stili al.
Konu: mobil coğrafya bilgi oyununda "her gün 10 soru" modunun kapağı. Yatay 16:9.
- Zemin tamamen düz canlı mor #6200EE.
- Yatayda ortada, görselin üst üçte ikisinde, tek bir krem takvim yaprağı. Üst şeridi sarı #FFC53D, iki koyu mor halkası var. Takvimin tamamı görünsün.
- Yaprağın ortasında dünya küresi: denizler mavi, karalar yeşil; Avrupa ve Afrika görünsün, kıta şekilleri gerçeğe uygun olsun.
- Yaprağın sağ alt köşesinde büyük mercan kırmızısı #FF6B5E daire, içinde kalın krem onay işareti.
- Alttaki üçte bir yalnızca mor zemin.
- Yazı, harf, sayı, logo, çerçeve, filigran, yıldız, bulut, parıltı olmasın.
Görsel bitene kadar bekle, sonra dosyanın tam yolunu yaz. Başka dosya değiştirme.
```
