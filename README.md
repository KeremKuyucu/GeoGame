# 🌍 GeoGame

<p align="center">
  <img src="assets/images/logo.webp" alt="GeoGame Logo" width="180"/>
</p>

<p align="center">
  <a href="https://github.com/keremkuyucu/GeoGame/releases"><img src="https://img.shields.io/github/v/release/keremkuyucu/GeoGame?style=for-the-badge&color=gold&label=Version" alt="Version"/></a>
  <a href="https://github.com/keremkuyucu/GeoGame/releases"><img src="https://img.shields.io/github/downloads/keremkuyucu/GeoGame/total?logo=github&style=for-the-badge&color=blue&label=Downloads" alt="Downloads"/></a>
  <a href="https://geogame.kuyucu.dev"><img src="https://img.shields.io/badge/Web_Version-Online-success?style=for-the-badge&logo=googlechrome&color=purple" alt="Web Version"/></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/keremkuyucu/GeoGame?style=for-the-badge&color=orange&label=License" alt="License"/></a>
</p>

---

**GeoGame** is a modern, cross-platform geography trivia and strategy game designed to test and sharpen your world knowledge through interactive challenges.

* 🎮 **9 Unique Game Modes:** Coat of Arms, Flags, Capitals, Distance (Wordle-style), Borderline, Border Path, Interactive Map, Higher or Lower, and Not a Neighbor.
* 📅 **Daily Challenge:** 10 questions a day, the same for everyone, with a day streak.
* 📱 **Cross-Platform:** Available on **Android** and **Web**.
* 🌐 **Full 7-Language Localization:** English 🇬🇧, Turkish 🇹🇷, German 🇩🇪, French 🇫🇷, Spanish 🇪🇸, Portuguese 🇵🇹, Russian 🇷🇺.
* 🏆 **Competitive & Social:** Real-time global leaderboards, detailed player stats.
* 📴 **Offline Ready:** Play without an internet connection; scores automatically sync when reconnected.

---

## 🚀 Play & Download

* 🌐 [**Official Web App**](https://geogame.kuyucu.dev) – Play instantly in your browser.
* 📦 [**GitHub Releases**](https://github.com/keremkuyucu/GeoGame/releases/latest) – Download Android APKs.
* 📱 [**Google Play Store**](https://play.google.com/store/apps/details?id=com.keremkuyucu.geogame) – Get it on your Android device.

---

## 🎮 Game Modes

| Mode | Description |
| :--- | :--- |
| 🛡️ **Coat of Arms (Arma Avı)** | Identify countries by their official royal coats of arms, national emblems, and historic heraldry. |
| 🚩 **Flag Quiz (Bayrak Avı)** | Recognize national flags from hundreds of countries and overseas territories. |
| 🏛️ **Capital Quiz (Başkent Avı)** | Guess the capital city of each target country with multiple-choice or keyboard search. |
| 🧭 **Distance Game (Mesafe Avı)** | Wordle-inspired guessing game: receive kilometer distance and compass directions after each attempt. |
| 🗺️ **Borderline (Sınır Hattı)** | Identify a country purely by its geographical border outline and silhouette. |
| 🛤️ **Border Path (Sınır Yolu)** | Strategic puzzle: navigate from a starting nation to a target nation by stepping only through neighboring borders in minimal moves. |
| 🔍 **Find on Map (Haritada Bul)** | Locate and tap the requested country directly on the interactive world map. |
| ⚖️ **Higher or Lower (Büyük mü Küçük mü?)** | Pick the country with the larger population or area and keep your streak going. |
| 🚧 **Not a Neighbor (Hangisi Komşu Değildir?)** | Three of the four options share a land border with the country; find the one that does not. |
| 📅 **Daily Challenge (Günlük Yarış)** | 10 mixed questions generated from the date: one try each, playable once a day, no server needed. |

---

## 🖼️ Screenshots

### 🎮 Gameplay Modes
| GeoGame | Flag Quiz | Find on Map | Distance Game |
| :---: | :---: | :---: | :---: |
| <img src="store/images/en/1.png" alt="GeoGame" width="180"/> | <img src="store/images/en/2.png" alt="Flag Quiz" width="180"/> | <img src="store/images/en/3.png" alt="Find on Map" width="180"/> | <img src="store/images/en/4.png" alt="Distance Game" width="180"/> |

| Border Path | Coat of Arms | Borderline | Capital Quiz & Themes |
| :---: | :---: | :---: | :---: |
| <img src="store/images/en/5.png" alt="Border Path" width="180"/> | <img src="store/images/en/6.png" alt="Coat of Arms" width="180"/> | <img src="store/images/en/7.png" alt="Borderline" width="180"/> | <img src="store/images/en/8.png" alt="Capital Quiz & Themes" width="180"/> |

### 🏆 Menu & Community
| Main Lobby | Global Leaderboard | Profile & Stats | Settings & Themes |
| :---: | :---: | :---: | :---: |
| <img src="store/screenshots/mainlobi.png" alt="Main Lobby" width="180"/> | <img src="store/screenshots/leaderboard.png" alt="Global Leaderboard" width="180"/> | <img src="store/screenshots/profile.png" alt="Profile & Stats" width="180"/> | <img src="store/screenshots/settings.png" alt="Settings & Themes" width="180"/> |

---

## 🛠️ Local Setup & Development

To build and run the project locally:

1. **Clone the Repository:**
   ```bash
   git clone https://github.com/keremkuyucu/GeoGame.git
   cd GeoGame
   ```

2. **Install Flutter Dependencies:**
   ```bash
   flutter pub get
   ```

3. **Run the App:**
   ```bash
   # Android Device / Emulator
   flutter run -d android

   # Web Browser
   flutter run -d chrome
   ```

4. **Useful Scripts & Docs:**
   * `python tool/store/build_images.py screenshots`: Re-renders the images in `store/screenshots/` from the app's own code; no device needed (requires Python with Pillow).
   * `python tool/store/build_images.py --langs tr,en`: Builds the Google Play screenshots and feature graphic into `store/images/` (also requires Chrome or Edge).
   * `.github/scripts/upload_play_store.py`: Resumable AAB upload tool for Google Play Console.
   * [docs/SUPABASE.md](docs/SUPABASE.md): Supabase database schema, triggers, views, and RLS setup for self-hosting.

---

## 📦 Releases

* **Testing:** Pushing a `v*` tag builds the app and publishes it to the Google Play internal track, a Vercel preview, and a GitHub pre-release.
* **Production:** Run the **GeoGame – Promote to Production** workflow in GitHub Actions with the tested tag to release that build on Google Play, the live web app, and GitHub.
* **Store listing:** Run the **GeoGame – Update Store Listing** workflow to sync `store/store_listing.txt` and `store/images/` with Google Play. It only sends what changed; `preview` lists the differences first.

---

## ⚖️ Legal & Privacy

GeoGame uses the shared [Kerem Kuyucu Auth](https://kuyucu.dev/auth) service. All policies are maintained centrally:

* 🔒 [**Privacy Policy**](https://kuyucu.dev/auth/eng/privacy)
* 📄 [**Terms of Service**](https://kuyucu.dev/auth/eng/tos)
* 🗑️ [**Delete Account**](https://kuyucu.dev/auth/eng/delete-account)

---

## 📜 License & Attributions

This project is licensed under the **GNU General Public License v3.0**. See the [LICENSE](LICENSE) file for details.

Third-party country data, GeoJSON borders, flags, and coat of arms sources are credited in [docs/ATTRIBUTIONS.md](docs/ATTRIBUTIONS.md).

---

## 🙋‍♂️ Author

- [**Kerem Kuyucu**](https://github.com/keremkuyucu)
