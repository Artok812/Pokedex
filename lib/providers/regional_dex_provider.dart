import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/pokemon.dart';
import '../models/regional_dex.dart';
import '../services/fakemon_storage_service.dart';
import '../services/poke_api_service.dart';
import '../services/regional_dex_storage_service.dart';
import 'pokemon_provider.dart';

/// Manages user-created Regional Pokédexes with instant Hive auto-save and a
/// shared insertion cursor for placing entries directly into a sequence slot.
class RegionalDexProvider with ChangeNotifier {
  final RegionalDexStorage _storage;
  List<RegionalDex> _dexes = [];
  String? _activeDexId;
  int? _insertAfterSlotIndex;

  List<RegionalDex> get dexes => _dexes;
  int? get insertAfterSlotIndex => _insertAfterSlotIndex;

  RegionalDex? get activeDex {
    if (_activeDexId == null) return null;
    try {
      return _dexes.firstWhere((d) => d.id == _activeDexId);
    } catch (_) {
      return _dexes.isNotEmpty ? _dexes.first : null;
    }
  }

  RegionalDexProvider({RegionalDexStorage? storage})
      : _storage = storage ?? const HiveRegionalDexStorage() {
    _loadDexes();
  }

  void reload() {
    _loadDexes();
  }

  void _saveActiveDexId(String? id) {
    if (!Hive.isBoxOpen('ui_state_box')) return;
    final box = Hive.box<String>('ui_state_box');
    if (id == null) {
      box.delete('last_active_dex_id');
    } else {
      box.put('last_active_dex_id', id);
    }
  }

  String? _loadActiveDexId() {
    if (!Hive.isBoxOpen('ui_state_box')) return null;
    return Hive.box<String>('ui_state_box').get('last_active_dex_id');
  }

  void _loadDexes() {
    _dexes = _storage.loadAllDexes();
    if (_dexes.isEmpty) {
      _activeDexId = null;
      _saveActiveDexId(null);
    } else if (_activeDexId == null || !_dexes.any((d) => d.id == _activeDexId)) {
      final savedId = _loadActiveDexId();
      if (savedId != null && _dexes.any((d) => d.id == savedId)) {
        _activeDexId = savedId;
      } else {
        _activeDexId = _dexes.first.id;
      }
    }
    _clampCursor();
    notifyListeners();
  }

  void _clampCursor() {
    final dex = activeDex;
    if (dex == null || dex.pokemonIds.isEmpty) {
      _insertAfterSlotIndex = null;
      return;
    }
    if (_insertAfterSlotIndex != null &&
        _insertAfterSlotIndex! >= dex.pokemonIds.length) {
      _insertAfterSlotIndex = dex.pokemonIds.length - 1;
    }
  }

  void setActiveDex(String id) {
    if (_activeDexId == id) return;
    _activeDexId = id;
    _saveActiveDexId(id);
    _insertAfterSlotIndex = null;
    notifyListeners();
  }

  void createDex(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final dex = RegionalDex(name: trimmed);
    _dexes.insert(0, dex);
    _activeDexId = dex.id;
    _saveActiveDexId(dex.id);
    _insertAfterSlotIndex = null;
    _storage.saveDex(dex);
    _storage.saveDexOrder(_dexes.map((d) => d.id).toList());
    notifyListeners();
  }

  void renameDex(String id, String newName) {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    final idx = _dexes.indexWhere((d) => d.id == id);
    if (idx == -1) return;
    _dexes[idx].name = trimmed;
    _storage.saveDex(_dexes[idx]);
    notifyListeners();
  }

  void deleteDex(String id) {
    _dexes.removeWhere((d) => d.id == id);
    if (_activeDexId == id) {
      _activeDexId = _dexes.isNotEmpty ? _dexes.first.id : null;
      _saveActiveDexId(_activeDexId);
      _insertAfterSlotIndex = null;
    }
    _storage.deleteDex(id);
    _storage.saveDexOrder(_dexes.map((d) => d.id).toList());
    notifyListeners();
  }

  /// Handles Flutter's ReorderableListView convention where [newIndex] > [oldIndex]
  /// includes the removed item offset.
  void reorderFromListView(int oldIndex, int newIndex) {
    if (oldIndex < newIndex) newIndex -= 1;
    reorderDirect(oldIndex, newIndex);
  }

  void reorderDexes(int oldIndex, int newIndex) {
    if (oldIndex < newIndex) newIndex -= 1;
    reorderDexesDirect(oldIndex, newIndex);
  }

  void reorderDexesDirect(int oldIndex, int newIndex) {
    final item = _dexes.removeAt(oldIndex);
    _dexes.insert(newIndex, item);
    _storage.saveDexOrder(_dexes.map((d) => d.id).toList());
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Shared Insertion Cursor
  // ---------------------------------------------------------------------------

  void toggleInsertionCursor(int zeroBasedIndex) {
    final dex = activeDex;
    if (dex == null || zeroBasedIndex < 0 || zeroBasedIndex >= dex.pokemonIds.length) {
      return;
    }
    _insertAfterSlotIndex =
        (_insertAfterSlotIndex == zeroBasedIndex) ? null : zeroBasedIndex;
    notifyListeners();
  }

  void clearInsertionCursor() {
    if (_insertAfterSlotIndex == null) return;
    _insertAfterSlotIndex = null;
    notifyListeners();
  }

  /// Zero-based index where the next "Insert #N" action will place an entry.
  int get nextInsertIndex {
    final dex = activeDex;
    if (dex == null) return 0;
    if (_insertAfterSlotIndex == null) return dex.pokemonIds.length;
    return (_insertAfterSlotIndex! + 1).clamp(0, dex.pokemonIds.length);
  }

  // ---------------------------------------------------------------------------
  // Sequence Editing (Instant Auto-Save)
  // ---------------------------------------------------------------------------

  /// Appends [pokemonId] at the end of the active dex. Returns the 1-based slot
  /// number if added, or null if already present.
  int? appendPokemon(int pokemonId) {
    final dex = activeDex;
    if (dex == null || dex.pokemonIds.contains(pokemonId)) return null;
    dex.pokemonIds.add(pokemonId);
    _storage.saveDex(dex);
    notifyListeners();
    return dex.pokemonIds.length;
  }

  /// Appends multiple [pokemonIds] at the end of the active dex in order,
  /// ignoring any that are already present. Returns how many were added.
  int appendManyPokemon(List<int> pokemonIds) {
    final dex = activeDex;
    if (dex == null || pokemonIds.isEmpty) return 0;
    final existing = dex.pokemonIds.toSet();
    int added = 0;
    for (final id in pokemonIds) {
      if (existing.add(id)) {
        dex.pokemonIds.add(id);
        added++;
      }
    }
    if (added > 0) {
      _storage.saveDex(dex);
      notifyListeners();
    }
    return added;
  }

  /// Inserts [pokemonId] right after [_insertAfterSlotIndex] (or at end if
  /// no cursor is pinned), and advances the cursor so sequential additions
  /// stay grouped together. Returns the 1-based slot number if added, or null
  /// if already present.
  int? insertAtCursor(int pokemonId) {
    final dex = activeDex;
    if (dex == null || dex.pokemonIds.contains(pokemonId)) return null;
    final targetIdx = nextInsertIndex;
    dex.pokemonIds.insert(targetIdx, pokemonId);
    if (_insertAfterSlotIndex != null) {
      _insertAfterSlotIndex = targetIdx;
    }
    _storage.saveDex(dex);
    notifyListeners();
    return targetIdx + 1;
  }

  int? removeAt(int zeroBasedIndex) {
    final dex = activeDex;
    if (dex == null ||
        zeroBasedIndex < 0 ||
        zeroBasedIndex >= dex.pokemonIds.length) {
      return null;
    }
    final removedId = dex.pokemonIds.removeAt(zeroBasedIndex);
    _clampCursor();
    _storage.saveDex(dex);
    notifyListeners();
    return removedId;
  }

  bool moveStep(int zeroBasedIndex, int delta) {
    final dex = activeDex;
    if (dex == null) return false;
    final targetIdx = zeroBasedIndex + delta;
    if (zeroBasedIndex < 0 ||
        zeroBasedIndex >= dex.pokemonIds.length ||
        targetIdx < 0 ||
        targetIdx >= dex.pokemonIds.length) {
      return false;
    }
    final moved = dex.pokemonIds.removeAt(zeroBasedIndex);
    dex.pokemonIds.insert(targetIdx, moved);
    _storage.saveDex(dex);
    notifyListeners();
    return true;
  }

  /// Handles reordering where [newIndex] is already the target list index.
  void reorderDirect(int oldIndex, int newIndex) {
    final dex = activeDex;
    if (dex == null) return;
    if (oldIndex < 0 ||
        oldIndex >= dex.pokemonIds.length ||
        newIndex < 0 ||
        newIndex >= dex.pokemonIds.length ||
        oldIndex == newIndex) {
      return;
    }
    final moved = dex.pokemonIds.removeAt(oldIndex);
    dex.pokemonIds.insert(newIndex, moved);
    _storage.saveDex(dex);
    notifyListeners();
  }

  /// Moves the item at [zeroBasedIndex] directly to [oneBasedTargetSlot],
  /// cascading surrounding IDs cleanly. Returns the final 1-based slot.
  int? moveToSlot(int zeroBasedIndex, int oneBasedTargetSlot) {
    final dex = activeDex;
    if (dex == null ||
        zeroBasedIndex < 0 ||
        zeroBasedIndex >= dex.pokemonIds.length) {
      return null;
    }
    final targetIdx =
        (oneBasedTargetSlot - 1).clamp(0, dex.pokemonIds.length - 1);
    if (targetIdx == zeroBasedIndex) return targetIdx + 1;
    final moved = dex.pokemonIds.removeAt(zeroBasedIndex);
    dex.pokemonIds.insert(targetIdx, moved);
    _storage.saveDex(dex);
    notifyListeners();
    return targetIdx + 1;
  }

  void updateNotes(String notes) {
    final dex = activeDex;
    if (dex == null || dex.notes == notes) return;
    dex.notes = notes;
    _storage.saveDex(dex);
    notifyListeners();
  }

  void setPokemonTags(
    int pokemonId, {
    required bool isRegional,
    required bool isMega,
  }) {
    final dex = activeDex;
    if (dex == null) return;
    dex.tagOverrides[pokemonId] = [
      if (isRegional) 'regional',
      if (isMega) 'mega',
    ];
    _storage.saveDex(dex);
    notifyListeners();
  }

  void resetPokemonTags(int pokemonId) {
    final dex = activeDex;
    if (dex == null) return;
    if (dex.tagOverrides.remove(pokemonId) != null) {
      _storage.saveDex(dex);
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // Master Catalog & Entry Resolution
  // ---------------------------------------------------------------------------

  static bool _isOfficialRegional(String rawName) {
    final lower = rawName.toLowerCase();
    return lower.endsWith('-alola') ||
        lower.endsWith('-galar') ||
        lower.endsWith('-hisui') ||
        lower.endsWith('-paldea') ||
        lower.contains('-alola-') ||
        lower.contains('-galar-') ||
        lower.contains('-hisui-') ||
        lower.contains('-paldea-');
  }

  static bool _isOfficialMega(String rawName) {
    final lower = rawName.toLowerCase();
    return lower.endsWith('-mega') ||
        lower.endsWith('-mega-x') ||
        lower.endsWith('-mega-y') ||
        lower.endsWith('-primal');
  }

  static bool _isCustomRegional(Pokemon fakemon) {
    if (fakemon.customRelationType == 'variant') return true;
    final variantOf = fakemon.effectiveVariantOf;
    if (variantOf != null && variantOf.trim().isNotEmpty) return true;
    final lower = fakemon.name.toLowerCase();
    return lower.startsWith('alolan ') ||
        lower.startsWith('galarian ') ||
        lower.startsWith('hisuian ') ||
        lower.startsWith('paldean ') ||
        lower.contains('(regional') ||
        lower.contains('-alola') ||
        lower.contains('-galar') ||
        lower.contains('-hisui') ||
        lower.contains('-paldea');
  }

  static bool _isCustomMega(Pokemon fakemon) {
    if (fakemon.customRelationType == 'mega') return true;
    final lower = fakemon.name.toLowerCase();
    return lower.startsWith('mega ') ||
        lower.endsWith(' mega') ||
        lower.contains('-mega');
  }

  /// Builds the unified catalog combining Imagination Island Fakemon and the
  /// Official Pokédex dataset.
  static List<CatalogPokemonEntry> buildCatalogEntries(
    PokemonProvider pokemonProvider, {
    int Function(int id)? statTotalLookup,
    Map<String, int> Function(int id)? statMapLookup,
  }) {
    final entries = <CatalogPokemonEntry>[];
    final seenIds = <int>{};
    final statLookup =
        statTotalLookup ??
        (int id) => PokeApiService.getPokemonStatSync(id, 'total');
    final statsLookup =
        statMapLookup ??
        (int id) => {
          for (final key in CatalogPokemonEntry.coreStatKeys)
            key: PokeApiService.getPokemonStatSync(id, key),
        };

    // 1. Custom Fakemon from Imagination Island
    final fakemonList = FakemonStorageService.loadAllFakemon();
    for (final fm in fakemonList) {
      if (!seenIds.add(fm.id)) continue;
      final bst = fm.stats.values.fold<int>(0, (sum, v) => sum + v);
      entries.add(
        CatalogPokemonEntry(
          id: fm.id,
          natId: null,
          name: fm.displayName,
          rawName: fm.name,
          isCustom: true,
          isRegional: _isCustomRegional(fm),
          isMega: _isCustomMega(fm),
          types: fm.types.map((t) => t.toLowerCase()).toList(),
          bst: bst,
          baseStats: Map<String, int>.from(fm.stats),
        ),
      );
    }

    // 2. Official Pokédex records
    final typesMap = pokemonProvider.pokemonTypesMap;
    for (final item in pokemonProvider.allPokemonList) {
      if (!seenIds.add(item.id)) continue;
      final types =
          typesMap[item.id.toString()] ??
          typesMap[item.name.toLowerCase()] ??
          const <String>[];
      final speciesId = PokeApiService.getSpeciesIdForVariety(item.id);
      entries.add(
        CatalogPokemonEntry(
          id: item.id,
          natId: speciesId > 0 ? speciesId : item.id,
          name: item.displayName,
          rawName: item.name,
          isCustom: false,
          isRegional: _isOfficialRegional(item.name),
          isMega: _isOfficialMega(item.name),
          types: types.map((t) => t.toLowerCase()).toList(),
          bst: statLookup(item.id),
          baseStats: statsLookup(item.id),
        ),
      );
    }

    return entries;
  }
}
