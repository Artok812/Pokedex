import 'dart:math' as math;
import '../models/evolution_chain.dart';
import '../models/pokemon.dart';
import '../models/pokemon_species.dart';
import '../models/regional_dex.dart';
import 'fakemon_storage_service.dart';
import 'poke_api_service.dart';

class EvolutionLineGroup {
  final int stageCount;
  final List<CatalogPokemonEntry> entries;

  const EvolutionLineGroup({
    required this.stageCount,
    required this.entries,
  });
}

class EvolutionStageBreakdown {
  final Map<int, List<EvolutionLineGroup>> linesByStage;

  const EvolutionStageBreakdown({required this.linesByStage});

  List<int> get stageCounts => linesByStage.keys.toList()..sort();
}

/// Computes evolution stage counts and grouped lines strictly over the Pokémon
/// currently present in a Regional Pokédex. Missing middle stages (e.g., having
/// Houndour + Mega Houndoom without Houndoom) split into separate lines.
class RegionalDexEvolutionAnalyzer {
  static String _normalizeSlug(String name) {
    return name
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'\s+'), '-')
        .replaceAll('.', '')
        .replaceAll("'", '');
  }

  static String _regionSuffix(CatalogPokemonEntry entry) {
    final lower = entry.rawName.toLowerCase();
    if (lower.endsWith('-alola') || lower.contains('-alola-')) return 'alola';
    if (lower.endsWith('-galar') || lower.contains('-galar-')) return 'galar';
    if (lower.endsWith('-hisui') || lower.contains('-hisui-')) return 'hisui';
    if (lower.endsWith('-paldea') || lower.contains('-paldea-')) return 'paldea';
    final disp = entry.name.toLowerCase();
    if (disp.startsWith('alolan ')) return 'alola';
    if (disp.startsWith('galarian ')) return 'galar';
    if (disp.startsWith('hisuian ')) return 'hisui';
    if (disp.startsWith('paldean ')) return 'paldea';
    return 'standard';
  }

  static bool _isDetailCompatible(
    CatalogPokemonEntry parent,
    CatalogPokemonEntry child,
    Map<String, dynamic> detail,
    String parentDefaultSlug, {
    bool childIsSingleVariety = false,
  }) {
    final parentRegion = _regionSuffix(parent);
    final childRegion = _regionSuffix(child);
    bool matchedExplicitBaseForm = false;

    final baseForm = detail['base_form'];
    if (baseForm is Map && baseForm['name'] != null) {
      if (baseForm['name'].toString().toLowerCase() !=
          parent.rawName.toLowerCase()) {
        return false;
      }
      matchedExplicitBaseForm = true;
    } else {
      final region = detail['region'];
      if (region == null) {
        if (parentRegion != childRegion) return false;
      } else {
        final isParentDefault =
            parent.rawName.toLowerCase() == parentDefaultSlug ||
            parentRegion == 'standard';
        if (!isParentDefault) return false;
      }
    }

    final region = detail['region'];
    if (region is Map && region['name'] != null) {
      final regName = region['name'].toString().toLowerCase();
      return childRegion == regName ||
          child.rawName.toLowerCase().endsWith('-$regName');
    }

    if (matchedExplicitBaseForm && childIsSingleVariety) {
      return true;
    }

    return childRegion == parentRegion;
  }

  static String? _stripMegaHint(String name) {
    var lower = name.toLowerCase().trim();
    if (lower.endsWith(' x') || lower.endsWith(' y') ||
        lower.endsWith('-x') || lower.endsWith('-y')) {
      lower = lower.substring(0, lower.length - 2).trim();
    }
    if (lower.startsWith('mega ')) {
      return lower.substring(5).trim();
    }
    if (lower.endsWith(' mega')) {
      return lower.substring(0, lower.length - 5).trim();
    }
    if (lower.contains('-mega')) {
      return lower.replaceAll('-mega', '').trim();
    }
    return null;
  }

  static Future<EvolutionStageBreakdown> analyze({
    required List<CatalogPokemonEntry> dexEntries,
    Future<PokemonSpecies> Function(int speciesId)? fetchSpecies,
    Future<EvolutionChain> Function(String url)? fetchChain,
    List<Pokemon> Function()? loadFakemon,
    int Function(int varietyId)? varietyToSpeciesId,
  }) async {
    if (dexEntries.isEmpty) {
      return const EvolutionStageBreakdown(linesByStage: {});
    }

    final api = PokeApiService();
    final speciesFetcher =
        fetchSpecies ?? ((int id) => api.fetchPokemonSpecies(id));
    final chainFetcher =
        fetchChain ?? ((String url) => api.fetchEvolutionChain(url));
    final fakemonLoader = loadFakemon ?? FakemonStorageService.loadAllFakemon;
    final speciesResolver =
        varietyToSpeciesId ?? PokeApiService.getSpeciesIdForVariety;

    final entryById = <int, CatalogPokemonEntry>{
      for (final e in dexEntries) e.id: e,
    };
    final orderIndex = <int, int>{
      for (int i = 0; i < dexEntries.length; i++) dexEntries[i].id: i,
    };
    final childrenOf = <int, Set<int>>{
      for (final e in dexEntries) e.id: <int>{},
    };
    final parentsOf = <int, Set<int>>{
      for (final e in dexEntries) e.id: <int>{},
    };
    final undirected = <int, Set<int>>{
      for (final e in dexEntries) e.id: <int>{},
    };

    void addEdge(int parentId, int childId) {
      if (parentId == childId) return;
      if (!entryById.containsKey(parentId) || !entryById.containsKey(childId)) {
        return;
      }
      childrenOf[parentId]!.add(childId);
      parentsOf[childId]!.add(parentId);
      undirected[parentId]!.add(childId);
      undirected[childId]!.add(parentId);
    }

    // 1. Group official dex entries by species ID
    final entriesBySpeciesId = <int, List<CatalogPokemonEntry>>{};
    for (final entry in dexEntries) {
      if (entry.id <= 0) continue;
      final spId = speciesResolver(entry.id);
      entriesBySpeciesId.putIfAbsent(spId, () => []).add(entry);
    }

    // 2. Load official species and unique evolution chains
    final speciesMap = <int, PokemonSpecies>{};
    final chainsByUrl = <String, EvolutionChain>{};

    await Future.wait(
      entriesBySpeciesId.keys.map((spId) async {
        try {
          final sp = await speciesFetcher(spId);
          speciesMap[spId] = sp;
        } catch (_) {
          // Ignore unavailable offline species
        }
      }),
    );

    final uniqueChainUrls = <String>{
      for (final sp in speciesMap.values)
        if (sp.evolutionChainUrl != null && sp.evolutionChainUrl!.isNotEmpty)
          sp.evolutionChainUrl!,
    };

    await Future.wait(
      uniqueChainUrls.map((url) async {
        try {
          final chain = await chainFetcher(url);
          chainsByUrl[url] = chain;
        } catch (_) {
          // Ignore unavailable chain
        }
      }),
    );

    // 3. Official Rule A: connect Mega / Primal forms to their non-mega base
    // variety of the same species (only if that base variety is in the dex).
    for (final spEntry in entriesBySpeciesId.entries) {
      final spId = spEntry.key;
      final list = spEntry.value;
      final nonMegas = list.where((e) => !e.isMega).toList();
      if (nonMegas.isEmpty) continue;

      final defaultBase = nonMegas.firstWhere(
        (e) => e.id == spId || _regionSuffix(e) == 'standard',
        orElse: () => nonMegas.first,
      );

      for (final mega in list.where((e) => e.isMega)) {
        final megaRegion = _regionSuffix(mega);
        final matchingBase = nonMegas.firstWhere(
          (b) => _regionSuffix(b) == megaRegion,
          orElse: () => defaultBase,
        );
        addEdge(matchingBase.id, mega.id);
      }
    }

    // 4. Official Rule B: connect parent -> child species in loaded chains
    for (final chain in chainsByUrl.values) {
      void walk(EvolutionNode node) {
        final parentSpId = node.pokemon.id;
        final parentCandidates =
            entriesBySpeciesId[parentSpId]?.where((e) => !e.isMega).toList() ??
            const <CatalogPokemonEntry>[];
        final parentDefaultSlug =
            speciesMap[parentSpId]?.name.toLowerCase() ??
            node.pokemon.name.toLowerCase();

        for (final childNode in node.evolvesTo) {
          final childSpId = childNode.pokemon.id;
          final childCandidates =
              entriesBySpeciesId[childSpId]?.where((e) => !e.isMega).toList() ??
              const <CatalogPokemonEntry>[];

          final childIsSingleVariety =
              (speciesMap[childSpId]?.varieties.length ?? 0) == 1;

          for (final p in parentCandidates) {
            for (final c in childCandidates) {
              bool matched = false;
              if (childNode.evolutionDetails.isEmpty) {
                matched = _regionSuffix(p) == _regionSuffix(c);
              } else {
                for (final rawDetail in childNode.evolutionDetails) {
                  if (rawDetail is Map<String, dynamic> &&
                      _isDetailCompatible(
                        p,
                        c,
                        rawDetail,
                        parentDefaultSlug,
                        childIsSingleVariety: childIsSingleVariety,
                      )) {
                    matched = true;
                    break;
                  } else if (rawDetail is Map &&
                      _isDetailCompatible(
                        p,
                        c,
                        Map<String, dynamic>.from(rawDetail),
                        parentDefaultSlug,
                        childIsSingleVariety: childIsSingleVariety,
                      )) {
                    matched = true;
                    break;
                  }
                }
              }
              if (matched) {
                addEdge(p.id, c.id);
              }
            }
          }
          walk(childNode);
        }
      }

      walk(chain.root);
    }

    // 5. Custom Fakemon edges (supports both Fakemon<->Fakemon & Official<->Fakemon,
    // plus user-edited Mega tags).
    final dexSlugMap = <String, int>{};
    for (final e in dexEntries) {
      dexSlugMap.putIfAbsent(_normalizeSlug(e.name), () => e.id);
      dexSlugMap.putIfAbsent(_normalizeSlug(e.rawName), () => e.id);
    }

    int? resolveInDex(String? targetName) {
      if (targetName == null || targetName.trim().isEmpty) return null;
      final slug = _normalizeSlug(targetName);
      if (dexSlugMap.containsKey(slug)) return dexSlugMap[slug];
      final officialId = PokeApiService.getPokemonIdByNameSync(slug);
      if (officialId != null && entryById.containsKey(officialId)) {
        return officialId;
      }
      return null;
    }

    final customList = fakemonLoader();
    for (final fm in customList) {
      final fmEntry = entryById[fm.id];
      if (fmEntry == null) continue;

      String? fromTarget = fm.effectiveEvolvesFrom;
      if ((fromTarget == null || fromTarget.trim().isEmpty) &&
          fm.customRelationType == 'related' &&
          fm.customRelationTarget != null &&
          fm.customRelationTarget!.trim().isNotEmpty) {
        final lowerName = fm.name.toLowerCase();
        if (lowerName.contains('bond') ||
            lowerName.contains('ash') ||
            lowerName.contains('transform') ||
            lowerName.contains('active')) {
          fromTarget = fm.customRelationTarget;
        }
      }
      if ((fromTarget == null || fromTarget.trim().isEmpty) && fmEntry.isMega) {
        if (fm.customRelationType != 'variant' &&
            fm.customRelationTarget != null &&
            fm.customRelationTarget!.trim().isNotEmpty) {
          fromTarget = fm.customRelationTarget;
        } else {
          fromTarget = _stripMegaHint(fmEntry.name) ?? _stripMegaHint(fmEntry.rawName);
        }
      }
      final parentId = resolveInDex(fromTarget);
      if (parentId != null) {
        addEdge(parentId, fm.id);
      }

      final childId = resolveInDex(fm.effectiveEvolvesTo);
      if (childId != null) {
        addEdge(fm.id, childId);
      }
    }

    // 6. Partition into connected components, compute max stage depth & order
    final visited = <int>{};
    final linesByStage = <int, List<EvolutionLineGroup>>{};

    for (final startEntry in dexEntries) {
      if (visited.contains(startEntry.id)) continue;

      final compIds = <int>[];
      final queue = <int>[startEntry.id];
      visited.add(startEntry.id);

      while (queue.isNotEmpty) {
        final cur = queue.removeAt(0);
        compIds.add(cur);
        for (final nb in undirected[cur]!) {
          if (visited.add(nb)) {
            queue.add(nb);
          }
        }
      }

      // Compute longest directed chain length in this component
      final memoHeight = <int, int>{};
      int maxChainFrom(int u, Set<int> path) {
        if (memoHeight.containsKey(u)) return memoHeight[u]!;
        path.add(u);
        int bestChild = 0;
        for (final v in childrenOf[u]!) {
          if (!path.contains(v)) {
            bestChild = math.max(bestChild, maxChainFrom(v, path));
          }
        }
        path.remove(u);
        final res = 1 + bestChild;
        memoHeight[u] = res;
        return res;
      }

      int stageCount = 1;
      for (final id in compIds) {
        stageCount = math.max(stageCount, maxChainFrom(id, <int>{}));
      }

      // Compute stage rank from roots for clean left-to-right display ordering
      final rank = <int, int>{for (final id in compIds) id: 0};
      final roots = compIds
          .where((id) => parentsOf[id]!.isEmpty)
          .toList()
        ..sort((a, b) => orderIndex[a]!.compareTo(orderIndex[b]!));

      final bfs = List<int>.from(roots);
      final seenRank = Set<int>.from(roots);
      int safety = 0;
      while (bfs.isNotEmpty && safety < compIds.length * 4) {
        safety++;
        final cur = bfs.removeAt(0);
        for (final child in childrenOf[cur]!) {
          final nextRank = rank[cur]! + 1;
          if (nextRank > rank[child]! && nextRank <= compIds.length) {
            rank[child] = nextRank;
          }
          if (seenRank.add(child) || rank[child] == nextRank) {
            bfs.add(child);
          }
        }
      }

      compIds.sort((a, b) {
        final cmp = rank[a]!.compareTo(rank[b]!);
        return cmp != 0 ? cmp : orderIndex[a]!.compareTo(orderIndex[b]!);
      });

      final lineEntries = [for (final id in compIds) entryById[id]!];
      linesByStage
          .putIfAbsent(stageCount, () => [])
          .add(EvolutionLineGroup(stageCount: stageCount, entries: lineEntries));
    }

    return EvolutionStageBreakdown(linesByStage: linesByStage);
  }
}
