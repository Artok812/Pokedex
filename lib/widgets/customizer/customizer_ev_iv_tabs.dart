import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/team_member.dart';
import '../../providers/team_provider.dart';
import '../../utils/nature_utils.dart';

class CustomizerEvsTab extends StatelessWidget {
  final int slotIndex;
  final TeamMember member;
  final Color themeColor;

  const CustomizerEvsTab({
    super.key,
    required this.slotIndex,
    required this.member,
    required this.themeColor,
  });

  @override
  Widget build(BuildContext context) {
    final teamProvider = context.read<TeamProvider>();
    final totalEvs = member.evs.values.fold<int>(0, (sum, val) => sum + val);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'EV Spread',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: totalEvs == 510
                    ? Colors.green.withValues(alpha: 0.2)
                    : const Color(0xFF2A2A3E),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: totalEvs == 510 ? Colors.greenAccent : Colors.grey[850]!,
                ),
              ),
              child: Text(
                'Total EVs: $totalEvs / 510',
                style: TextStyle(
                  color: totalEvs == 510 ? Colors.greenAccent : Colors.grey[300],
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...NatureUtils.statLabels.entries.map((entry) {
          final statKey = entry.key;
          final label = entry.value;
          final val = member.evs[statKey] ?? 0;

          final otherSum = member.evs.entries
              .where((e) => e.key != statKey)
              .fold<int>(0, (sum, e) => sum + e.value);
          final maxAllowed = (510 - otherSum).clamp(0, 252);

          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 45,
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 7,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 14,
                      ),
                    ),
                    child: Slider(
                      value: val.toDouble(),
                      min: 0,
                      max: 252,
                      activeColor: themeColor,
                      inactiveColor: Colors.grey[850],
                      onChanged: (newVal) {
                        final targetVal = newVal.toInt().clamp(0, maxAllowed);
                        teamProvider.updateActiveTeamMemberEv(
                          slotIndex,
                          statKey,
                          targetVal,
                        );
                      },
                    ),
                  ),
                ),
                SizedBox(
                  width: 35,
                  child: Text(
                    '$val',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

class CustomizerIvsTab extends StatelessWidget {
  final int slotIndex;
  final TeamMember member;
  final Color themeColor;

  const CustomizerIvsTab({
    super.key,
    required this.slotIndex,
    required this.member,
    required this.themeColor,
  });

  @override
  Widget build(BuildContext context) {
    final teamProvider = context.read<TeamProvider>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'IV Spread',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        ...NatureUtils.statLabels.entries.map((entry) {
          final statKey = entry.key;
          final label = entry.value;
          final val = member.ivs[statKey] ?? 31;

          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 45,
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 7,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 14,
                      ),
                    ),
                    child: Slider(
                      value: val.toDouble(),
                      min: 0,
                      max: 31,
                      activeColor: themeColor,
                      inactiveColor: Colors.grey[850],
                      onChanged: (newVal) {
                        teamProvider.updateActiveTeamMemberIv(
                          slotIndex,
                          statKey,
                          newVal.toInt(),
                        );
                      },
                    ),
                  ),
                ),
                SizedBox(
                  width: 35,
                  child: Text(
                    '$val',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}
