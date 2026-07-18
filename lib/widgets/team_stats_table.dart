import 'package:flutter/material.dart';
import '../models/team.dart';

class TeamStatsTable extends StatelessWidget {
  final PokemonTeam team;

  const TeamStatsTable({super.key, required this.team});

  @override
  Widget build(BuildContext context) {
    if (team.isEmpty) return const SizedBox.shrink();

    final nonNullMembers = team.members.where((m) => m != null).map((m) => m!.pokemon).toList();
    if (nonNullMembers.isEmpty) return const SizedBox.shrink();

    // Calculate averages
    final int count = nonNullMembers.length;
    int sumHp = 0, sumAtk = 0, sumDef = 0, sumSpA = 0, sumSpD = 0, sumSpe = 0, sumTotal = 0;

    for (final p in nonNullMembers) {
      sumHp += p.stats['hp'] ?? 0;
      sumAtk += p.stats['attack'] ?? 0;
      sumDef += p.stats['defense'] ?? 0;
      sumSpA += p.stats['special-attack'] ?? 0;
      sumSpD += p.stats['special-defense'] ?? 0;
      sumSpe += p.stats['speed'] ?? 0;
      sumTotal += p.stats.values.fold<int>(0, (sum, val) => sum + val);
    }

    final avgHp = count > 0 ? (sumHp / count).round() : 0;
    final avgAtk = count > 0 ? (sumAtk / count).round() : 0;
    final avgDef = count > 0 ? (sumDef / count).round() : 0;
    final avgSpA = count > 0 ? (sumSpA / count).round() : 0;
    final avgSpD = count > 0 ? (sumSpD / count).round() : 0;
    final avgSpe = count > 0 ? (sumSpe / count).round() : 0;
    final avgTotal = count > 0 ? (sumTotal / count).round() : 0;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[800]!.withValues(alpha: 0.5)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Table(
            columnWidths: const {
              0: FlexColumnWidth(2.2),
              1: FlexColumnWidth(1.0),
              2: FlexColumnWidth(1.0),
              3: FlexColumnWidth(1.0),
              4: FlexColumnWidth(1.0),
              5: FlexColumnWidth(1.0),
              6: FlexColumnWidth(1.0),
              7: FlexColumnWidth(1.2),
            },
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            border: TableBorder(
              horizontalInside: BorderSide(
                color: Colors.white.withValues(alpha: 0.08),
                width: 1,
              ),
            ),
            children: [
              TableRow(
                decoration: const BoxDecoration(
                  color: Color(0xFF2A2A3E),
                ),
                children: [
                  _buildHeaderCell(''),
                  _buildHeaderCell('HP'),
                  _buildHeaderCell('ATK'),
                  _buildHeaderCell('DEF'),
                  _buildHeaderCell('SpA'),
                  _buildHeaderCell('SpD'),
                  _buildHeaderCell('SPD'),
                  _buildHeaderCell('Total'),
                ],
              ),
              ...nonNullMembers.map((p) {
                final total = p.stats.values.fold<int>(0, (sum, val) => sum + val);
                return TableRow(
                  children: [
                    _buildCell(p.displayName, isBold: true, alignLeft: true),
                    _buildCell('${p.stats['hp'] ?? 0}'),
                    _buildCell('${p.stats['attack'] ?? 0}'),
                    _buildCell('${p.stats['defense'] ?? 0}'),
                    _buildCell('${p.stats['special-attack'] ?? 0}'),
                    _buildCell('${p.stats['special-defense'] ?? 0}'),
                    _buildCell('${p.stats['speed'] ?? 0}'),
                    _buildCell('$total', isBold: true, textColor: const Color(0xFFFFD600)),
                  ],
                );
              }),
              TableRow(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.2),
                ),
                children: [
                  _buildCell('Average', isBold: true, isHeadingColor: true, alignLeft: true),
                  _buildCell('$avgHp', isBold: true),
                  _buildCell('$avgAtk', isBold: true),
                  _buildCell('$avgDef', isBold: true),
                  _buildCell('$avgSpA', isBold: true),
                  _buildCell('$avgSpD', isBold: true),
                  _buildCell('$avgSpe', isBold: true),
                  _buildCell('$avgTotal', isBold: true, textColor: const Color(0xFFFFD600)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCell(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 4.0),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
        textAlign: text.isEmpty ? TextAlign.left : TextAlign.right,
      ),
    );
  }

  Widget _buildCell(
    String text, {
    bool isBold = false,
    bool isHeadingColor = false,
    Color? textColor,
    bool alignLeft = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 4.0),
      child: Text(
        text,
        style: TextStyle(
          color: textColor ?? (isHeadingColor ? Colors.white : Colors.grey[300]),
          fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
          fontSize: 12,
        ),
        textAlign: alignLeft ? TextAlign.left : TextAlign.right,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
