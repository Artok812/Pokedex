import 'package:flutter/material.dart';
import '../../models/regional_dex.dart';
import '../../providers/regional_dex_provider.dart';
import '../../utils/app_colors.dart';
import '../type_badge.dart';

String formatRegionalId(int oneBasedId) =>
    '#${oneBasedId.toString().padLeft(3, '0')}';

String formatNationalId(int natId) =>
    '#${natId.toString().padLeft(4, '0')}';

Color bstTierColor(int bst) {
  if (bst >= 580) return const Color(0xFFFB7185);
  if (bst >= 520) return const Color(0xFFFFD600);
  if (bst >= 450) return const Color(0xFF34D399);
  return const Color(0xFF60A5FA);
}

class DexMetaChip extends StatelessWidget {
  final String label;
  final Color color;

  const DexMetaChip({
    super.key,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 0.8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class DexTypePill extends StatelessWidget {
  final String type;
  final VoidCallback? onTap;
  final bool selected;

  const DexTypePill({
    super.key,
    required this.type,
    this.onTap,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = TypeColors.getColor(type);
    final isLightBg = bg.computeLuminance() > 0.52;
    final fg = isLightBg ? const Color(0xFF10131D) : Colors.white;

    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: selected ? Border.all(color: Colors.white, width: 1.4) : null,
      ),
      child: Text(
        type.toUpperCase(),
        style: TextStyle(
          color: fg,
          fontSize: 9,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );

    if (onTap == null) return pill;
    return GestureDetector(onTap: onTap, child: pill);
  }
}

class DexEntryBadgesRow extends StatelessWidget {
  final CatalogPokemonEntry entry;
  final bool showTypes;
  final VoidCallback? onEditTags;

  const DexEntryBadgesRow({
    super.key,
    required this.entry,
    this.showTypes = true,
    this.onEditTags,
  });

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[
      if (entry.isCustom)
        const DexMetaChip(label: 'FAKEMON', color: Color(0xFFC084FC))
      else
        const DexMetaChip(label: 'OFFICIAL', color: Color(0xFF60A5FA)),
      if (entry.isRegional)
        const DexMetaChip(label: 'REGIONAL', color: Color(0xFFFBBF24)),
      if (entry.isMega)
        const DexMetaChip(label: 'MEGA', color: Color(0xFFFB7185)),
      if (onEditTags != null)
        InkWell(
          onTap: onEditTags,
          borderRadius: BorderRadius.circular(6),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: entry.hasTagOverride
                    ? AppColors.accent.withValues(alpha: 0.6)
                    : Colors.white.withValues(alpha: 0.14),
                width: 0.8,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.sell_outlined,
                  size: 10,
                  color: entry.hasTagOverride ? AppColors.accent : Colors.white70,
                ),
                const SizedBox(width: 3),
                Text(
                  'Tags',
                  style: TextStyle(
                    color:
                        entry.hasTagOverride ? AppColors.accent : Colors.white70,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      if (showTypes)
        for (final t in entry.types) DexTypePill(type: t),
    ];

    return Wrap(
      spacing: 4,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: chips,
    );
  }
}

/// Dialog for toggling editable form tags ('Regional Form', 'Mega Evolution')
/// on any Pokémon in the active Regional Dex.
Future<void> showEditDexTagsDialog(
  BuildContext context,
  CatalogPokemonEntry entry,
  RegionalDexProvider dexProvider,
) async {
  bool isRegional = entry.isRegional;
  bool isMega = entry.isMega;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          'Edit Tags — ${entry.name}',
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: const Color(0xFFFBBF24),
              checkColor: Colors.black,
              title: const Text(
                'Regional Form',
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
              subtitle: Text(
                'Counts under Regional Forms in filters & analytics',
                style: TextStyle(color: Colors.grey[400], fontSize: 11),
              ),
              value: isRegional,
              onChanged: (val) =>
                  setDialogState(() => isRegional = val ?? false),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: const Color(0xFFFB7185),
              checkColor: Colors.black,
              title: const Text(
                'Mega Evolution',
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
              subtitle: Text(
                'Counts under Mega Evos & evolution stage chains',
                style: TextStyle(color: Colors.grey[400], fontSize: 11),
              ),
              value: isMega,
              onChanged: (val) => setDialogState(() => isMega = val ?? false),
            ),
          ],
        ),
        actions: [
          if (entry.hasTagOverride)
            TextButton(
              onPressed: () {
                dexProvider.resetPokemonTags(entry.id);
                Navigator.pop(ctx);
              },
              child: const Text('Reset Auto'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              dexProvider.setPokemonTags(
                entry.id,
                isRegional: isRegional,
                isMega: isMega,
              );
              Navigator.pop(ctx);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    ),
  );
}
