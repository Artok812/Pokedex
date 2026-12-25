# 🔥 Infer

**Infer** is a Flutter Pokédex application powered by [PokeAPI](https://pokeapi.co/). Browse official Pokémon, explore interactive evolution graphs and regional maps, build teams and custom regional Pokédexes, create custom **Fakemon**, moves, and abilities, and back up everything (including full-resolution artwork) as a portable `.zip` archive.

---

## ✨ Features

### 🔍 Pokédex & Detailed Analytics
* **Pokédex Browser** — Infinite-scroll grid with local caching, pull-to-refresh, and instant debounced search across 1000+ official Pokémon and custom Fakemon.
* **Detailed Info View** — Stats, abilities, type badges, flavor text, breeding info, obtainability/encounter locations, and an **interactive evolution graph** (pinch-to-zoom/pan, branching and regional forms).
* **Full-Res Image Viewer & Download** — Inspect official (normal/shiny) and custom artwork full-screen with zoom, and download any image at full resolution.

### 📖 Build Your Own Pokédex
* **Sequenced Regional Dex Builder** — Pull official Pokémon and custom Fakemon from the catalog into an ordered regional Pokédex with drag/step reordering, slot jump, insertion cursor, and undo/redo.
* **Live Composition Analytics** — Type & dual-type breakdown bar charts, average BST & individual stat graphs (click to sort), and evolution-stage line groupings.
* **Notes Tab & Editable Tags** — Keep regional dex notes alongside your roster and edit entry tags (such as Regional or Mega).

### 🎨 Custom Fakemon, Moves & Abilities
* **Fakemon Creator (Imagination Island)** — Create custom Pokémon from scratch with stats, types, descriptions, high-res artwork (multiple images), and custom relation links (*Mega Evolution*, *Evolution*, *Related form*).
* **Move & Ability Designers** — Create and edit custom moves and abilities and assign them to Pokémon and team members.

### 👥 Team Builder, Roster & Reference Tools
* **Multi-Team Builder & Roster Pool** — Build teams of up to 6 Pokémon/Fakemon and manage a reusable roster pool.
* **Type & Stat Analysis** — 18×18 type coverage charts and team stat summaries.
* **Reference Screens** — Browse Moves, Abilities, Items, Natures, Locations, and side-by-side Pokémon Comparisons.

### 💾 Portable ZIP Backup & Sync
* **All-in-One `.zip` Archives** — Export and restore your Pokédex data (Fakemon, teams, rosters, custom regional Pokédexes, moves, abilities) together with deduplicated full-resolution images inside a single `.zip` file.
* **Granular Sync & Diff UI** — Compare local app data against a backup archive (*Only in App*, *Only in Backup*, *Out of Sync*, *Synced*) with a side-by-side comparison dialog before restoring.
* **Offline-First Cache** — Pre-compiled Hive datasets allow full offline browsing.

---

## 🚀 Prerequisites

### 1. Install Flutter SDK
Flutter is not included in this repository.
* **Windows**: Download and extract the SDK (e.g., to `C:\flutter`) and add `C:\flutter\bin` to your `PATH`.
* Verify setup:
  ```powershell
  flutter --version
  ```

### 2. Platform Build Tools
* **Android**: Install [Android Studio](https://developer.android.com/studio) and accept SDK licenses:
  ```powershell
  flutter doctor --android-licenses
  ```
* **Windows Desktop**: Install [Visual Studio 2022 Community](https://visualstudio.microsoft.com/downloads/) with the **"Desktop development with C++"** workload.

---

## 📦 Getting Started

```powershell
cd d:\pokedex-app
flutter pub get
```

### Run the App
* **Android Emulator / Device**:
  ```powershell
  flutter run
  ```
* **Windows Desktop**:
  ```powershell
  flutter run -d windows
  ```
* **Web (Chrome)**:
  ```powershell
  flutter run -d chrome
  ```

### Run Tests & Analyzer
```powershell
flutter analyze lib/
flutter test
```

---

## 📱 Building for Android (APK)

* **Release APK**:
  ```powershell
  flutter build apk --release
  ```
* **Split APKs (smaller per-ABI builds)**:
  ```powershell
  flutter build apk --split-per-abi
  ```

Output APK location:
`d:\pokedex-app\build\app\outputs\flutter-apk\infer.apk`

### Regenerating App Icons
Icons are configured via [flutter_launcher_icons.yaml](flutter_launcher_icons.yaml) using `assets/images/app_icon.png` and `assets/images/app_icon_foreground.png`. After changing them, run:
```powershell
dart run flutter_launcher_icons
```

---

## 📁 Project Structure

```text
pokedex-app/
├── lib/
│   ├── main.dart                          # App entry point & providers
│   ├── data/
│   │   └── regions_catalog_data.dart      # Region map metadata & landmarks
│   ├── models/                            # Data models (Pokémon, species, team, dex, etc.)
│   ├── providers/                         # State management (Pokémon, team, roster, regional dex)
│   ├── services/
│   │   ├── backup_service.dart            # ZIP v2 backup/restore & image deduplication
│   │   ├── fakemon_storage_service.dart   # Local Fakemon storage
│   │   ├── obtainability_service.dart     # Encounter/obtainability lookups
│   │   ├── poke_api_service.dart          # PokeAPI & local Hive data access
│   │   ├── regional_dex_evolution_analyzer.dart # Evo-stage grouping for custom dexes
│   │   ├── regional_dex_storage_service.dart    # Custom regional dex persistence
│   │   ├── region_map_service.dart        # Map asset resolution
│   │   ├── roster_storage_service.dart    # Roster storage
│   │   ├── team_storage_service.dart      # Team storage
│   │   ├── location_service.dart          # Location data service
│   │   ├── logger_service.dart            # Diagnostic logging
│   │   └── update_service.dart            # App update checks
│   ├── screens/                           # App screens (Pokédex, Build Pokédex, Fakemon, Teams, Maps, Backup, etc.)
│   ├── utils/                             # Shared helpers & color constants
│   └── widgets/
│       ├── dialogs/                       # Compare/choose, obtainability, image viewer dialogs
│       ├── maps/                          # Landmarks bottom sheet & map UI
│       ├── regional_dex/                  # Sequence tab, analytics, & pill widgets
│       ├── sheets/                        # Team & roster selector bottom sheets
│       ├── interactive_evolution_graph.dart
│       ├── offline_image.dart
│       ├── pokemon_detail_inline.dart
│       ├── team_stats_table.dart
│       └── type_effectiveness_chart.dart
├── assets/
│   ├── data/                              # Pre-populated JSON datasets
│   ├── hive/                              # Pre-compiled Hive boxes
│   └── images/                            # App icons, logo, sprites, & regional maps
├── test/                                  # Unit & widget tests
├── flutter_launcher_icons.yaml            # Launcher icon generation config
├── pubspec.yaml                           # Dependencies & assets
└── README.md                              # This file
```

---

## 🛠️ Troubleshooting

| Issue | Cause | Solution |
|---|---|---|
| `flutter: command not found` | Flutter SDK is not on `PATH`. | Add `C:\flutter\bin` (or your SDK location) to your system `PATH`. |
| `No Visual Studio build tools` | Missing C++ Desktop workload. | Install Visual Studio Community 2022 with "Desktop development with C++". |
| Backup file cannot be read or fails verification | Archive was corrupted or edited outside the app. | Pick a `.zip` backup exported directly by **Infer**. |
| Old app version shows on emulator | Stale build installed on the emulator. | Run `flutter clean` or uninstall the existing app on the emulator before `flutter run`. |

---

## 📡 PokeAPI

Data is powered by [PokeAPI v2](https://pokeapi.co/), cached locally in Hive boxes for fast offline use, with artwork fetched on demand when online.

---

## 📝 License

Created for educational and personal use. Pokémon and Pokémon names are trademarks of Nintendo, Game Freak, and The Pokémon Company.
