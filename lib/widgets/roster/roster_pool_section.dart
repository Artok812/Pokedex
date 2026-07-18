import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';
import '../../models/pokemon.dart';
import '../../models/roster.dart';
import '../../providers/roster_provider.dart';
import '../../providers/pokemon_provider.dart';
import '../../utils/app_colors.dart';
import '../pokemon_filter_widgets.dart';
import '../offline_image.dart';
import '../dialogs/roster_dialogs.dart';
import '../../screens/pokemon_detail_screen.dart';
import '../type_badge.dart';
import '../../services/poke_api_service.dart';

enum RosterDeployedFilter {
  all,
  deployedActive,
  deployedAny,
  undeployed,
  unassigned,
}

enum RosterSortOption {
  pokedexNumber,
  name,
  totalStats,
}

class RosterPoolSection extends StatefulWidget {
  final RotatingRoster roster;
  final ScrollController scrollController;

  const RosterPoolSection({
    super.key,
    required this.roster,
    required this.scrollController,
  });

  @override
  State<RosterPoolSection> createState() => _RosterPoolSectionState();
}

class _RosterPoolSectionState extends State<RosterPoolSection> {
  String _rosterSearchQuery = '';
  RosterDeployedFilter _deployedFilter = RosterDeployedFilter.all;
  RosterSortOption _rosterSortOption = RosterSortOption.pokedexNumber;
  SortOrder _rosterSortOrder = SortOrder.ascending;
  String? _rosterSelectedType1;
  String? _rosterSelectedType2;
  String? _rosterSelectedRegion;
  bool _isRosterFilterVisible = false;

  List<RosterMember> _filteredRosterMembers = [];
  Timer? _searchDebounce;
  final TextEditingController _searchTextController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchTextController.text = _rosterSearchQuery;
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<RosterProvider>().addListener(_onProviderChanged);
        context.read<PokemonProvider>().addListener(_onProviderChanged);
        _computeFilteredRosterMembers();
        setState(() {});
      }
    });
  }

  @override
  void didUpdateWidget(RosterPoolSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.roster != oldWidget.roster) {
      _computeFilteredRosterMembers();
    }
  }

  @override
  void dispose() {
    try {
      context.read<RosterProvider>().removeListener(_onProviderChanged);
      context.read<PokemonProvider>().removeListener(_onProviderChanged);
    } catch (_) {}
    _searchDebounce?.cancel();
    _searchTextController.dispose();
    super.dispose();
  }

  void _onProviderChanged() {
    if (mounted) {
      setState(() {
        _computeFilteredRosterMembers();
      });
    }
  }

  void _computeFilteredRosterMembers() {
    final rosterProvider = context.read<RosterProvider>();
    final pokemonProvider = context.read<PokemonProvider>();

    final list = widget.roster.members.where((member) {
      // 1. Text filter
      if (_rosterSearchQuery.isNotEmpty) {
        final lowerQuery = _rosterSearchQuery.toLowerCase();
        final matchesName = member.pokemon.displayName.toLowerCase().contains(lowerQuery);
        final cleanQuery = lowerQuery.replaceAll('#', '').trim();
        final matchesId = member.pokemon.id.toString() == cleanQuery ||
                          member.pokemon.speciesId.toString() == cleanQuery ||
                          member.pokemon.speciesId.toString().padLeft(3, '0') == cleanQuery;
        if (!matchesName && !matchesId) return false;
      }

      // 2. Type filter
      if (_rosterSelectedType1 != null || _rosterSelectedType2 != null) {
        final types = pokemonProvider.pokemonTypesMap[member.pokemon.id.toString()] ??
            pokemonProvider.pokemonTypesMap[member.pokemon.name] ??
            member.pokemon.types;

        if (types.isEmpty) return false;

        final t1 = _rosterSelectedType1;
        final t2 = _rosterSelectedType2;

        if (t1 != null && t2 != null) {
          if (t1 == t2) {
            if (types.length != 1 || !types.contains(t1.toLowerCase())) {
              return false;
            }
          } else {
            if (types.length != 2 ||
                !types.contains(t1.toLowerCase()) ||
                !types.contains(t2.toLowerCase())) {
              return false;
            }
          }
        } else if (t1 != null) {
          if (!types.contains(t1.toLowerCase())) return false;
        } else if (t2 != null) {
          if (!types.contains(t2.toLowerCase())) return false;
        }
      }

      // Region filter
      if (_rosterSelectedRegion != null && _rosterSelectedRegion != 'All') {
        final reg = PokeApiService.getRegionForPokemon(member.pokemon.id, member.pokemon.name);
        if (reg.toLowerCase() != _rosterSelectedRegion!.toLowerCase()) return false;
      }

      // 3. Deployment status filter
      switch (_deployedFilter) {
        case RosterDeployedFilter.all:
          break;
        case RosterDeployedFilter.deployedActive:
          if (!rosterProvider.isMemberOnActiveTeam(member.id)) return false;
          break;
        case RosterDeployedFilter.deployedAny:
          final onAny = widget.roster.teams.any((t) => t.slots.any((s) => s.rosterMemberId == member.id));
          if (!onAny) return false;
          break;
        case RosterDeployedFilter.undeployed:
          if (rosterProvider.isMemberOnActiveTeam(member.id)) return false;
          break;
        case RosterDeployedFilter.unassigned:
          final onAny = widget.roster.teams.any((t) => t.slots.any((s) => s.rosterMemberId == member.id));
          if (onAny) return false;
          break;
      }

      return true;
    }).toList();

    // Sort list
    list.sort((a, b) {
      int comparison = 0;
      switch (_rosterSortOption) {
        case RosterSortOption.pokedexNumber:
          comparison = a.pokemon.speciesId.compareTo(b.pokemon.speciesId);
          break;
        case RosterSortOption.name:
          comparison = a.pokemon.displayName.compareTo(b.pokemon.displayName);
          break;
        case RosterSortOption.totalStats:
          comparison = _getPokemonStatTotal(a.pokemon).compareTo(_getPokemonStatTotal(b.pokemon));
          break;
      }
      if (comparison == 0) {
        comparison = a.pokemon.id.compareTo(b.pokemon.id);
      }
      return _rosterSortOrder == SortOrder.ascending ? comparison : -comparison;
    });

    _filteredRosterMembers = list;
  }

  String _formatName(String name) {
    return name.replaceAll('-', ' ').split(' ').map((w) {
      if (w.isEmpty) return '';
      return w[0].toUpperCase() + w.substring(1);
    }).join(' ');
  }

  int _getPokemonStatTotal(Pokemon pokemon) {
    int total = 0;
    pokemon.stats.forEach((key, value) {
      total += value;
    });
    return total;
  }

  void _showRosterTypeSelector(BuildContext context, bool isType1) {
    final types = [
      'normal', 'fire', 'water', 'electric', 'grass', 'ice',
      'fighting', 'poison', 'ground', 'flying', 'psychic', 'bug',
      'rock', 'ghost', 'dragon', 'dark', 'steel', 'fairy',
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Container(
            padding: const EdgeInsets.only(top: 20, bottom: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Select Roster ${isType1 ? "Primary" : "Secondary"} Type',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.builder(
                    itemCount: types.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return ListTile(
                          title: const Text(
                            'None',
                            style: TextStyle(color: Colors.grey),
                          ),
                          onTap: () {
                            setState(() {
                              if (isType1) {
                                _rosterSelectedType1 = null;
                              } else {
                                _rosterSelectedType2 = null;
                              }
                              _computeFilteredRosterMembers();
                            });
                            Navigator.pop(context);
                          },
                        );
                      }
                      final t = types[index - 1];
                      return ListTile(
                        leading: TypeBadge(type: t),
                        title: Text(
                          t[0].toUpperCase() + t.substring(1),
                          style: const TextStyle(color: Colors.white),
                        ),
                        onTap: () {
                          setState(() {
                            if (isType1) {
                              _rosterSelectedType1 = t;
                            } else {
                              _rosterSelectedType2 = t;
                            }
                            _computeFilteredRosterMembers();
                          });
                          Navigator.pop(context);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showRosterRegionSelector(BuildContext context) {
    final regions = [
      'All', 'Kanto', 'Johto', 'Hoenn', 'Sinnoh', 'Unova', 'Kalos', 'Alola', 'Galar', 'Paldea'
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Container(
            padding: const EdgeInsets.only(top: 20, bottom: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Select Roster Region',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.builder(
                    itemCount: regions.length,
                    itemBuilder: (context, index) {
                      final r = regions[index];
                      final isSelected = (_rosterSelectedRegion ?? 'All') == r;
                      return ListTile(
                        title: Text(
                          r,
                          style: TextStyle(
                            color: isSelected ? AppColors.accent : Colors.white,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                        trailing: isSelected ? const Icon(Icons.check_rounded, color: AppColors.accent) : null,
                        onTap: () {
                          setState(() {
                            _rosterSelectedRegion = r == 'All' ? null : r;
                            _computeFilteredRosterMembers();
                          });
                          Navigator.pop(context);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showAbilitySelector(BuildContext context, RosterMember member) {
    final rosterProvider = context.read<RosterProvider>();
    final abilities = member.pokemon.abilities;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Container(
            padding: const EdgeInsets.only(top: 20, bottom: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Select Ability for ${member.pokemon.displayName}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                if (abilities.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20.0),
                    child: Text('No abilities available for this Pokémon.', style: TextStyle(color: Colors.grey)),
                  )
                else
                  ...abilities.map((ability) {
                    final isSelected = member.selectedAbility.toLowerCase() == ability.toLowerCase();
                    final displayName = _formatName(ability);

                    return ListTile(
                      leading: Icon(
                        isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                        color: isSelected ? AppColors.accent : Colors.grey,
                      ),
                      title: Text(
                        displayName,
                        style: const TextStyle(color: Colors.white),
                      ),
                      onTap: () {
                        rosterProvider.updateRosterMemberAbility(member.id, ability);
                        Navigator.pop(ctx);
                      },
                    );
                  }),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showMemberTeamsSelector(
    BuildContext context,
    RosterMember member,
    List<RosterTeam> memberTeams,
    RosterProvider rosterProvider,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Container(
            padding: const EdgeInsets.only(top: 20, bottom: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Teams with ${member.pokemon.displayName}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: memberTeams.length,
                    itemBuilder: (context, index) {
                      final team = memberTeams[index];
                      final isActive = team.id == rosterProvider.activeTeam?.id;
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                        leading: Icon(
                          isActive ? Icons.star_rounded : Icons.star_outline_rounded,
                          color: isActive ? AppColors.accent : Colors.grey[700],
                          size: 24,
                        ),
                        title: Text(
                          team.name,
                          style: TextStyle(
                            color: isActive ? Colors.white : Colors.white70,
                            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Row(
                            children: team.slots.map((slot) {
                              if (slot.rosterMemberId == null) {
                                return Container(
                                  width: 28,
                                  height: 28,
                                  margin: const EdgeInsets.only(right: 6),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.grey[800]!, width: 1),
                                    color: Colors.black12,
                                  ),
                                  child: const Center(
                                    child: Icon(Icons.add, size: 10, color: Colors.grey),
                                  ),
                                );
                              }
                              final memberInSlot = rosterProvider.activeRoster?.members
                                  .where((m) => m.id == slot.rosterMemberId)
                                  .firstOrNull;
                              if (memberInSlot == null) {
                                return const SizedBox.shrink();
                              }
                              return Container(
                                width: 28,
                                height: 28,
                                margin: const EdgeInsets.only(right: 6),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: const Color(0xFF131322),
                                  border: Border.all(
                                    color: TypeColors.getColor(memberInSlot.pokemon.primaryType).withValues(alpha: 0.3),
                                    width: 1,
                                  ),
                                ),
                                child: ClipOval(
                                  child: OfflineImage(
                                    pokemonId: memberInSlot.pokemon.id,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        onTap: () {
                          rosterProvider.setActiveTeamInActiveRoster(team.id);
                          Navigator.pop(ctx);
                          widget.scrollController.animateTo(
                            0,
                            duration: const Duration(milliseconds: 500),
                            curve: Curves.easeInOut,
                          );
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDeploymentStatusDropdown() {
    final filterNames = {
      RosterDeployedFilter.all: 'All',
      RosterDeployedFilter.deployedActive: 'Active Team',
      RosterDeployedFilter.deployedAny: 'Any Team',
      RosterDeployedFilter.undeployed: 'Undeployed',
      RosterDeployedFilter.unassigned: 'Unassigned',
    };

    return Theme(
      data: Theme.of(context).copyWith(
        cardColor: AppColors.surface,
      ),
      child: PopupMenuButton<RosterDeployedFilter>(
        offset: const Offset(0, 42),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.grey[800]!.withValues(alpha: 0.5), width: 1),
        ),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: const Color(0xFF131322),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey[850]!),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                filterNames[_deployedFilter] ?? 'All',
                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const Icon(Icons.arrow_drop_down_rounded, color: Colors.grey, size: 22),
            ],
          ),
        ),
        onSelected: (filter) {
          setState(() {
            _deployedFilter = filter;
            _computeFilteredRosterMembers();
          });
        },
        itemBuilder: (context) => filterNames.entries.map((e) {
          final isSelected = _deployedFilter == e.key;
          return PopupMenuItem<RosterDeployedFilter>(
            value: e.key,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  e.value,
                  style: TextStyle(
                    color: isSelected ? AppColors.accent : Colors.white,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                if (isSelected)
                  const Icon(Icons.check_rounded, color: AppColors.accent, size: 16),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildRosterSortSelector() {
    final sortNames = {
      RosterSortOption.pokedexNumber: 'Pokedex #',
      RosterSortOption.name: 'Name',
      RosterSortOption.totalStats: 'Total Stats',
    };

    return Theme(
      data: Theme.of(context).copyWith(
        cardColor: AppColors.surface,
      ),
      child: PopupMenuButton<RosterSortOption>(
        offset: const Offset(0, 30),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.grey[800]!.withValues(alpha: 0.5), width: 1),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF131322),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey[850]!),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                sortNames[_rosterSortOption] ?? 'Pokedex #',
                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.arrow_drop_down, color: Colors.grey, size: 14),
            ],
          ),
        ),
        onSelected: (option) {
          setState(() {
            _rosterSortOption = option;
            _computeFilteredRosterMembers();
          });
        },
        itemBuilder: (context) => sortNames.entries.map((e) => PopupMenuItem<RosterSortOption>(
          value: e.key,
          child: Text(e.value, style: const TextStyle(color: Colors.white)),
        )).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rosterProvider = context.watch<RosterProvider>();

    // Use cached filtered and sorted roster members pool list
    final filteredRosterMembers = _filteredRosterMembers;
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 24),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            if (index == 0) {
              // Roster Pool Header & Search Box Row
              return Padding(
                padding: const EdgeInsets.only(left: 20, right: 20, top: 10, bottom: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Roster Pool (${widget.roster.members.length})',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.roster.members.length > 5)
                          SizedBox(
                            width: 140,
                            height: 36,
                            child: TextField(
                              controller: _searchTextController,
                              onChanged: (val) {
                                _searchDebounce?.cancel();
                                _searchDebounce = Timer(const Duration(milliseconds: 150), () {
                                  if (mounted) {
                                    setState(() {
                                      _rosterSearchQuery = val;
                                      _computeFilteredRosterMembers();
                                    });
                                  }
                                });
                              },
                              style: const TextStyle(color: Colors.white, fontSize: 12),
                              decoration: InputDecoration(
                                hintText: 'Filter pool...',
                                hintStyle: const TextStyle(color: Colors.grey, fontSize: 11),
                                prefixIcon: const Icon(Icons.filter_list_rounded, color: Colors.grey, size: 14),
                                contentPadding: EdgeInsets.zero,
                                filled: true,
                                fillColor: AppColors.surface,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(color: Colors.grey[800]!),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(color: Colors.grey[900]!),
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: Icon(
                            Icons.tune_rounded,
                            color: _isRosterFilterVisible ? AppColors.accent : Colors.grey,
                            size: 20,
                          ),
                          onPressed: () {
                            setState(() {
                              _isRosterFilterVisible = !_isRosterFilterVisible;
                            });
                          },
                          constraints: const BoxConstraints(),
                          padding: EdgeInsets.zero,
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }

            if (index == 1) {
              // Collapsible Filter Card UI
              return AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                child: !_isRosterFilterVisible
                    ? const SizedBox.shrink()
                    : Container(
                        margin: const EdgeInsets.only(top: 4, bottom: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          border: Border(
                            top: BorderSide(color: Colors.grey[850]!),
                            bottom: BorderSide(color: Colors.grey[850]!),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Deployment Status',
                              style: TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            _buildDeploymentStatusDropdown(),
                            const SizedBox(height: 14),

                            const Text(
                              'Filter by Types',
                              style: TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => _showRosterTypeSelector(context, true),
                                    child: PokemonTypeFilterBadge(
                                      type: _rosterSelectedType1,
                                      hint: 'Primary Type',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => _showRosterTypeSelector(context, false),
                                    child: PokemonTypeFilterBadge(
                                      type: _rosterSelectedType2,
                                      hint: 'Secondary Type',
                                    ),
                                  ),
                                ),
                                if (_rosterSelectedType1 != null || _rosterSelectedType2 != null) ...[
                                  const SizedBox(width: 8),
                                  GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        _rosterSelectedType1 = null;
                                        _rosterSelectedType2 = null;
                                        _computeFilteredRosterMembers();
                                      });
                                    },
                                    child: Container(
                                      height: 40,
                                      width: 40,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF131322),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: Colors.grey[850]!),
                                      ),
                                      child: const Icon(Icons.clear_rounded, color: Colors.redAccent, size: 16),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => _showRosterRegionSelector(context),
                                    child: PokemonRegionFilterBadge(
                                      region: _rosterSelectedRegion,
                                    ),
                                  ),
                                ),
                                if (_rosterSelectedRegion != null && _rosterSelectedRegion != 'All') ...[
                                  const SizedBox(width: 8),
                                  GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        _rosterSelectedRegion = null;
                                        _computeFilteredRosterMembers();
                                      });
                                    },
                                    child: Container(
                                      height: 40,
                                      width: 40,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF131322),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: Colors.grey[850]!),
                                      ),
                                      child: const Icon(Icons.clear_rounded, color: Colors.redAccent, size: 16),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 14),

                            Row(
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Sort by',
                                      style: TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 8),
                                    _buildRosterSortSelector(),
                                  ],
                                ),
                                const Spacer(),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    const Text(
                                      'Order',
                                      style: TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 8),
                                    IconButton(
                                      icon: Icon(
                                        _rosterSortOrder == SortOrder.ascending
                                            ? Icons.arrow_upward_rounded
                                            : Icons.arrow_downward_rounded,
                                        color: AppColors.accent,
                                        size: 20,
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          _rosterSortOrder = _rosterSortOrder == SortOrder.ascending
                                              ? SortOrder.descending
                                              : SortOrder.ascending;
                                          _computeFilteredRosterMembers();
                                        });
                                      },
                                      constraints: const BoxConstraints(),
                                      padding: EdgeInsets.zero,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
              );
            }

            // Index 2+
            if (widget.roster.members.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.catching_pokemon_rounded, size: 64, color: Colors.grey[700]),
                      const SizedBox(height: 12),
                      Text(
                        'Your Roster is empty!',
                        style: TextStyle(color: Colors.grey[400], fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Click the search icon in the top right to search and add Pokémon to your roster.',
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            }

            if (filteredRosterMembers.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 40),
                  child: Text(
                    'No roster members match your filter.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              );
            }

            final memberIndex = index - 2;
            final member = filteredRosterMembers[memberIndex];
            final mon = member.pokemon;
            final typeColor = TypeColors.getColor(mon.primaryType);
            final isDeployed = rosterProvider.isMemberOnActiveTeam(member.id);
            final deployedSlot = rosterProvider.getActiveTeamSlotIndex(member.id);
            final memberTeams = widget.roster.teams.where((t) => t.slots.any((s) => s.rosterMemberId == member.id)).toList();

            return Container(
              margin: const EdgeInsets.only(left: 20, right: 20, bottom: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.surface,
                    Color.lerp(AppColors.surface, typeColor, 0.08)!,
                  ],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDeployed ? typeColor.withValues(alpha: 0.4) : Colors.grey[850]!,
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isDeployed ? typeColor.withValues(alpha: 0.1) : Colors.black26,
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          CupertinoPageRoute(
                            builder: (_) => PokemonDetailScreen(initialPokemonId: mon.id),
                          ),
                        );
                      },
                      child: Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              typeColor.withValues(alpha: 0.2),
                              typeColor.withValues(alpha: 0.02),
                            ],
                          ),
                          border: Border.all(
                            color: typeColor.withValues(alpha: 0.25),
                            width: 1.5,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(30),
                          child: OfflineImage(
                            pokemonId: mon.id,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                mon.displayName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                mon.pokedexNumber,
                                style: TextStyle(
                                  color: Colors.grey[500],
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: mon.types.map((t) {
                              final color = TypeColors.getColor(t);
                              return Container(
                                width: 55,
                                margin: const EdgeInsets.only(right: 6),
                                padding: const EdgeInsets.symmetric(vertical: 2),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: color.withValues(alpha: 0.3),
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  t.toUpperCase(),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: color.withValues(alpha: 0.9),
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              InkWell(
                                onTap: () => _showAbilitySelector(context, member),
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF131322),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.grey[850]!,
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.star_rounded,
                                        color: Colors.amber,
                                        size: 13,
                                      ),
                                      const SizedBox(width: 4),
                                      const Text(
                                        'Ability: ',
                                        style: TextStyle(
                                          color: Colors.grey,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      Text(
                                        _formatName(member.selectedAbility),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(Icons.arrow_drop_down, color: Colors.grey, size: 14),
                                    ],
                                  ),
                                ),
                              ),
                              if (memberTeams.isNotEmpty)
                                InkWell(
                                  onTap: () => _showMemberTeamsSelector(context, member, memberTeams, rosterProvider),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF131322),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: typeColor.withValues(alpha: 0.12),
                                        width: 1,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.folder_special_rounded,
                                          color: typeColor.withValues(alpha: 0.8),
                                          size: 13,
                                        ),
                                        const SizedBox(width: 5),
                                        const Text(
                                          'Teams: ',
                                          style: TextStyle(
                                            color: Colors.grey,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        Text(
                                          '${memberTeams.length}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const Icon(
                                          Icons.arrow_drop_down,
                                          color: Colors.grey,
                                          size: 14,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isDeployed) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: typeColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: typeColor.withValues(alpha: 0.35),
                                width: 1,
                              ),
                            ),
                            child: Text(
                              'Slot ${deployedSlot! + 1}',
                              style: TextStyle(
                                color: typeColor,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isDeployed)
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline_rounded, color: Colors.redAccent),
                                tooltip: 'Undeploy from sub-team',
                                onPressed: () => rosterProvider.removeMemberFromSubTeam(deployedSlot!),
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(8),
                              )
                            else
                              IconButton(
                                icon: Icon(Icons.add_circle_outline_rounded, color: typeColor),
                                tooltip: 'Deploy to sub-team',
                                onPressed: () {
                                  final activeTeam = widget.roster.activeTeam;
                                  if (activeTeam != null) {
                                    final emptyIndex = activeTeam.slots.indexWhere((s) => s.rosterMemberId == null);
                                    if (emptyIndex != -1) {
                                      rosterProvider.setSubTeamSlot(emptyIndex, member.id);
                                    } else {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Active sub-team is full! Remove a member first.'),
                                          backgroundColor: Colors.redAccent,
                                        ),
                                      );
                                    }
                                  }
                                },
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(8),
                              ),
                            IconButton(
                              icon: Icon(Icons.delete_outline_rounded, color: Colors.grey[600]),
                              tooltip: 'Delete from roster',
                              onPressed: () => RosterDialogs.showRemoveConfirmation(
                                context,
                                mon,
                                title: 'Delete from Roster?',
                                content: 'Are you sure you want to delete ${mon.displayName} from this roster pool?',
                                onConfirm: () => rosterProvider.removePokemonFromRoster(member.id),
                              ),
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.all(8),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
          childCount: widget.roster.members.isEmpty || filteredRosterMembers.isEmpty ? 3 : filteredRosterMembers.length + 2,
        ),
      ),
    );
  }
}
