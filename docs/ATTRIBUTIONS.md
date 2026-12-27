# Data Sources & Attributions

GeoGame is licensed under the **GNU General Public License v3.0** (see [LICENSE](../LICENSE)). The geographic datasets and media assets referenced or bundled by the application come from the following third-party sources:

---

## 🌍 Country Metadata (`assets/countries.json`)
* **Source:** [mledoze/countries](https://github.com/mledoze/countries) ([`countries.json`](https://github.com/mledoze/countries/blob/master/countries.json)) — enriched with REST Countries v3.1 fields (`flags`, `coatOfArms`, `population`, `continents`) and custom `detailed_lat` / `detailed_lng` coordinates.
* **License:** [Open Data Commons Open Database License (ODbL) v1.0](https://opendatacommons.org/licenses/odbl/1-0/)
* **Usage:** Country names, multilingual translations, capitals, ISO codes, continents, UN membership, neighbor lists, areas, populations, and coordinates.

---

## 🗺️ Country Borders / GeoJSON (`assets/geojson/*.geojson`)
* **Source:** [mledoze/countries](https://github.com/mledoze/countries) (`data/*.geo.json`, historically derived from Thematic Mapping World Borders)
* **License:** [Open Data Commons Open Database License (ODbL) v1.0](https://opendatacommons.org/licenses/odbl/1-0/)
* **Usage:** Bundled GeoJSON polygons used in Borderline, Border Path, and Find on Map game modes, with network fallback to `mledoze/countries`.

---

## 🚩 National Flags (`assets/flags/*.webp`)
* **Source:** [Flagpedia / FlagCDN](https://flagpedia.net/) (`flagcdn.com`), derived from vector files on [Wikimedia Commons](https://commons.wikimedia.org/). One fallback flag URL (Afghanistan) points directly to Wikimedia Commons.
* **License:** Public Domain (national flags are exempt from copyright; attribution to Flagpedia & Wikimedia Commons is provided with thanks).
* **Usage:** Bundled `.webp` flag assets with network fallback URLs in `assets/countries.json`.

---

## 🛡️ Coats of Arms (Remote URLs)
* **Source:** [MainFacts](https://mainfacts.com/) (via REST Countries v3.1 `coatOfArms` URLs)
* **Usage:** Loaded dynamically at runtime in the Coat of Arms game mode; not redistributed inside this repository. National emblems and coats of arms may be subject to individual countries' heraldry or public-domain rules.

---

## 🔤 Heading Font (`assets/fonts/Nunito.ttf`)
* **Source:** [Nunito](https://github.com/googlefonts/nunito) (via [Google Fonts](https://fonts.google.com/specimen/Nunito))
* **License:** [SIL Open Font License 1.1](../assets/fonts/Nunito-OFL.txt)
* **Usage:** Bundled variable font for page, card, and dialog headings.

---

## ⚖️ Legal & Privacy
GeoGame uses the shared Kerem Kuyucu Authentication Service. For privacy, terms, and account deletion policies, please refer to the official pages:
* [Privacy Policy](https://kuyucu.dev/auth/eng/privacy)
* [Terms of Service](https://kuyucu.dev/auth/eng/tos)
* [Delete Account](https://kuyucu.dev/auth/eng/delete-account)
