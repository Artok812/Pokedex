import 'package:flutter/material.dart';
import '../../models/regional_dex.dart';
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
  final String? highlightedType;
  final ValueChanged<String>? onTapType;

  const DexEntryBadgesRow({
    super.key,
    required this.entry,
    this.highlightedType,
    this.onTapType,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (entry.isCustom)
          const DexMetaChip(label: 'FAKEMON', color: Color(0xFFC084FC))
        else
          const DexMetaChip(label: 'OFFICIAL', color: Color(0xFF60A5FA)),
        if (entry.isRegional)
          const DexMetaChip(label: 'REGIONAL', color: Color(0xFFFBBF24)),
        if (entry.isMega)
          const DexMetaChip(label: 'MEGA', color: Color(0xFFFB7185)),
        for (final t in entry.types)
          DexTypePill(
            type: t,
            selected: highlightedType == t,
            onTap: onTapType == null ? null : () => onTapType!(t),
          ),
      ],
    );
  }
}
