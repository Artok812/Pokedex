import 'package:flutter/material.dart';
import '../providers/pokemon_provider.dart';
import '../utils/app_colors.dart';
import 'type_badge.dart';

void showPokemonTypeSelector(
  BuildContext context, {
  required PokemonProvider provider,
  required FilterScope scope,
  required bool isType1,
}) {
  final types = [
    'normal', 'fire', 'water', 'electric', 'grass', 'ice', 
    'fighting', 'poison', 'ground', 'flying', 'psychic', 'bug', 
    'rock', 'ghost', 'dragon', 'dark', 'steel', 'fairy'
  ];

  showModalBottomSheet(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Select ${isType1 ? "Primary" : "Secondary"} Type',
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.builder(
                  itemCount: types.length + 1,
                  itemBuilder: (ctx, index) {
                    if (index == 0) {
                      return ListTile(
                        title: const Text('None', style: TextStyle(color: Colors.grey)),
                        onTap: () {
                          if (isType1) {
                            provider.setTypeFilter(null, provider.getSelectedType2(scope), scope);
                          } else {
                            provider.setTypeFilter(provider.getSelectedType1(scope), null, scope);
                          }
                          Navigator.pop(ctx);
                        },
                      );
                    }
                    final t = types[index - 1];
                    return ListTile(
                      leading: TypeBadge(type: t),
                      title: Text(t[0].toUpperCase() + t.substring(1), style: const TextStyle(color: Colors.white)),
                      onTap: () {
                        if (isType1) {
                          provider.setTypeFilter(t, provider.getSelectedType2(scope), scope);
                        } else {
                          provider.setTypeFilter(provider.getSelectedType1(scope), t, scope);
                        }
                        Navigator.pop(ctx);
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

class PokemonTypeFilterBadge extends StatelessWidget {
  final String? type;
  final String hint;
  final double height;
  final double fontSize;

  const PokemonTypeFilterBadge({
    super.key,
    required this.type,
    required this.hint,
    this.height = 40,
    this.fontSize = 14,
  });

  @override
  Widget build(BuildContext context) {
    if (type == null) {
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey[800]!),
        ),
        child: Center(
          child: Text(
            hint,
            style: TextStyle(color: Colors.grey[600], fontSize: fontSize, fontWeight: FontWeight.w600),
          ),
        ),
      );
    }

    final color = TypeColors.getColor(type!);
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 1),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.3),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: Text(
          '${type![0].toUpperCase()}${type!.substring(1)} »',
          style: TextStyle(
            color: Colors.white,
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}

class PokemonSortSelector extends StatelessWidget {
  final PokemonProvider provider;
  final FilterScope scope;
  final EdgeInsetsGeometry padding;

  const PokemonSortSelector({
    super.key,
    required this.provider,
    required this.scope,
    this.padding = const EdgeInsets.symmetric(horizontal: 4),
  });

  @override
  Widget build(BuildContext context) {
    final sortNames = {
      PokemonSortOption.pokedexNumber: 'Pokedex #',
      PokemonSortOption.name: 'Name',
      PokemonSortOption.totalStats: 'Total Stats',
      PokemonSortOption.hp: 'HP',
      PokemonSortOption.attack: 'Attack',
      PokemonSortOption.defense: 'Defense',
      PokemonSortOption.specialAttack: 'Sp. Atk',
      PokemonSortOption.specialDefense: 'Sp. Def',
      PokemonSortOption.speed: 'Speed',
    };

    final currentSortOption = provider.getCurrentSortOption(scope);
    final currentSortOrder = provider.getCurrentSortOrder(scope);

    return Padding(
      padding: padding,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(Icons.sort_rounded, color: Colors.grey[500], size: 18),
              const SizedBox(width: 8),
              Text(
                'Sort by:',
                style: TextStyle(color: Colors.grey[500], fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 8),
              Theme(
                data: Theme.of(context).copyWith(
                  cardColor: AppColors.surface,
                ),
                child: PopupMenuButton<PokemonSortOption>(
                  offset: const Offset(0, 30),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.grey[800]!.withValues(alpha: 0.5), width: 1),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey[800]!),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          sortNames[currentSortOption] ?? 'Pokedex #',
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_drop_down, color: Colors.grey, size: 16),
                      ],
                    ),
                  ),
                  onSelected: (option) {
                    provider.setSortOption(option, currentSortOrder, scope);
                  },
                  itemBuilder: (context) => sortNames.entries.map((e) => PopupMenuItem<PokemonSortOption>(
                    value: e.key,
                    child: Text(e.value, style: const TextStyle(color: Colors.white)),
                  )).toList(),
                ),
              ),
            ],
          ),
          IconButton(
            icon: Icon(
              currentSortOrder == SortOrder.ascending ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
              color: AppColors.accent,
              size: 20,
            ),
            tooltip: currentSortOrder == SortOrder.ascending ? 'Ascending' : 'Descending',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () {
              final nextOrder = currentSortOrder == SortOrder.ascending ? SortOrder.descending : SortOrder.ascending;
              provider.setSortOption(currentSortOption, nextOrder, scope);
            },
          ),
        ],
      ),
    );
  }
}

void showPokemonRegionSelector(
  BuildContext context, {
  required PokemonProvider provider,
  required FilterScope scope,
}) {
  final regions = [
    'All', 'Kanto', 'Johto', 'Hoenn', 'Sinnoh', 'Unova', 'Kalos', 'Alola', 'Galar', 'Paldea'
  ];

  showModalBottomSheet(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Select Region',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.builder(
                  itemCount: regions.length,
                  itemBuilder: (ctx, index) {
                    final r = regions[index];
                    final isSelected = (provider.getSelectedRegion(scope) ?? 'All') == r;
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
                        provider.setRegionFilter(r == 'All' ? null : r, scope);
                        Navigator.pop(ctx);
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

class PokemonRegionFilterBadge extends StatelessWidget {
  final String? region;
  final double height;
  final double fontSize;

  const PokemonRegionFilterBadge({
    super.key,
    required this.region,
    this.height = 40,
    this.fontSize = 14,
  });

  @override
  Widget build(BuildContext context) {
    if (region == null || region == 'All') {
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey[800]!),
        ),
        child: Center(
          child: Text(
            'All Regions',
            style: TextStyle(color: Colors.grey[600], fontSize: fontSize, fontWeight: FontWeight.w600),
          ),
        ),
      );
    }

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.4), width: 1),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: Text(
          '$region Region »',
          style: TextStyle(
            color: AppColors.accent,
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}
