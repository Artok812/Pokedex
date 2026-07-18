import 'package:flutter/material.dart';
import '../../models/team_member.dart';
import '../../utils/nature_utils.dart';

class CustomizerStatsTab extends StatelessWidget {
  final int slotIndex;
  final TeamMember member;
  final Color themeColor;

  const CustomizerStatsTab({
    super.key,
    required this.slotIndex,
    required this.member,
    required this.themeColor,
  });

  Widget _buildTableHeaderCell(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.grey,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildTableCell(String text, {TextStyle? style}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text,
        style: style ?? const TextStyle(color: Colors.white70, fontSize: 12),
        textAlign: TextAlign.center,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pokemon = member.pokemon;
    final natureMods = NatureUtils.getNatureMultipliers(member.selectedNature);
    final abilityItemMods = NatureUtils.getAbilityAndItemMultipliers(
      pokemon,
      member.selectedAbility,
      member.heldItem,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Calculated Stats (Lv. 100)',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Table(
          columnWidths: const {
            0: FlexColumnWidth(1.2),
            1: FlexColumnWidth(1.0),
            2: FlexColumnWidth(1.5),
            3: FlexColumnWidth(1.2),
            4: FlexColumnWidth(1.2),
            5: FlexColumnWidth(1.0),
          },
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            TableRow(
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Colors.white12, width: 1),
                ),
              ),
              children: [
                _buildTableHeaderCell('Stat'),
                _buildTableHeaderCell('Base'),
                _buildTableHeaderCell('IV/EV'),
                _buildTableHeaderCell('Nature'),
                _buildTableHeaderCell('Abil/Item'),
                _buildTableHeaderCell('Final'),
              ],
            ),
            ...NatureUtils.statLabels.entries.map((entry) {
              final statKey = entry.key;
              final label = entry.value;

              final base = pokemon.stats[statKey] ?? 0;
              final iv = member.ivs[statKey] ?? 31;
              final ev = member.evs[statKey] ?? 0;

              int rawVal;
              if (statKey == 'hp') {
                if (pokemon.name.toLowerCase() == 'shedinja') {
                  rawVal = 1;
                } else {
                  rawVal = (2 * base) + iv + (ev ~/ 4) + 110;
                }
              } else {
                rawVal = (2 * base) + iv + (ev ~/ 4) + 5;
              }

              final natMod = natureMods[statKey] ?? 1.0;
              final aiMod = abilityItemMods[statKey] ?? 1.0;

              int finalVal;
              if (statKey == 'hp') {
                finalVal = rawVal;
              } else {
                finalVal = (rawVal * natMod * aiMod).toInt();
              }

              String natModStr = natMod == 1.0 ? '-' : 'x${natMod.toStringAsFixed(1)}';
              Color natColor = natMod > 1.0
                  ? Colors.greenAccent
                  : (natMod < 1.0 ? Colors.redAccent : Colors.grey);

              String aiModStr = aiMod == 1.0 ? '-' : 'x${aiMod.toStringAsFixed(1)}';
              Color aiColor = aiMod > 1.0 ? Colors.purpleAccent : Colors.grey;

              return TableRow(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Colors.grey[900]!, width: 0.5),
                  ),
                ),
                children: [
                  _buildTableCell(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  _buildTableCell('$base'),
                  _buildTableCell(
                    '$iv / $ev',
                    style: TextStyle(color: Colors.grey[400]),
                  ),
                  _buildTableCell(
                    natModStr,
                    style: TextStyle(
                      color: natColor,
                      fontWeight: natMod != 1.0 ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  _buildTableCell(
                    aiModStr,
                    style: TextStyle(
                      color: aiColor,
                      fontWeight: aiMod != 1.0 ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  _buildTableCell(
                    '$finalVal',
                    style: TextStyle(
                      color: themeColor,
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                    ),
                  ),
                ],
              );
            }),
          ],
        ),
      ],
    );
  }
}
