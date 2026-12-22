import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import '../models/pokemon.dart';
import '../models/pokemon_species.dart';
import '../models/evolution_chain.dart';
import '../providers/pokemon_provider.dart';
import '../services/poke_api_service.dart';
import '../services/fakemon_storage_service.dart';
import '../services/obtainability_service.dart';
import 'type_badge.dart';
import 'stat_bar.dart';
import 'offline_image.dart';
import 'interactive_evolution_graph.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../utils/app_colors.dart';

class PokemonDetailInline extends StatefulWidget {
  final int pokemonId;

  const PokemonDetailInline({super.key, required this.pokemonId});

  @override
  State<PokemonDetailInline> createState() => _PokemonDetailInlineState();
}

class _PokemonDetailInlineState extends State<PokemonDetailInline> {
  Pokemon? _pokemon;
  PokemonSpecies? _species;
  EvolutionChain? _evolutionChain;
  bool _isLoading = true;
  String? _error;

  String? _expandedAbilityName;
  String? _expandedAbilityText;
  bool _isLoadingAbility = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(covariant PokemonDetailInline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pokemonId != widget.pokemonId) {
      _loadData();
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
      _expandedAbilityName = null;
      _expandedAbilityText = null;
    });
    try {
      final provider = context.read<PokemonProvider>();
      final speciesId = PokeApiService.getSpeciesIdForVariety(widget.pokemonId);

      final results = await Future.wait([
        provider.fetchPokemonDetail(widget.pokemonId),
        provider.fetchPokemonSpecies(speciesId),
      ]);

      final pokemon = results[0] as Pokemon;
      final species = results[1] as PokemonSpecies;

      // Ensure official Pokédex names are loaded when resolving Fakemon links
      if (pokemon.isCustom && provider.allPokemonList.isEmpty) {
        try {
          await provider.searchPokemon('');
        } catch (_) {}
      }

      EvolutionChain? evoChain;

      // =========================================================================
      // ARCHITECTURAL DECISION: Evolution Chain Loading & Fakemon Scoping
      // -------------------------------------------------------------------------
      // Custom Pokémon (Fakemon created on Imagination Island) are strictly scoped
      // and isolated. They are ONLY accessible in:
      //   1) Imagination Island page
      //   2) Rotating Roster pool & teams
      //   3) Compare Pokémon tool
      //
      // To preserve the purity of the official Pokédex, official Pokémon (id > 0)
      // must NEVER have custom Fakemon injected into their evolution trees.
      //
      // If the current Pokémon IS a custom Fakemon, we traverse up its custom
      // 'evolvesFrom' or 'customRelationTarget' links to find the true root of its
      // branch (which may terminate at an official species or another Fakemon).
      // =========================================================================
      // 1. Find the absolute root of the chain (could be official or custom)
      var rootMon = pokemon;
      bool isOfficialRoot = !pokemon.isCustom;
      int? officialRootId = !pokemon.isCustom ? pokemon.id : null;

      if (pokemon.isCustom) {
        final allCustomForUpward = FakemonStorageService.loadAllFakemon();
        final visitedCustomIds = <int>{rootMon.id};

        while (rootMon.isCustom) {
          // Only traverse upward along actual evolution links (never regional variants).
          String? targetName = rootMon.effectiveEvolvesFrom;
          if ((targetName == null || targetName.trim().isEmpty) &&
              rootMon.customRelationType == 'related' &&
              (rootMon.name.toLowerCase().contains('bond') ||
                  rootMon.name.toLowerCase().contains('ash') ||
                  rootMon.name.toLowerCase().contains('transform') ||
                  rootMon.name.toLowerCase().contains('active'))) {
            targetName = rootMon.customRelationTarget;
          }

          // Fallback: check reverse `evolvesTo` links pointing to this Fakemon
          if (targetName == null || targetName.trim().isEmpty) {
            final curSlug = _normalizeNameSlug(rootMon.name);
            final curDisplaySlug = _normalizeNameSlug(rootMon.displayName);
            for (final candidate in allCustomForUpward) {
              if (visitedCustomIds.contains(candidate.id)) continue;
              final toName = candidate.effectiveEvolvesTo;
              if (toName != null) {
                final toSlug = _normalizeNameSlug(toName);
                if (toSlug == curSlug || toSlug == curDisplaySlug) {
                  targetName = candidate.name;
                  break;
                }
              }
            }
          }

          if (targetName == null || targetName.trim().isEmpty) break;

          final targetId = _findPokemonIdByName(targetName, includeCustom: true);
          if (targetId != null) {
            if (targetId > 0) {
              isOfficialRoot = true;
              officialRootId = targetId;
              break;
            } else {
              if (visitedCustomIds.contains(targetId)) break;
              final parent = FakemonStorageService.getFakemon(targetId);
              if (parent != null) {
                visitedCustomIds.add(targetId);
                rootMon = parent;
              } else {
                break;
              }
            }
          } else {
            break;
          }
        }
      }

      // 2. Load the base tree for the root
      EvolutionNode? baseRootNode;
      int chainId = 0;
      final chainSpeciesMap = <int, PokemonSpecies>{};

      if (isOfficialRoot && officialRootId != null) {
        try {
          final targetSpeciesId = PokeApiService.getSpeciesIdForVariety(
            officialRootId,
          );
          final targetSpecies = await provider.fetchPokemonSpecies(
            targetSpeciesId,
          );
          if (targetSpecies.evolutionChainUrl != null) {
            final rawChain = await provider.fetchEvolutionChain(
              targetSpecies.evolutionChainUrl!,
            );
            chainId = rawChain.id;
            baseRootNode = rawChain.root;

            // Collect all species IDs
            final speciesIds = <int>[];
            void collectIds(EvolutionNode n) {
              speciesIds.add(n.pokemon.id);
              for (var child in n.evolvesTo) {
                collectIds(child);
              }
            }

            collectIds(rawChain.root);

            // Fetch official species details
            await Future.wait(
              speciesIds.map((id) async {
                try {
                  final sp = await provider.fetchPokemonSpecies(
                    id,
                    localOnly: id != officialRootId,
                  );
                  chainSpeciesMap[id] = sp;
                } catch (e) {
                  // Ignore
                }
              }),
            );
          }
        } catch (e) {
          // Ignore
        }
      }

      if (baseRootNode == null) {
        final baseId = isOfficialRoot ? officialRootId! : rootMon.id;
        final baseName =
            isOfficialRoot
                ? (rootMon.isCustom
                    ? (rootMon.effectiveEvolvesFrom ?? rootMon.customRelationTarget ?? rootMon.name)
                    : rootMon.name)
                : rootMon.name;

        baseRootNode = EvolutionNode(
          pokemon: PokemonListItem(
            name: baseName.toLowerCase().replaceAll(' ', '-'),
            url: 'https://pokeapi.co/api/v2/pokemon/$baseId/',
          ),
          evolvesTo: [],
          evolutionDetails: [],
        );

        if (baseId < 0) {
          final baseCustom =
              isOfficialRoot
                  ? FakemonStorageService.getFakemon(baseId)
                  : rootMon;
          if (baseCustom != null) {
            chainSpeciesMap[baseId] = PokemonSpecies(
              id: baseId,
              name: baseCustom.name,
              flavorText: baseCustom.customDescription ?? '',
              color:
                  baseCustom.types.isNotEmpty ? baseCustom.types.first : 'gray',
              generation: 'Custom',
              genus: 'Custom Pokémon',
              evolutionChainUrl: null,
              varieties: [
                PokemonListItem(
                  name: baseCustom.name,
                  url: 'https://pokeapi.co/api/v2/pokemon/${baseCustom.id}/',
                ),
              ],
              eggGroups: ['unknown'],
              genderRate: baseCustom.genderRate,
            );
          }
        }
      }

      // =========================================================================
      // DESIGN DECISION: Regional Variant Evolution Tree Resolution
      // -------------------------------------------------------------------------
      // Adjust the official tree FIRST so that regional splits (e.g., Koffing ->
      // Weezing & Galarian Weezing) and Mega forms exist as distinct nodes before
      // attaching custom Fakemon branches to the exact targeted form/variety.
      // =========================================================================
      final lowerName = pokemon.name.toLowerCase();
      String selectedRegion = _getRegionSuffix(lowerName);
      if (selectedRegion == 'standard' &&
          pokemon.isCustom &&
          isOfficialRoot &&
          officialRootId != null) {
        final officialRootSp = chainSpeciesMap[baseRootNode.pokemon.id];
        final targetSp = chainSpeciesMap[PokeApiService.getSpeciesIdForVariety(officialRootId)];
        final matchingVariety = targetSp?.varieties
            .where((v) => v.id == officialRootId)
            .firstOrNull;
        final targetReg = matchingVariety != null
            ? _getRegionSuffix(matchingVariety.name.toLowerCase())
            : 'standard';
        if (targetReg != 'standard' &&
            officialRootSp != null &&
            officialRootSp.varieties.any(
              (v) => v.name.toLowerCase().endsWith('-$targetReg'),
            )) {
          selectedRegion = targetReg;
        }
      }

      final adjustedRoot = _adjustTree(
        baseRootNode,
        selectedRegion,
        chainSpeciesMap,
        widget.pokemonId,
        isRoot: true,
      );

      // =========================================================================
      // ARCHITECTURAL DECISION: Guard Custom Evolution Descendants
      // -------------------------------------------------------------------------
      // Custom descendants are appended AFTER _adjustTree expands official forms,
      // and ONLY when viewing a custom Fakemon, preventing custom Fakemon from
      // leaking into official Pokédex entries while matching exact varieties.
      // =========================================================================
      if (rootMon.isCustom) {
        final allCustomList = FakemonStorageService.loadAllFakemon();
        final visitedBranchIds = <int>{};

        bool customTargetMatchesNode(String targetStr, EvolutionNode node) {
          final targetSlug = _normalizeNameSlug(targetStr);
          final nodeSlug = _normalizeNameSlug(node.pokemon.name);
          final nodeDisplaySlug = _normalizeNameSlug(node.pokemon.displayName);

          if (node.pokemon.id > 0) {
            final resolvedId = _findPokemonIdByName(targetStr, includeCustom: true);
            if (resolvedId != null && resolvedId > 0) {
              return resolvedId == node.pokemon.id;
            }
          }

          return targetSlug == nodeSlug ||
              targetSlug == nodeDisplaySlug ||
              targetStr.trim().toLowerCase() == node.pokemon.name.toLowerCase();
        }

        Future<void> buildCustomTree(EvolutionNode node) async {
          if (visitedBranchIds.contains(node.pokemon.id)) return;
          visitedBranchIds.add(node.pokemon.id);

          final directChildren =
              allCustomList.where((custom) {
                if (custom.id == node.pokemon.id) return false;
                final fromTarget =
                    custom.effectiveEvolvesFrom ??
                    ((custom.customRelationType == 'evolution' ||
                            custom.customRelationType == 'mega' ||
                            (custom.customRelationType == 'related' &&
                                (custom.name.toLowerCase().contains('bond') ||
                                    custom.name.toLowerCase().contains('ash') ||
                                    custom.name.toLowerCase().contains('transform') ||
                                    custom.name.toLowerCase().contains('active'))))
                        ? custom.customRelationTarget
                        : null);

                bool matchesFrom = false;
                if (fromTarget != null && fromTarget.trim().isNotEmpty) {
                  matchesFrom = customTargetMatchesNode(fromTarget, node);
                }

                bool matchesTo = false;
                for (final c in allCustomList) {
                  if ((_normalizeNameSlug(c.name) == _normalizeNameSlug(node.pokemon.name) ||
                          _normalizeNameSlug(c.displayName) ==
                              _normalizeNameSlug(node.pokemon.name)) &&
                      c.effectiveEvolvesTo != null) {
                    final toSlug = _normalizeNameSlug(c.effectiveEvolvesTo!);
                    if (toSlug == _normalizeNameSlug(custom.name) ||
                        toSlug == _normalizeNameSlug(custom.displayName)) {
                      matchesTo = true;
                      break;
                    }
                  }
                }

                return matchesFrom || matchesTo;
              }).toList();

          for (final child in directChildren) {
            final alreadyExists = node.evolvesTo.any(
              (n) => n.pokemon.id == child.id,
            );
            if (!alreadyExists) {
              chainSpeciesMap[child.id] = PokemonSpecies(
                id: child.id,
                name: child.name,
                flavorText: child.customDescription ?? '',
                color: child.types.isNotEmpty ? child.types.first : 'gray',
                generation: 'Custom',
                genus: 'Custom Pokémon',
                evolutionChainUrl: null,
                varieties: [
                  PokemonListItem(
                    name: child.name,
                    url: 'https://pokeapi.co/api/v2/pokemon/${child.id}/',
                  ),
                ],
                eggGroups: ['unknown'],
                genderRate: child.genderRate,
              );

              final triggerName =
                  child.customRelationType == 'mega' ? 'mega-evolve' : 'level-up';
              final method =
                  child.effectiveEvolvesFromMethod ??
                  child.customRelationMethod ??
                  (child.customRelationType == 'mega'
                      ? 'Mega Evolve'
                      : 'Evolves');
              final childNode = EvolutionNode(
                pokemon: PokemonListItem(
                  name: child.name,
                  url: 'https://pokeapi.co/api/v2/pokemon/${child.id}/',
                ),
                evolvesTo: [],
                evolutionDetails: [
                  {
                    'trigger': {'name': triggerName},
                    'custom_method': method,
                  },
                ],
              );
              node.evolvesTo.add(childNode);
            }
          }

          // Handle custom Fakemon that explicitly evolves INTO an official Pokémon (e.g. Baby -> Pikachu)
          if (node.pokemon.id < 0) {
            final nodeCustom = FakemonStorageService.getFakemon(node.pokemon.id);
            final toTarget = nodeCustom?.effectiveEvolvesTo;
            if (toTarget != null && toTarget.trim().isNotEmpty) {
              final toId = _findPokemonIdByName(toTarget, includeCustom: true);
              if (toId != null && toId > 0) {
                final targetSpId = PokeApiService.getSpeciesIdForVariety(toId);
                final alreadyHasOfficial = node.evolvesTo.any(
                  (n) => n.pokemon.id > 0 &&
                      PokeApiService.getSpeciesIdForVariety(n.pokemon.id) == targetSpId,
                );
                if (!alreadyHasOfficial) {
                  try {
                    final targetSp = await provider.fetchPokemonSpecies(targetSpId);
                    EvolutionNode? officialSubtree;
                    if (targetSp.evolutionChainUrl != null) {
                      final rawToChain = await provider.fetchEvolutionChain(
                        targetSp.evolutionChainUrl!,
                      );
                      EvolutionNode? findSubtree(EvolutionNode n) {
                        if (PokeApiService.getSpeciesIdForVariety(n.pokemon.id) ==
                            targetSpId) {
                          return n;
                        }
                        for (final c in n.evolvesTo) {
                          final found = findSubtree(c);
                          if (found != null) return found;
                        }
                        return null;
                      }

                      officialSubtree = findSubtree(rawToChain.root);
                      if (officialSubtree != null) {
                        final spIds = <int>[];
                        void collectSubIds(EvolutionNode n) {
                          spIds.add(n.pokemon.id);
                          for (final c in n.evolvesTo) {
                            collectSubIds(c);
                          }
                        }

                        collectSubIds(officialSubtree);
                        await Future.wait(
                          spIds.map((sid) async {
                            try {
                              chainSpeciesMap[sid] = await provider.fetchPokemonSpecies(
                                sid,
                                localOnly: true,
                              );
                            } catch (_) {}
                          }),
                        );
                        officialSubtree = _adjustTree(
                          officialSubtree,
                          selectedRegion,
                          chainSpeciesMap,
                          toId,
                        );
                      }
                    }
                    officialSubtree ??= EvolutionNode(
                      pokemon: PokemonListItem(
                        name: targetSp.name,
                        url: 'https://pokeapi.co/api/v2/pokemon/$toId/',
                      ),
                      evolvesTo: [],
                      evolutionDetails: [],
                    );

                    final wrappedSubtree = EvolutionNode(
                      pokemon: officialSubtree.pokemon,
                      evolvesTo: List<EvolutionNode>.from(officialSubtree.evolvesTo),
                      evolutionDetails: [
                        {
                          'trigger': {'name': 'level-up'},
                          'custom_method':
                              nodeCustom!.effectiveEvolvesToMethod ?? 'Evolves',
                        },
                      ],
                    );
                    node.evolvesTo.add(wrappedSubtree);
                  } catch (_) {}
                }
              }
            }
          }

          for (var childNode in List<EvolutionNode>.from(node.evolvesTo)) {
            await buildCustomTree(childNode);
          }
        }

        await buildCustomTree(adjustedRoot);
      }

      if (adjustedRoot.evolvesTo.isNotEmpty ||
          !isOfficialRoot ||
          (officialRootId != null && officialRootId != pokemon.id)) {
        evoChain = EvolutionChain(id: chainId, root: adjustedRoot);
      }

      if (mounted) {
        setState(() {
          _pokemon = pokemon;
          _species = species;
          _evolutionChain = evoChain;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  String _getRegionSuffix(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('-alola')) return 'alola';
    if (lower.endsWith('-galar')) return 'galar';
    if (lower.endsWith('-hisui')) return 'hisui';
    if (lower.endsWith('-paldea')) return 'paldea';
    return 'standard';
  }

  EvolutionNode _adjustTree(
    EvolutionNode node,
    String selectedRegion,
    Map<int, PokemonSpecies> chainSpeciesMap,
    int selectedPokemonId, {
    bool isRoot = false,
  }) {
    final speciesId = node.pokemon.id;
    final speciesData = chainSpeciesMap[speciesId];

    if (speciesData == null) {
      return node;
    }

    final varieties = speciesData.varieties;
    PokemonListItem currentVariety = node.pokemon;

    if (isRoot) {
      // Select the appropriate variety that matches the selected region
      final matchingReg = varieties.firstWhere(
        (v) => v.name.toLowerCase().endsWith('-$selectedRegion'),
        orElse:
            () => varieties.firstWhere(
              (v) => v.name.toLowerCase() == speciesData.name.toLowerCase(),
              orElse: () => varieties.first,
            ),
      );
      currentVariety = matchingReg;
    }

    final newEvolvesTo = <EvolutionNode>[];

    for (var childNode in node.evolvesTo) {
      final childSpeciesId = childNode.pokemon.id;
      // Custom Fakemon are exact entries and must never be filtered out by official variety checks
      if (childSpeciesId < 0) {
        newEvolvesTo.add(
          _adjustTree(
            childNode,
            selectedRegion,
            chainSpeciesMap,
            selectedPokemonId,
          ),
        );
        continue;
      }
      final childSpeciesData = chainSpeciesMap[childSpeciesId];

      if (childSpeciesData == null) {
        newEvolvesTo.add(childNode);
        continue;
      }

      final childVarieties = childSpeciesData.varieties;
      final matchedBranches = <Map<String, dynamic>>[];

      for (var cv in childVarieties) {
        final cvName = cv.name.toLowerCase();
        // Skip cosmetic, battle, utility and non-evolutionary forms
        final isExcludedForm = [
          '-mega',
          '-primal',
          '-gmax',
          '-gigantamax',
          '-totem',
          '-cosplay',
          '-rock-star',
          '-belle',
          '-pop-star',
          '-phd',
          '-libre',
          '-cap',
          '-starter',
          '-battle-bond',
          '-ash',
          '-partner',
          '-flying',
          '-surfing',
        ].any((suffix) => cvName.contains(suffix));

        if (isExcludedForm) {
          continue;
        }

        final cvRegion = _getRegionSuffix(cvName);
        final parentRegion = _getRegionSuffix(currentVariety.name);

        // Search for the best matching evolution detail for this variety
        Map<String, dynamic>? bestDetail;
        int bestScore = -9999;

        for (var detail in childNode.evolutionDetails) {
          final d = detail as Map<String, dynamic>;

          // 1. Parent compatibility check (base_form)
          final baseForm = d['base_form'];
          bool parentMatch = false;
          if (baseForm != null) {
            parentMatch =
                baseForm['name'].toString().toLowerCase() ==
                currentVariety.name.toLowerCase();
          } else {
            // base_form is null. If region is also null, match parent's region.
            // Otherwise, match default parent.
            final region = d['region'];
            if (region == null) {
              parentMatch = cvRegion == parentRegion;
            } else {
              final isParentDefault =
                  currentVariety.name.toLowerCase() ==
                      speciesData.name.toLowerCase() ||
                  (!currentVariety.name.contains('-alola') &&
                      !currentVariety.name.contains('-galar') &&
                      !currentVariety.name.contains('-hisui') &&
                      !currentVariety.name.contains('-paldea'));
              parentMatch = isParentDefault;
            }
          }

          if (!parentMatch) continue;

          // 2. Child compatibility check (region)
          final region = d['region'];
          bool childMatch = false;
          if (region != null) {
            final regName = region['name'].toString().toLowerCase();
            childMatch = cvName.endsWith('-$regName');
          } else {
            // region is null. It matches if the child's region matches the parent's region
            childMatch = cvRegion == parentRegion;
          }

          if (!childMatch) continue;

          final score = _computeCompatibilityScore(cv, d);
          if (score > bestScore) {
            bestScore = score;
            bestDetail = d;
          }
        }

        if (bestDetail != null) {
          matchedBranches.add({'variety': cv, 'detail': bestDetail});
        }
      }

      if (matchedBranches.isEmpty) {
        // Fallback to standard variety with original details, prioritizing the parent's selected region
        final stdVar = childVarieties.firstWhere(
          (v) => v.name.toLowerCase().endsWith('-$selectedRegion'),
          orElse:
              () => childVarieties.firstWhere(
                (v) =>
                    v.name.toLowerCase() == childSpeciesData.name.toLowerCase(),
                orElse: () => childVarieties.first,
              ),
        );
        final childNodeAdjusted = EvolutionNode(
          pokemon: stdVar,
          evolvesTo: childNode.evolvesTo,
          evolutionDetails: childNode.evolutionDetails,
        );
        newEvolvesTo.add(
          _adjustTree(
            childNodeAdjusted,
            selectedRegion,
            chainSpeciesMap,
            selectedPokemonId,
          ),
        );
      } else {
        for (var branch in matchedBranches) {
          final cv = branch['variety'] as PokemonListItem;
          final d = branch['detail'] as Map<String, dynamic>;
          final childNodeAdjusted = EvolutionNode(
            pokemon: cv,
            evolvesTo: childNode.evolvesTo,
            evolutionDetails: [d],
          );
          newEvolvesTo.add(
            _adjustTree(
              childNodeAdjusted,
              selectedRegion,
              chainSpeciesMap,
              selectedPokemonId,
            ),
          );
        }
      }
    }

    // Add Megas and other final stage transformations if this is the final evolution stage
    final isLeafSpecies = node.evolvesTo.isEmpty;
    if (isLeafSpecies) {
      final transformations =
          varieties.where((v) {
            final name = v.name.toLowerCase();
            return name.contains('-mega') ||
                name.contains('-primal') ||
                name.contains('-battle-bond') ||
                name.contains('-ash');
          }).toList();

      for (var trans in transformations) {
        newEvolvesTo.add(
          EvolutionNode(
            pokemon: trans,
            evolvesTo: [],
            evolutionDetails: [
              {
                'trigger': {
                  'name':
                      trans.name.contains('-mega')
                          ? 'mega-evolve'
                          : 'battle-bond',
                },
                'custom_method':
                    trans.name.contains('-mega')
                        ? 'Mega Evolve'
                        : 'Battle Bond',
              },
            ],
          ),
        );
      }
    }

    return EvolutionNode(
      pokemon: currentVariety,
      evolvesTo: newEvolvesTo,
      evolutionDetails: node.evolutionDetails,
    );
  }

  int _computeCompatibilityScore(PokemonListItem cv, Map<String, dynamic> d) {
    int score = 0;
    final cvName = cv.name.toLowerCase();

    // Fetch types for the variety if available
    final provider = context.read<PokemonProvider>();
    final types =
        provider.pokemonTypesMap[cv.id.toString()] ??
        provider.pokemonTypesMap[cv.name] ??
        [];

    // Helper to recursively collect keywords from the detail Map
    List<String> getKeywords(dynamic val) {
      final k = <String>[];
      if (val is String) {
        k.addAll(val.toLowerCase().split(RegExp(r'[^a-zA-Z0-9]')));
      } else if (val is Map) {
        for (var v in val.values) {
          k.addAll(getKeywords(v));
        }
      } else if (val is List) {
        for (var v in val) {
          k.addAll(getKeywords(v));
        }
      }
      return k.where((s) => s.isNotEmpty).toList();
    }

    final detailKeywords = getKeywords(d);
    const genericWords = {
      'level',
      'up',
      'use',
      'item',
      'stone',
      'trade',
      'held',
      'trigger',
      'min',
      'of',
      'at',
      'known',
      'move',
      'type',
      'relative',
      'physical',
      'stats',
      'true',
      'false',
      'null',
    };

    // 1. Check type overlaps
    for (var type in types) {
      final t = type.toLowerCase();
      if (detailKeywords.any(
        (keyword) => keyword.contains(t) || t.contains(keyword),
      )) {
        score += 20;
      }
    }

    // 2. Check name keyword overlaps
    final cvParts = cvName.split('-');
    for (var keyword in detailKeywords) {
      if (genericWords.contains(keyword)) continue;

      for (var part in cvParts) {
        if (part == keyword ||
            part.contains(keyword) ||
            keyword.contains(part)) {
          score += 10;
        }
      }
    }

    return score;
  }

  String _getEvolutionMethod(List<dynamic> details) {
    if (details.isEmpty) return '';
    final parts = <String>[];
    for (var d in details) {
      final map = Map<String, dynamic>.from(d as Map);
      if (map.containsKey('custom_method')) {
        parts.add(map['custom_method'] as String);
        continue;
      }
      final text = _formatDetail(map);
      if (text.isNotEmpty && !parts.contains(text)) {
        parts.add(text);
      }
    }
    return parts.join(' or ');
  }

  String _formatDetail(Map<String, dynamic> d) {
    final trigger = d['trigger']?['name'] as String? ?? '';
    final parts = <String>[];

    // 1. Level-up trigger
    final minLevel = d['min_level'];
    if (minLevel != null) {
      parts.add('Lvl $minLevel');
    } else if (trigger == 'level-up') {
      parts.add('Lvl Up');
    }

    // 2. Custom/specific triggers that don't map to a specific field
    if (trigger == 'trade') {
      parts.add('Trade');
    } else if (trigger == 'shed') {
      parts.add('Shed');
    } else if (trigger == 'mega-evolve') {
      parts.add('Mega Evolve');
    } else if (trigger == 'other') {
      parts.add('Special');
    } else if (trigger != 'level-up' &&
        trigger != 'use-item' &&
        trigger != 'use-move' &&
        trigger.isNotEmpty) {
      parts.add(formatPokemonName(trigger));
    }

    // 3. Item field
    final item = d['item']?['name'];
    if (item != null) {
      if (trigger == 'use-item') {
        parts.add('use ${formatPokemonName(item)}');
      } else {
        parts.add('using ${formatPokemonName(item)}');
      }
    } else if (trigger == 'use-item') {
      parts.add('use item');
    }

    // 4. Move usage field
    final usedMove = d['used_move']?['name'];
    final minMoveCount = d['min_move_count'];
    if (usedMove != null) {
      final formattedMove = formatPokemonName(usedMove);
      final countSuffix = minMoveCount != null ? ' $minMoveCount times' : '';
      if (trigger == 'use-move') {
        parts.add('use $formattedMove$countSuffix');
      } else {
        parts.add('after using $formattedMove$countSuffix');
      }
    } else if (trigger == 'use-move') {
      parts.add('use move');
    }

    // 5. Environmental and stat requirements
    final minHappiness = d['min_happiness'];
    final minAffection = d['min_affection'];
    final minBeauty = d['min_beauty'];
    final minSteps = d['min_steps'];
    final minDamageTaken = d['min_damage_taken'];
    final heldItem = d['held_item']?['name'];
    final location = d['location']?['name'];
    final timeOfDay = d['time_of_day'] as String? ?? '';
    final knownMove = d['known_move']?['name'];
    final knownMoveType = d['known_move_type']?['name'];
    final gender = d['gender'];
    final stats = d['relative_physical_stats'];
    final rain = d['needs_overworld_rain'] == true;
    final upsideDown = d['turn_upside_down'] == true;
    final tradeSpecies = d['trade_species']?['name'];

    if (minHappiness != null) parts.add('Friendship');
    if (minAffection != null) parts.add('Affection');
    if (minBeauty != null) parts.add('Beauty');
    if (minSteps != null) parts.add('after walking $minSteps steps');
    if (minDamageTaken != null)
      parts.add('after taking $minDamageTaken+ damage');

    if (heldItem != null) {
      parts.add('holding ${formatPokemonName(heldItem)}');
    }
    if (location != null) {
      parts.add('at ${formatPokemonName(location)}');
    }
    if (timeOfDay.isNotEmpty) {
      parts.add(timeOfDay[0].toUpperCase() + timeOfDay.substring(1));
    }
    if (knownMove != null) {
      parts.add('knowing ${formatPokemonName(knownMove)}');
    }
    if (knownMoveType != null) {
      parts.add(
        '${knownMoveType[0].toUpperCase()}${knownMoveType.substring(1)}-type move',
      );
    }
    if (gender != null) {
      parts.add(gender == 1 ? '♀' : '♂');
    }
    if (stats != null) {
      if (stats == 1) parts.add('Attack > Def');
      if (stats == -1) parts.add('Attack < Def');
      if (stats == 0) parts.add('Attack = Def');
    }
    if (rain) {
      parts.add('Rain');
    }
    if (upsideDown) {
      parts.add('Upside Down');
    }
    if (tradeSpecies != null) {
      parts.add('for ${formatPokemonName(tradeSpecies)}');
    }

    return parts.join(' ');
  }

  String _getNodeDisplayName(EvolutionNode node, List<EvolutionNode> siblings) {
    final name = node.pokemon.name;
    final formatted = node.pokemon.displayName;

    final isStandard =
        !name.contains('-alola') &&
        !name.contains('-galar') &&
        !name.contains('-hisui') &&
        !name.contains('-paldea') &&
        !name.contains('-mega') &&
        !name.contains('-primal');

    if (isStandard && siblings.isNotEmpty) {
      final hasRegionalSibling = siblings.any(
        (s) =>
            s.pokemon.name.contains('-alola') ||
            s.pokemon.name.contains('-galar') ||
            s.pokemon.name.contains('-hisui') ||
            s.pokemon.name.contains('-paldea'),
      );

      if (hasRegionalSibling) {
        final id = PokeApiService.getSpeciesIdForVariety(node.pokemon.id);
        String region = 'Kanto';
        if (id <= 151) {
          region = 'Kanto';
        } else if (id <= 251) {
          region = 'Johto';
        } else if (id <= 386) {
          region = 'Hoenn';
        } else if (id <= 493) {
          region = 'Sinnoh';
        } else if (id <= 649) {
          region = 'Unova';
        } else if (id <= 721) {
          region = 'Kalos';
        } else if (id <= 809) {
          region = 'Alola';
        } else if (id <= 898) {
          region = 'Galar';
        }

        return '$region $formatted';
      }
    }

    return formatted;
  }

  void _showImagePopup(BuildContext context, Pokemon pokemon) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: Colors.black.withValues(
        alpha: 0.95,
      ), // Immersive pitch-black backdrop
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, anim1, anim2) {
        final isShinyAvailable = !pokemon.isCustom;
        final normalUrl =
            pokemon.isCustom
                ? pokemon.artworkUrl
                : 'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/${pokemon.id}.png';
        final shinyUrl =
            'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/shiny/${pokemon.id}.png';

        final List<String> allImages =
            pokemon.isCustom
                ? [
                  if (pokemon.artworkUrl.isNotEmpty) pokemon.artworkUrl,
                  ...pokemon.customImages,
                ].toSet().toList()
                : [];

        Widget imageWidget;
        if (pokemon.isCustom) {
          imageWidget = OfflineImage(
            pokemonId: pokemon.id,
            fit: BoxFit.contain,
            useArtwork: true,
          );
        } else {
          imageWidget = CachedNetworkImage(
            imageUrl: normalUrl,
            fit: BoxFit.contain,
            placeholder:
                (context, url) => const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
            errorWidget:
                (context, url, error) => const Icon(
                  Icons.image_not_supported_rounded,
                  color: Colors.grey,
                  size: 80,
                ),
          );
        }

        return _CustomImageViewerDialog(
          pokemon: pokemon,
          imageWidget: imageWidget,
          isShinyAvailable: isShinyAvailable,
          normalUrl: normalUrl,
          shinyUrl: shinyUrl,
          allImages: allImages,
          buildImageWidget: _buildImageWidget,
        );
      },
    );
  }

  Widget _buildImageWidget(String path, {BoxFit fit = BoxFit.contain}) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return CachedNetworkImage(
        imageUrl: path,
        fit: fit,
        placeholder:
            (context, url) => const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
        errorWidget:
            (context, url, error) => const Icon(
              Icons.image_not_supported_rounded,
              color: Colors.grey,
              size: 80,
            ),
      );
    } else if (!kIsWeb) {
      final file = File(path);
      if (file.existsSync()) {
        return Image.file(
          file,
          fit: fit,
          filterQuality: FilterQuality.medium,
          errorBuilder:
              (context, error, stackTrace) => const Icon(
                Icons.image_not_supported_rounded,
                color: Colors.grey,
                size: 80,
              ),
        );
      }
    }
    return const Icon(
      Icons.image_not_supported_rounded,
      color: Colors.grey,
      size: 80,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(
          child: CircularProgressIndicator(color: Color(0xFFFFD600)),
        ),
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(40),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 48, color: Colors.grey[600]),
              const SizedBox(height: 16),
              Text(
                'Failed to load details',
                style: TextStyle(color: Colors.grey[400]),
              ),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: _loadData, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    final pokemon = _pokemon!;
    final typeColor = TypeColors.getColor(pokemon.primaryType);

    return Container(
      decoration: const BoxDecoration(color: Color(0xFF121212)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Compact Header
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(const Color(0xFF1E1E2E), typeColor, 0.2)!,
                  const Color(0xFF121212),
                ],
              ),
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _showImagePopup(context, pokemon),
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.3),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: typeColor.withValues(alpha: 0.5),
                        width: 2,
                      ),
                    ),
                    child: Hero(
                      tag: 'pokemon-${widget.pokemonId}',
                      child: OfflineImage(
                        pokemonId: pokemon.id,
                        fit: BoxFit.contain,
                        useArtwork: true,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pokemon.pokedexNumber,
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        pokemon.displayName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children:
                            pokemon.types
                                .map(
                                  (t) => Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: TypeBadge(type: t),
                                  ),
                                )
                                .toList(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_species != null && _species!.flavorText.isNotEmpty)
                  _buildDescription(),
                _buildRelationCard(pokemon, typeColor),
                _buildPhysical(pokemon),
                if (_species != null) _buildBreeding(_species!, typeColor),
                if (!pokemon.isCustom) _buildObtainability(pokemon, typeColor),
                _buildAbilities(pokemon, typeColor),
                _buildStats(pokemon, typeColor),

                if (_evolutionChain != null &&
                    _evolutionChain!.root.evolvesTo.isNotEmpty)
                  _buildEvolutionChain(),
                _buildAlternateAndRelatedForms(pokemon),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDescription() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Description',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E2E),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[800]!.withValues(alpha: 0.5)),
          ),
          child: Text(
            _species!.flavorText,
            style: TextStyle(
              color: Colors.grey[300],
              fontSize: 14,
              height: 1.6,
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildPhysical(Pokemon pokemon) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Physical',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _infoCard(
                'Height',
                pokemon.heightInMeters,
                Icons.straighten_rounded,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _infoCard(
                'Weight',
                pokemon.weightInKg,
                Icons.fitness_center_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _infoCard(
    String label,
    String value,
    IconData icon, {
    Widget? bottomChild,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[800]!.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          Icon(icon, color: Colors.grey[500], size: 22),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(color: Colors.grey[500], fontSize: 12),
            textAlign: TextAlign.center,
          ),
          if (bottomChild != null) ...[const SizedBox(height: 12), bottomChild],
        ],
      ),
    );
  }

  Widget _buildBreeding(PokemonSpecies species, Color typeColor) {
    String genderRatio = 'Genderless';
    Widget? genderBar;

    if (species.genderRate != -1) {
      final femaleRate = (species.genderRate / 8) * 100;
      final maleRate = 100 - femaleRate;
      genderRatio =
          '♂ ${maleRate.toStringAsFixed(1)}% / ♀ ${femaleRate.toStringAsFixed(1)}%';

      genderBar = Container(
        height: 4,
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(2)),
        child: Row(
          children: [
            if (maleRate > 0)
              Expanded(
                flex: maleRate.toInt(),
                child: Container(color: Colors.blue),
              ),
            if (femaleRate > 0)
              Expanded(
                flex: femaleRate.toInt(),
                child: Container(color: Colors.pinkAccent),
              ),
          ],
        ),
      );
    } else {
      genderBar = Container(
        height: 4,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFFFCFCAB),
          borderRadius: BorderRadius.circular(2),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Breeding',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _infoCard(
                  'Egg Groups',
                  species.eggGroups
                      .map((e) => e[0].toUpperCase() + e.substring(1))
                      .join(', '),
                  Icons.egg_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _infoCard(
                  'Gender Ratio',
                  genderRatio,
                  Icons.transgender_rounded,
                  bottomChild: genderBar,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildAbilities(Pokemon pokemon, Color typeColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Abilities',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children:
              pokemon.abilities.map((a) {
                final display = a
                    .split('-')
                    .map((w) => w[0].toUpperCase() + w.substring(1))
                    .join(' ');
                final isExpanded = _expandedAbilityName == a;

                return GestureDetector(
                  onTap: () async {
                    if (isExpanded) {
                      setState(() {
                        _expandedAbilityName = null;
                        _expandedAbilityText = null;
                      });
                      return;
                    }

                    setState(() {
                      _expandedAbilityName = a;
                      _isLoadingAbility = true;
                    });

                    try {
                      final text = await context
                          .read<PokemonProvider>()
                          .fetchAbility(a);
                      if (mounted && _expandedAbilityName == a) {
                        setState(() {
                          _expandedAbilityText = text;
                          _isLoadingAbility = false;
                        });
                      }
                    } catch (e) {
                      if (mounted && _expandedAbilityName == a) {
                        setState(() {
                          _expandedAbilityText = 'Failed to load description.';
                          _isLoadingAbility = false;
                        });
                      }
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color:
                          isExpanded
                              ? typeColor.withValues(alpha: 0.2)
                              : const Color(0xFF1E1E2E),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color:
                            isExpanded
                                ? typeColor
                                : typeColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      display,
                      style: TextStyle(
                        color: isExpanded ? Colors.white : Colors.white70,
                        fontSize: 13,
                        fontWeight:
                            isExpanded ? FontWeight.bold : FontWeight.w500,
                      ),
                    ),
                  ),
                );
              }).toList(),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          child:
              _expandedAbilityName != null
                  ? Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: typeColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: typeColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child:
                        _isLoadingAbility
                            ? const Center(
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                            : Text(
                              _expandedAbilityText ?? '',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                height: 1.5,
                              ),
                            ),
                  )
                  : const SizedBox.shrink(),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildStats(Pokemon pokemon, Color typeColor) {
    final total = pokemon.stats.values.fold(0, (s, v) => s + v);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Base Stats',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E2E),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[800]!.withValues(alpha: 0.5)),
          ),
          child: Column(
            children:
                pokemon.stats.entries
                    .map(
                      (e) => StatBar(
                        label: e.key,
                        value: e.value,
                        color: getStatColor(e.value),
                      ),
                    )
                    .toList(),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: typeColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: typeColor.withValues(alpha: 0.2)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total',
                style: TextStyle(
                  color: Colors.grey[400],
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                total.toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEvolutionChain() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        const Text(
          'Evolutionary Line',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        InteractiveEvolutionGraph(
          rootNode: _evolutionChain!.root,
          currentPokemonId: widget.pokemonId,
          currentPokemonName: _pokemon?.name ?? '',
          onSelectPokemon: (id, name) {
            context.read<PokemonProvider>().selectPokemon(id, name);
          },
          getNodeDisplayName: _getNodeDisplayName,
          getEvolutionMethod: _getEvolutionMethod,
        ),
      ],
    );
  }


  // =========================================================================
  // ARCHITECTURAL DECISION: Scoped Name Resolution
  // -------------------------------------------------------------------------
  // When looking up Pokémon IDs by name, custom Fakemon storage is queried ONLY
  // if the user is already viewing a custom Fakemon. When viewing an official
  // Pokémon, lookups are strictly confined to the official Pokédex dataset.
  // =========================================================================
  String _normalizeNameSlug(String name) {
    return name
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'\s+'), '-')
        .replaceAll('.', '')
        .replaceAll("'", '');
  }

  int? _findPokemonIdByName(String name, {bool includeCustom = false}) {
    final lowerName = _normalizeNameSlug(name);
    // 1. Search custom Fakemon (only if viewing or explicitly requested for a custom Pokémon)
    if (includeCustom || _pokemon?.isCustom == true) {
      final customList = FakemonStorageService.loadAllFakemon();
      for (final fm in customList) {
        if (_normalizeNameSlug(fm.name) == lowerName ||
            _normalizeNameSlug(fm.displayName) == lowerName) {
          return fm.id;
        }
      }
    }
    // 2. Search provider's allPokemonList
    try {
      final provider = context.read<PokemonProvider>();
      for (final p in provider.allPokemonList) {
        if (_normalizeNameSlug(p.name) == lowerName ||
            _normalizeNameSlug(p.displayName) == lowerName) {
          return p.id;
        }
      }
    } catch (e) {
      // Ignore
    }
    // 3. Fallback to cached JSON (including reverse display-name normalization)
    final directCached = PokeApiService.getPokemonIdByNameSync(lowerName);
    if (directCached != null) {
      return directCached;
    }

    const prefixToSuffix = {
      'alolan-': '-alola',
      'galarian-': '-galar',
      'hisuian-': '-hisui',
      'paldean-': '-paldea',
      'origin-': '-origin',
      'primal-': '-primal',
    };
    for (final entry in prefixToSuffix.entries) {
      if (lowerName.startsWith(entry.key)) {
        final slug = '${lowerName.substring(entry.key.length)}${entry.value}';
        final id = PokeApiService.getPokemonIdByNameSync(slug);
        if (id != null) return id;
      }
    }
    if (lowerName.startsWith('mega-')) {
      final rest = lowerName.substring(5);
      final megaId = PokeApiService.getPokemonIdByNameSync('$rest-mega');
      if (megaId != null) return megaId;
      if (rest.endsWith('-x') || rest.endsWith('-y')) {
        final base = rest.substring(0, rest.length - 2);
        final suffix = rest.substring(rest.length - 1);
        final xyId = PokeApiService.getPokemonIdByNameSync('$base-mega-$suffix');
        if (xyId != null) return xyId;
      }
    }
    return null;
  }

  Widget _buildRelationCard(Pokemon pokemon, Color typeColor) {
    return const SizedBox.shrink();
  }

  List<PokemonListItem> _getAlternateForms(
    Pokemon pokemon,
    PokemonSpecies? species,
  ) {
    final List<PokemonListItem> list = [];

    // 1. Get official varieties
    if (species != null) {
      list.addAll(species.varieties);
    } else {
      list.add(
        PokemonListItem(
          name: pokemon.name,
          url: 'https://pokeapi.co/api/v2/pokemon/${pokemon.id}/',
        ),
      );
    }

    // =========================================================================
    // ARCHITECTURAL DECISION: Alternate Forms Fakemon Isolation
    // -------------------------------------------------------------------------
    // Official Pokémon pages must NEVER display user-created Fakemon in their
    // alternate forms or related forms carousel. Imagination Island creations
    // are only accessible in the II page, Rotating Roster, and Comparison tool.
    // Therefore, if the active Pokémon is not custom, we exit early with only
    // canonical official varieties.
    // =========================================================================
    if (!pokemon.isCustom) {
      return list;
    }

    // 2. Find target parent name
    String? parentName = pokemon.effectiveVariantOf;
    if (parentName == null &&
        pokemon.isCustom &&
        pokemon.customRelationTarget != null) {
      if (pokemon.customRelationType == 'related' ||
          pokemon.customRelationType == 'variant') {
        parentName = pokemon.customRelationTarget;
      }
    }

    final allCustom = FakemonStorageService.loadAllFakemon();
    final activeNameClean = pokemon.name.toLowerCase().trim().replaceAll(
      ' ',
      '-',
    );

    if (parentName != null) {
      final parentClean = parentName.toLowerCase().trim().replaceAll(' ', '-');

      final parentId = _findPokemonIdByName(parentName, includeCustom: true);
      if (parentId != null) {
        final exists = list.any((v) => v.id == parentId);
        if (!exists) {
          list.add(
            PokemonListItem(
              name: parentName,
              url: 'https://pokeapi.co/api/v2/pokemon/$parentId/',
            ),
          );
        }
      }

      for (final fm in allCustom) {
        final fmVariant =
            fm.effectiveVariantOf ??
            ((fm.customRelationType == 'related' ||
                    fm.customRelationType == 'variant')
                ? fm.customRelationTarget
                : null);
        if (fmVariant != null) {
          final targetClean = fmVariant.toLowerCase().trim().replaceAll(
            ' ',
            '-',
          );
          if (targetClean == parentClean) {
            final exists = list.any((v) => v.id == fm.id);
            if (!exists) {
              list.add(
                PokemonListItem(
                  name: fm.name,
                  url: 'https://pokeapi.co/api/v2/pokemon/${fm.id}/',
                ),
              );
            }
          }
        }
      }
    } else {
      for (final fm in allCustom) {
        final fmVariant =
            fm.effectiveVariantOf ??
            ((fm.customRelationType == 'related' ||
                    fm.customRelationType == 'variant')
                ? fm.customRelationTarget
                : null);
        if (fmVariant != null) {
          final targetClean = fmVariant.toLowerCase().trim().replaceAll(
            ' ',
            '-',
          );
          if (targetClean == activeNameClean ||
              targetClean == pokemon.name.toLowerCase()) {
            final exists = list.any((v) => v.id == fm.id);
            if (!exists) {
              list.add(
                PokemonListItem(
                  name: fm.name,
                  url: 'https://pokeapi.co/api/v2/pokemon/${fm.id}/',
                ),
              );
            }
          }
        }
      }
    }

    final seen = <int>{};
    final uniqueList = <PokemonListItem>[];
    for (final item in list) {
      if (seen.add(item.id)) {
        uniqueList.add(item);
      }
    }

    return uniqueList;
  }

  Widget _buildAlternateAndRelatedForms(Pokemon pokemon) {
    final forms = _getAlternateForms(pokemon, _species);

    if (forms.length < 2) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        const Text(
          'Alternate & Related Forms',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children:
              forms.map((v) {
                final isCurrent = v.id == widget.pokemonId;
                return GestureDetector(
                  onTap: () {
                    if (!isCurrent) {
                      context.read<PokemonProvider>().selectPokemon(
                        v.id,
                        v.name,
                      );
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color:
                          isCurrent
                              ? const Color(0xFFFFD600).withValues(alpha: 0.2)
                              : const Color(0xFF1E1E2E),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color:
                            isCurrent
                                ? const Color(0xFFFFD600)
                                : Colors.grey[800]!,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OfflineImage(pokemonId: v.id, width: 30, height: 30),
                        const SizedBox(width: 8),
                        Text(
                          v.displayName.replaceAll('-', ' '),
                          style: TextStyle(
                            color:
                                isCurrent
                                    ? const Color(0xFFFFD600)
                                    : Colors.white,
                            fontSize: 14,
                            fontWeight:
                                isCurrent ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
        ),
      ],
    );
  }

  // =========================================================================
  // DESIGN DECISION: Obtainability Card & Capture Locations
  // -------------------------------------------------------------------------
  // Encounter locations, game phases (Early/Mid/Late), encounter methods (Walk,
  // Surf, Old Rod, etc.), and capture levels are preserved and bundled offline
  // in assets/data/encounters.json. The interactive habitat map button and map
  // view were intentionally removed to keep the interface fast, lightweight,
  // and focused directly on practical location information per game version.
  // =========================================================================
  Widget _buildObtainability(Pokemon pokemon, Color typeColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Obtainability',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E2E),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[800]!.withValues(alpha: 0.5)),
          ),
          child: InkWell(
            onTap: () => _showObtainabilityDialog(pokemon, typeColor),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.location_on_outlined, color: typeColor, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'View Catch Locations & Levels',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          pokemon.isCustom
                              ? 'Custom Fakemon'
                              : 'Check availability, locations, and game phases.',
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.grey[400],
                    size: 24,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  void _showObtainabilityDialog(Pokemon pokemon, Color typeColor) {
    showDialog(
      context: context,
      builder:
          (context) =>
              _ObtainabilityDialog(pokemon: pokemon, typeColor: typeColor),
    );
  }
}

class _ObtainabilityDialog extends StatefulWidget {
  final Pokemon pokemon;
  final Color typeColor;

  const _ObtainabilityDialog({required this.pokemon, required this.typeColor});

  @override
  State<_ObtainabilityDialog> createState() => _ObtainabilityDialogState();
}

class _ObtainabilityDialogState extends State<_ObtainabilityDialog> {
  bool _isLoading = true;
  String? _error;
  Map<String, List<GameEncounter>>? _gamesMap;
  String? _selectedGame;

  @override
  void initState() {
    super.initState();
    _loadEncounters();
  }

  Future<void> _loadEncounters() async {
    if (widget.pokemon.isCustom) {
      setState(() {
        _isLoading = false;
        _gamesMap = {};
      });
      return;
    }

    try {
      final resolved = await ObtainabilityService.getObtainabilityDetails(
        widget.pokemon.id,
      );
      if (resolved == null) {
        setState(() {
          _isLoading = false;
          _error =
              'Could not load encounter details. Make sure you are connected to the internet.';
        });
        return;
      }

      setState(() {
        _isLoading = false;
        _gamesMap = resolved;
        if (resolved.isNotEmpty) {
          _selectedGame = resolved.keys.first;
        }
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _error = 'An error occurred while loading encounters.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget content;

    if (_isLoading) {
      content = Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: CircularProgressIndicator(color: widget.typeColor),
        ),
      );
    } else if (_error != null) {
      content = Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              color: Colors.redAccent,
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    } else if (widget.pokemon.isCustom) {
      content = const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            Icon(Icons.brush_outlined, color: Colors.orangeAccent, size: 40),
            SizedBox(height: 12),
            Text(
              'Custom Fakemon are unique to your local game and cannot be found in wild encounters of official games.',
              style: TextStyle(color: Colors.white70, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    } else if (_gamesMap == null || _gamesMap!.isEmpty) {
      content = const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            Icon(Icons.search_off_rounded, color: Colors.grey, size: 40),
            SizedBox(height: 12),
            Text(
              'This Pokémon has no registered wild encounters (gift, starter, event-only, or trade-only).',
              style: TextStyle(color: Colors.white70, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    } else {
      final encounters = _gamesMap![_selectedGame] ?? [];

      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _selectedGame,
            dropdownColor: const Color(0xFF2E2E3E),
            decoration: InputDecoration(
              labelText: 'Select Game Version',
              labelStyle: TextStyle(color: Colors.grey[400], fontSize: 12),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Colors.grey[850]!),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: widget.typeColor),
              ),
            ),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
            items:
                _gamesMap!.keys.map((game) {
                  return DropdownMenuItem<String>(
                    value: game,
                    child: Text(ObtainabilityService.formatGameName(game)),
                  );
                }).toList(),
            onChanged: (val) {
              setState(() {
                _selectedGame = val;
              });
            },
          ),
          const SizedBox(height: 16),

          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Capture Locations:',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: encounters.length,
                itemBuilder: (context, index) {
                  final enc = encounters[index];
                  Color phaseColor;
                  if (enc.phase == 'Early Game') {
                    phaseColor = const Color(0xFF00E676);
                  } else if (enc.phase == 'Mid Game') {
                    phaseColor = const Color(0xFFFFD600);
                  } else {
                    phaseColor = const Color(0xFFFF5252);
                  }

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.02),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.05),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                enc.locationName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Method: ${enc.method} | Level: ${enc.minLevel}${enc.minLevel == enc.maxLevel ? "" : " - ${enc.maxLevel}"}',
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: phaseColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: phaseColor.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            enc.phase,
                            style: TextStyle(
                              color: phaseColor,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      );
    }

    return Dialog(
      backgroundColor: const Color(0xFF1E1E2E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.all(24),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Obtainability - ${widget.pokemon.name[0].toUpperCase()}${widget.pokemon.name.substring(1)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  onPressed: () => Navigator.pop(context),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 16),
            content,
          ],
        ),
      ),
    );
  }
}

class _CustomImageViewerDialog extends StatefulWidget {
  final Pokemon pokemon;
  final Widget imageWidget;
  final bool isShinyAvailable;
  final String normalUrl;
  final String shinyUrl;
  final List<String> allImages;
  final Widget Function(String) buildImageWidget;

  const _CustomImageViewerDialog({
    required this.pokemon,
    required this.imageWidget,
    required this.isShinyAvailable,
    required this.normalUrl,
    required this.shinyUrl,
    required this.allImages,
    required this.buildImageWidget,
  });

  @override
  State<_CustomImageViewerDialog> createState() =>
      _CustomImageViewerDialogState();
}

class _CustomImageViewerDialogState extends State<_CustomImageViewerDialog> {
  String _activeArt = 'normal';
  int _currentImageIndex = 0;
  bool _isDownloading = false;
  late PageController _dialogPageController;

  @override
  void initState() {
    super.initState();
    _dialogPageController = PageController(initialPage: 0);
  }

  @override
  void dispose() {
    _dialogPageController.dispose();
    super.dispose();
  }

  String _currentImageSource() {
    if (widget.pokemon.isCustom && widget.allImages.isNotEmpty) {
      return widget.allImages[_currentImageIndex];
    }
    if (widget.pokemon.isCustom) {
      return widget.normalUrl;
    }
    return _activeArt == 'shiny' ? widget.shinyUrl : widget.normalUrl;
  }

  String _buildDownloadFileName(String source) {
    final safeName = widget.pokemon.displayName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final baseName = safeName.isEmpty ? 'pokemon_${widget.pokemon.id}' : safeName;

    String ext = '.png';
    if (source.startsWith('http://') || source.startsWith('https://')) {
      final parsedExt = p.extension(Uri.parse(source).path).toLowerCase();
      if (parsedExt.isNotEmpty) ext = parsedExt;
    } else {
      final parsedExt = p.extension(source).toLowerCase();
      if (parsedExt.isNotEmpty) ext = parsedExt;
    }

    if (widget.pokemon.isCustom) {
      if (widget.allImages.length > 1) {
        return '${baseName}_${_currentImageIndex + 1}$ext';
      }
      return '$baseName$ext';
    }
    return _activeArt == 'shiny' ? '${baseName}_shiny$ext' : '$baseName$ext';
  }

  Future<void> _downloadCurrentImage() async {
    if (_isDownloading) return;
    final source = _currentImageSource().trim();
    if (source.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No image available to download.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _isDownloading = true);
    try {
      Uint8List bytes;
      if (source.startsWith('http://') || source.startsWith('https://')) {
        final response = await http.get(Uri.parse(source));
        if (response.statusCode != 200) {
          throw Exception('HTTP ${response.statusCode}');
        }
        bytes = response.bodyBytes;
      } else {
        final file = File(source);
        if (!await file.exists()) {
          throw Exception('Image file not found on device.');
        }
        bytes = await file.readAsBytes();
      }

      final fileName = _buildDownloadFileName(source);
      final savedPath = await FilePicker.saveFile(
        dialogTitle: 'Save full-resolution image',
        fileName: fileName,
        type: FileType.image,
        bytes: bytes,
      );

      if (savedPath != null &&
          !kIsWeb &&
          !Platform.isAndroid &&
          !Platform.isIOS) {
        await File(savedPath).writeAsBytes(bytes);
      }

      if (!mounted) return;
      if (savedPath != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Saved full-res image: $fileName'),
              backgroundColor: AppColors.surface,
            ),
          );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Failed to download image: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _isDownloading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget imageWidget;
    if (widget.pokemon.isCustom) {
      imageWidget = widget.imageWidget;
    } else {
      if (_activeArt == 'normal') {
        imageWidget = widget.imageWidget;
      } else {
        imageWidget = CachedNetworkImage(
          imageUrl: widget.shinyUrl,
          fit: BoxFit.contain,
          placeholder:
              (context, url) => const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
          errorWidget:
              (context, url, error) => const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.wifi_off_rounded, color: Colors.white60, size: 64),
                  SizedBox(height: 12),
                  Text(
                    'Could not load shiny artwork',
                    style: TextStyle(color: Colors.white60, fontSize: 14),
                  ),
                ],
              ),
        );
      }
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // Full Screen Interactive Viewer
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.pop(context), // Tap outside to close
              child: Container(
                color: Colors.transparent,
                child:
                    widget.pokemon.isCustom && widget.allImages.isNotEmpty
                        ? PageView.builder(
                          controller: _dialogPageController,
                          itemCount: widget.allImages.length,
                          onPageChanged: (idx) {
                            setState(() {
                              _currentImageIndex = idx;
                            });
                          },
                          itemBuilder: (context, index) {
                            return Center(
                              child: InteractiveViewer(
                                minScale: 1.0,
                                maxScale: 6.0,
                                clipBehavior: Clip.none,
                                child: Hero(
                                  tag:
                                      index == 0
                                          ? 'pokemon-artwork-${widget.pokemon.id}'
                                          : 'pokemon-artwork-${widget.pokemon.id}-$index',
                                  child: widget.buildImageWidget(
                                    widget.allImages[index],
                                  ),
                                ),
                              ),
                            );
                          },
                        )
                        : Center(
                          child: InteractiveViewer(
                            minScale: 1.0,
                            maxScale: 6.0,
                            clipBehavior: Clip.none,
                            child: Hero(
                              tag: 'pokemon-artwork-${widget.pokemon.id}',
                              child: imageWidget,
                            ),
                          ),
                        ),
              ),
            ),
          ),
          // Download & Close buttons at top
          Positioned(
            top: MediaQuery.of(context).padding.top + 16,
            right: 16,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Download full-res image',
                  icon: _isDownloading
                      ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                      : const Icon(
                        Icons.download_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                  onPressed: _isDownloading ? null : _downloadCurrentImage,
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(
                    Icons.close_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          // Bottom Controls (Normal / Shiny toggles or custom image counts)
          Positioned(
            bottom: MediaQuery.of(context).padding.bottom + 24,
            left: 24,
            right: 24,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.isShinyAvailable) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      height: 54,
                      padding: const EdgeInsets.all(4),
                      color: Colors.black.withValues(alpha: 0.6),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                setState(() {
                                  _activeArt = 'normal';
                                });
                              },
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color:
                                      _activeArt == 'normal'
                                          ? AppColors.primary
                                          : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  'NORMAL FORM',
                                  style: TextStyle(
                                    color:
                                        _activeArt == 'normal'
                                            ? Colors.black
                                            : Colors.white70,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                setState(() {
                                  _activeArt = 'shiny';
                                });
                              },
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color:
                                      _activeArt == 'shiny'
                                          ? const Color(0xFFFFD600)
                                          : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '✨ SHINY FORM',
                                  style: TextStyle(
                                    color:
                                        _activeArt == 'shiny'
                                            ? Colors.black
                                            : Colors.white70,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ] else ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                      color: Colors.black.withValues(alpha: 0.6),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.auto_awesome_rounded,
                                color: Colors.blueAccent,
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                widget.allImages.length > 1
                                    ? 'Image ${_currentImageIndex + 1} of ${widget.allImages.length}'
                                    : 'Custom Imagination Pokémon',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          if (widget.allImages.length > 1) ...[
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(
                                widget.allImages.length,
                                (index) => Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color:
                                        _currentImageIndex == index
                                            ? Colors.white
                                            : Colors.white24,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
