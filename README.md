# 🔴 Premium Pokédex App (with Fakemon Creator & Sync)

A premium, full-featured Flutter Pokédex application powered by [PokeAPI](https://pokeapi.co/). Browse official Pokémon, view detailed stats, search in real-time, build teams, create your own custom **Fakemon**, design custom moves and abilities, and securely synchronize your data!

---

## ✨ Features

### 🔍 Pokédex & Detailed Analytics
* **Pokédex Browser** — Scrollable grid of Pokémon with infinite scroll, caching, and pull-to-refresh.
* **Detailed Info Page** — Comprehensive stats, abilities, type badges, flavor text, height/weight, and breeding information (egg groups, gender ratios, etc.).
* **Real-time Search** — Instant, debounced search across all 1000+ official Pokémon.

### 🎨 Custom Fakemon Creator
* **Fakemon Creation** — Build custom Pokémon from scratch with custom names, types, stats, and description.
* **Relation Mapping** — Link your Fakemon to existing species using custom relation types (e.g., *Mega Evolution*, *Evolution*, *Related form*) and define custom evolution/form methods (e.g., Level 60, holding Mega Stones, EV thresholds).
* **Custom Artwork** — Upload and link custom artwork/images directly to your Fakemon.

### ⚔️ Custom Moves & Abilities
* **Move Designer** — Create custom moves specifying type, damage class (physical/special/status), power, accuracy, PP, and custom description.
* **Ability Designer** — Design custom abilities with detailed flavor texts and effects.

### 👥 Team Builder & Roster Management
* **Multi-Team Builder** — Build multiple teams of up to 6 Pokémon/Fakemon with persistent storage.
* **Roster Pool** — Manage a larger roster pool of custom configurations.
* **Analytics Dashboard** — View detailed team stat tables and a full 18x18 **Type Coverage Chart** showing team resistances and weaknesses.

### 💾 Cryptographically Secure Backup & Sync
* **Integrity Validation** — Expose a robust backup system that signs `.json` backup files using `Hmac-SHA256` keys to prevent manual tampering and data corruption.
* **Granular Sync UI** — Full synchronization dashboard displaying states between local storage and backup files (e.g., *Only in App*, *Only in Backup*, *Out of Sync / Mismatched*, *Synced*), with side-by-side comparison tools.
* **Scoped Storage Bypass (Manual Recovery)** — Import and restore backup JSON files of **any name** from **any location** (cloud storage, local files, PC transfers, etc.) via the system file picker to easily bypass Android Scoped Storage folder restrictions.
* **Offline Cache** — Entire database and assets cache locally, allowing complete offline use.

---

## 🚀 Prerequisites

### 1. Install Flutter SDK
Flutter is not included in this repository. Follow the installation guide for your platform:
* **Windows**: Download and extract the SDK (e.g., to `C:\flutter`). Add `C:\flutter\bin` to your system environment `PATH` variable.
* Verify setup in a new terminal:
  ```powershell
  flutter --version
  ```

### 2. Desktop & Mobile Build Tools
* **Windows Desktop**: Install [Visual Studio 2022 Community](https://visualstudio.microsoft.com/downloads/) and select the **"Desktop development with C++"** workload during installation.
* **Android**: Install [Android Studio](https://developer.android.com/studio) to set up the Android SDK and tools. Run:
  ```powershell
  flutter doctor --android-licenses
  ```
  and accept the prompts.

---

## 📦 Getting Started

### 1. Clone & Setup Project
Navigate to the project root directory:
```powershell
cd d:\pokedex-app
```

### 2. Generate Platform Runners
Generate native runner folders (without modifying the core `lib/` Dart files):
```powershell
flutter create --project-name pokedex_app --platforms windows,android,web .
```

### 3. Fetch Packages
```powershell
flutter pub get
```

### 4. Run the App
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

---

## 📱 Building for Mobile (Android APK)

To build a standalone release `.apk` for installation on Android devices:

* **Standard APK (Easiest)**:
  ```powershell
  flutter build apk --release
  ```
* **Split APKs (Optimized size per architecture)**:
  ```powershell
  flutter build apk --split-per-abi
  ```

Locate the output file at:
`d:\pokedex-app\build\app\outputs\flutter-apk\app-release.apk`

---

## 📁 Project Structure

```
pokedex-app/
├── lib/
│   ├── main.dart                      # App entry point, global error boundaries
│   ├── models/
│   │   ├── pokemon.dart               # Pokémon / Fakemon data structures
│   │   ├── pokemon_species.dart       # Species details (breeding, egg groups)
│   │   └── team.dart                  # Team & member representations
│   ├── providers/
│   │   ├── pokemon_provider.dart      # PokeAPI pagination & cache manager
│   │   ├── team_provider.dart         # Active team builders & rosters
│   │   └── roster_provider.dart       # Roster state management
│   ├── services/
│   │   ├── backup_service.dart        # HMAC signing & file backup/restore
│   │   ├── fakemon_storage_service.dart # Local storage for custom Fakemon
│   │   ├── logger_service.dart        # Diagnostic text logging
│   │   └── poke_api_service.dart      # Network HTTP calls & local database
│   ├── screens/
│   │   ├── home_screen.dart           # Nav bar container
│   │   ├── pokedex_screen.dart        # Infinite-scroll grid
│   │   ├── pokemon_detail_screen.dart # Detailed stats layout
│   │   ├── backup_screen.dart         # Sync dashboard & manual JSON import UI
│   │   └── fakemon_creator_screen.dart # Form layout for designing Fakemons
│   └── widgets/
│       ├── offline_image.dart         # Cached networking/local image loader
│       ├── type_effectiveness_chart.dart # 18x18 resistances grid
│       └── team_stats_table.dart      # Team statistical summary
├── assets/
│   ├── data/
│   │   └── pokedex.json               # Pre-populated Pokédex data cache
│   └── hive/                          # Pre-compiled static Hive boxes
├── pubspec.yaml                       # Packages, assets and configuration
└── README.md                          # This file
```

---

## 🛠️ Troubleshooting

| Issue | Cause | Solution |
|---|---|---|
| `flutter: command not found` | Flutter SDK is not in environment variables. | Add `C:\flutter\bin` (or your installation path) to system PATH variables. |
| `No Visual Studio build tools` | Missing C++ Desktop development workload. | Install Visual Studio Community 2022 and check "Desktop development with C++". |
| `Access Denied` (Android Backup) | Scoped Storage blocks raw file-path writing. | Use the default app sandbox folder, or use the **Manual Import** picker to load any file directly. |
| `Signature verification failed` | Backup file was modified or corrupted. | Ensure your backup JSON is exported directly from the app and has not been manually edited. |

---

## 📡 PokeAPI

This app integrates data from the free [PokeAPI v2](https://pokeapi.co/):
- Runs entirely locally via high-performance cached SQLite/Hive datasets.
- Sprites and high-res artwork load dynamically from PokeAPI's open-source GitHub repositories.

---

## 📝 License

This project is created for educational and developer portfolio purposes. Pokémon and Pokémon names are trademarks of Nintendo, Game Freak, and The Pokémon Company.
