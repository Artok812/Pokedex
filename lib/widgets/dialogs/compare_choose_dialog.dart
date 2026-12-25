import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../models/pokemon.dart';
import '../../services/backup_service.dart';
import '../../utils/app_colors.dart';
import '../offline_image.dart';

class CompareChooseDialog extends StatefulWidget {
  final SyncItem item;

  const CompareChooseDialog({super.key, required this.item});

  @override
  State<CompareChooseDialog> createState() => _CompareChooseDialogState();
}

class _CompareChooseDialogState extends State<CompareChooseDialog> {
  Map<String, dynamic> _localData = {};
  Map<String, dynamic> _remoteData = {};
  String? _parseError;

  @override
  void initState() {
    super.initState();
    try {
      _localData =
          jsonDecode(widget.item.localVal ?? '{}') as Map<String, dynamic>;
      _remoteData =
          jsonDecode(widget.item.remoteVal ?? '{}') as Map<String, dynamic>;
    } catch (e) {
      _parseError = e.toString();
    }
  }

  bool _deepEquals(dynamic a, dynamic b) {
    if (identical(a, b)) return true;
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final key in a.keys) {
        if (!b.containsKey(key)) return false;
        if (!_deepEquals(a[key], b[key])) return false;
      }
      return true;
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (int i = 0; i < a.length; i++) {
        if (!_deepEquals(a[i], b[i])) return false;
      }
      return true;
    }
    return a == b;
  }

  List<Widget> _buildUnhandleJsonDiffs(
    Map<String, dynamic> target,
    Map<String, dynamic> compare,
    Set<String> handledKeys,
  ) {
    final List<Widget> list = [];
    final diffKeys = <String>[];

    final ignoredKeys = {
      'custom_image_base64',
      'custom_image_filename',
      'additional_images_backup',
    };

    for (final key in target.keys) {
      if (handledKeys.contains(key) || ignoredKeys.contains(key)) continue;
      final targetVal = target[key];
      final compareVal = compare[key];
      if (!_deepEquals(targetVal, compareVal)) {
        diffKeys.add(key);
      }
    }

    for (final key in compare.keys) {
      if (handledKeys.contains(key) || ignoredKeys.contains(key)) continue;
      if (!target.containsKey(key)) {
        diffKeys.add(key);
      }
    }

    diffKeys.sort();

    if (diffKeys.isNotEmpty) {
      list.add(const SizedBox(height: 12));
      list.add(
        const Text(
          'Additional Changes:',
          style: TextStyle(
            color: Colors.white54,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
      list.add(const SizedBox(height: 6));

      for (final key in diffKeys) {
        final targetVal = target[key];

        final formattedKey = key
            .replaceAll('_', ' ')
            .split(' ')
            .map((word) {
              if (word.isEmpty) return '';
              return word[0].toUpperCase() + word.substring(1);
            })
            .join(' ');

        if (targetVal == null) {
          list.add(_buildDiffText(formattedKey, 'None (Deleted)', true));
        } else if (targetVal is String ||
            targetVal is num ||
            targetVal is bool) {
          list.add(_buildDiffText(formattedKey, targetVal.toString(), true));
        } else if (targetVal is List &&
            targetVal.every((e) => e is String || e is num || e is bool)) {
          list.add(_buildDiffText(formattedKey, targetVal.join(', '), true));
        } else {
          final valStr = const JsonEncoder.withIndent('  ').convert(targetVal);
          list.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$formattedKey:',
                    style: const TextStyle(
                      color: Colors.amber,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.05),
                      ),
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Text(
                        valStr,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
      }
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    if (_parseError != null) {
      return AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: const Text('Parse Error', style: TextStyle(color: Colors.white)),
        content: Text(
          'Failed to parse item values: $_parseError',
          style: const TextStyle(color: Colors.redAccent),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, null),
            child: const Text('Close', style: TextStyle(color: Colors.grey)),
          ),
        ],
      );
    }

    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isMobile = screenWidth < 600;

    Widget appColumn = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'APP VERSION',
            style: TextStyle(
              color: Color(0xFF2979FF),
              fontWeight: FontWeight.bold,
              fontSize: 11,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 12),
          _buildDetailedDiff(_localData, _remoteData),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2979FF),
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text(
                'Keep App',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );

    Widget backupColumn = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'BACKUP VERSION',
            style: TextStyle(
              color: Color(0xFFFF9100),
              fontWeight: FontWeight.bold,
              fontSize: 11,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 12),
          _buildDetailedDiff(_remoteData, _localData),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF9100),
              ),
              onPressed: () => Navigator.pop(context, false),
              child: const Text(
                'Keep Backup',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );

    Widget dialogBody;
    if (isMobile) {
      dialogBody = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [appColumn, const SizedBox(height: 16), backupColumn],
      );
    } else {
      dialogBody = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: appColumn),
          const SizedBox(width: 12),
          Expanded(child: backupColumn),
        ],
      );
    }

    return AlertDialog(
      backgroundColor: const Color(0xFF1E1E2E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Compare & Choose Version',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.item.name.replaceAll('-', ' ').toUpperCase(),
            style: const TextStyle(
              color: AppColors.accent,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: screenWidth * 0.95,
        height: MediaQuery.of(context).size.height * (isMobile ? 0.75 : 0.6),
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: dialogBody,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, null),
          child: const Text(
            'Close / Keep Both (No Change)',
            style: TextStyle(color: Colors.grey),
          ),
        ),
      ],
    );
  }

  Widget _buildFakemonImage(String path) {
    if (path.isEmpty) {
      return const Icon(
        Icons.image_not_supported_rounded,
        size: 40,
        color: Colors.white24,
      );
    }
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return CachedNetworkImage(
        imageUrl: path,
        width: 70,
        height: 70,
        fit: BoxFit.contain,
        placeholder:
            (_, __) => const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
        errorWidget:
            (_, __, ___) => const Icon(
              Icons.image_not_supported_rounded,
              size: 40,
              color: Colors.white24,
            ),
      );
    } else {
      final file = File(path);
      if (file.existsSync()) {
        return Image.file(
          file,
          width: 70,
          height: 70,
          fit: BoxFit.contain,
          errorBuilder:
              (_, __, ___) => const Icon(
                Icons.image_not_supported_rounded,
                size: 40,
                color: Colors.white24,
              ),
        );
      }
    }
    return const Icon(
      Icons.image_not_supported_rounded,
      size: 40,
      color: Colors.white24,
    );
  }

  Widget _buildDetailedDiff(
    Map<String, dynamic> target,
    Map<String, dynamic> compare,
  ) {
    if (widget.item.category == 'teams') {
      final String name = target['name'] ?? 'Unnamed Team';
      final List members = target['members'] as List? ?? [];
      final List compareMembers = compare['members'] as List? ?? [];

      final List<Widget> memberDiffs = [];
      for (int idx = 0; idx < 6; idx++) {
        final targetMember = idx < members.length ? members[idx] : null;
        final compareMember =
            idx < compareMembers.length ? compareMembers[idx] : null;

        bool isSlotDifferent = false;
        bool isPIdDifferent = false;
        bool isAbilityDifferent = false;
        bool isItemDifferent = false;
        bool isNatureDifferent = false;
        bool isMovesDifferent = false;
        bool isEvsDifferent = false;
        bool isIvsDifferent = false;

        if (targetMember == null && compareMember == null) {
          isSlotDifferent = false;
        } else if (targetMember == null || compareMember == null) {
          isSlotDifferent = true;
        } else {
          final targetP = targetMember['pokemon'];
          final compareP = compareMember['pokemon'];
          final targetPId = targetP?['id'];
          final comparePId = compareP?['id'];
          final targetAbility = targetMember['selectedAbility'];
          final compareAbility = compareMember['selectedAbility'];
          final targetItem = targetMember['heldItem'];
          final compareItem = compareMember['heldItem'];
          final targetNature = targetMember['selectedNature'];
          final compareNature = compareMember['selectedNature'];

          isPIdDifferent = targetPId != comparePId;
          isAbilityDifferent = targetAbility != compareAbility;
          isItemDifferent = targetItem != compareItem;
          isNatureDifferent = targetNature != compareNature;

          // Moves check
          final List targetMoves = targetMember['selectedMoves'] as List? ?? [];
          final List compareMoves =
              compareMember['selectedMoves'] as List? ?? [];
          if (targetMoves.length != compareMoves.length) {
            isMovesDifferent = true;
          } else {
            for (int i = 0; i < targetMoves.length; i++) {
              if (targetMoves[i]?.toString() != compareMoves[i]?.toString()) {
                isMovesDifferent = true;
                break;
              }
            }
          }

          // EVs check
          final Map targetEvs = targetMember['evs'] as Map? ?? {};
          final Map compareEvs = compareMember['evs'] as Map? ?? {};
          for (final k in targetEvs.keys) {
            if (targetEvs[k] != compareEvs[k]) {
              isEvsDifferent = true;
              break;
            }
          }

          // IVs check
          final Map targetIvs = targetMember['ivs'] as Map? ?? {};
          final Map compareIvs = compareMember['ivs'] as Map? ?? {};
          for (final k in targetIvs.keys) {
            if (targetIvs[k] != compareIvs[k]) {
              isIvsDifferent = true;
              break;
            }
          }

          if (isPIdDifferent ||
              isAbilityDifferent ||
              isItemDifferent ||
              isNatureDifferent ||
              isMovesDifferent ||
              isEvsDifferent ||
              isIvsDifferent) {
            isSlotDifferent = true;
          }
        }

        if (isSlotDifferent) {
          if (targetMember == null) {
            memberDiffs.add(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  'Slot ${idx + 1}: Empty Slot (Removed)',
                  style: const TextStyle(color: Colors.white24, fontSize: 12),
                ),
              ),
            );
          } else if (compareMember == null) {
            final pName = targetMember['pokemon']?['name'] ?? 'Unknown';
            final pId = targetMember['pokemon']?['id'] as int?;
            final ability = targetMember['selectedAbility'] ?? 'None';
            final heldItem = targetMember['heldItem'] ?? 'None';
            final nature = targetMember['selectedNature'] ?? 'Hardy';
            final List targetMoves =
                targetMember['selectedMoves'] as List? ?? [];
            final List<String> activeMoves =
                targetMoves.whereType<String>().toList();

            memberDiffs.add(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    if (pId != null)
                      OfflineImage(pokemonId: pId, width: 24, height: 24),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Slot ${idx + 1}: ${formatPokemonName(pName)} (Added)',
                            style: const TextStyle(
                              color: Colors.amber,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Ability: $ability | Item: $heldItem | Nature: $nature',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 9,
                            ),
                          ),
                          if (activeMoves.isNotEmpty)
                            Text(
                              'Moves: ${activeMoves.map((m) => m.replaceAll('-', ' ')).join(', ')}',
                              style: const TextStyle(
                                color: Colors.white30,
                                fontSize: 9,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          } else {
            final pName = targetMember['pokemon']?['name'] ?? 'Unknown';
            final pId = targetMember['pokemon']?['id'] as int?;
            final ability = targetMember['selectedAbility'] ?? 'None';
            final heldItem = targetMember['heldItem'] ?? 'None';
            final nature = targetMember['selectedNature'] ?? 'Hardy';

            // Build Ability widget
            final abilityWidget = Text.rich(
              TextSpan(
                children: [
                  const TextSpan(
                    text: 'Ability: ',
                    style: TextStyle(color: Colors.white30, fontSize: 9),
                  ),
                  TextSpan(
                    text: isAbilityDifferent ? '$ability (Modified)' : ability,
                    style: TextStyle(
                      color: isAbilityDifferent ? Colors.amber : Colors.white70,
                      fontWeight:
                          isAbilityDifferent
                              ? FontWeight.bold
                              : FontWeight.normal,
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            );

            // Build Item widget
            final itemWidget = Text.rich(
              TextSpan(
                children: [
                  const TextSpan(
                    text: 'Item: ',
                    style: TextStyle(color: Colors.white30, fontSize: 9),
                  ),
                  TextSpan(
                    text: isItemDifferent ? '$heldItem (Modified)' : heldItem,
                    style: TextStyle(
                      color: isItemDifferent ? Colors.amber : Colors.white70,
                      fontWeight:
                          isItemDifferent ? FontWeight.bold : FontWeight.normal,
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            );

            // Build Nature widget
            final natureWidget = Text.rich(
              TextSpan(
                children: [
                  const TextSpan(
                    text: 'Nature: ',
                    style: TextStyle(color: Colors.white30, fontSize: 9),
                  ),
                  TextSpan(
                    text: isNatureDifferent ? '$nature (Modified)' : nature,
                    style: TextStyle(
                      color: isNatureDifferent ? Colors.amber : Colors.white70,
                      fontWeight:
                          isNatureDifferent
                              ? FontWeight.bold
                              : FontWeight.normal,
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            );

            // Build Moves widget
            final List targetMoves =
                targetMember['selectedMoves'] as List? ?? [];
            final List compareMoves =
                compareMember['selectedMoves'] as List? ?? [];
            List<InlineSpan> moveSpans = [];
            for (int mIdx = 0; mIdx < 4; mIdx++) {
              final tMove =
                  mIdx < targetMoves.length
                      ? targetMoves[mIdx]?.toString()
                      : null;
              final cMove =
                  mIdx < compareMoves.length
                      ? compareMoves[mIdx]?.toString()
                      : null;
              final tMoveClean =
                  tMove != null ? tMove.replaceAll('-', ' ') : 'None';
              final bool isMoveDiff = tMove != cMove;
              if (tMove != null || isMoveDiff) {
                moveSpans.add(
                  TextSpan(
                    text:
                        isMoveDiff
                            ? '$tMoveClean (Modified)  '
                            : '$tMoveClean  ',
                    style: TextStyle(
                      color: isMoveDiff ? Colors.amber : Colors.white54,
                      fontWeight:
                          isMoveDiff ? FontWeight.bold : FontWeight.normal,
                      fontSize: 9,
                    ),
                  ),
                );
              }
            }

            // Build EVs widget
            final Map targetEvs = targetMember['evs'] as Map? ?? {};
            final Map compareEvs = compareMember['evs'] as Map? ?? {};
            final statKeys = [
              'hp',
              'attack',
              'defense',
              'special-attack',
              'special-defense',
              'speed',
            ];
            final statLabels = {
              'hp': 'HP',
              'attack': 'Atk',
              'defense': 'Def',
              'special-attack': 'SpA',
              'special-defense': 'SpD',
              'speed': 'Spe',
            };
            List<InlineSpan> evSpans = [];
            for (final k in statKeys) {
              final tVal = targetEvs[k] ?? 0;
              final cVal = compareEvs[k] ?? 0;
              final bool isEvDiff = tVal != cVal;
              evSpans.add(
                TextSpan(
                  text:
                      isEvDiff
                          ? '${statLabels[k]}: $tVal (Mod)  '
                          : '${statLabels[k]}: $tVal  ',
                  style: TextStyle(
                    color: isEvDiff ? Colors.amber : Colors.white30,
                    fontWeight: isEvDiff ? FontWeight.bold : FontWeight.normal,
                    fontSize: 9,
                  ),
                ),
              );
            }

            // Build IVs widget
            final Map targetIvs = targetMember['ivs'] as Map? ?? {};
            final Map compareIvs = compareMember['ivs'] as Map? ?? {};
            List<InlineSpan> ivSpans = [];
            for (final k in statKeys) {
              final tVal = targetIvs[k] ?? 31;
              final cVal = compareIvs[k] ?? 31;
              final bool isIvDiff = tVal != cVal;
              ivSpans.add(
                TextSpan(
                  text:
                      isIvDiff
                          ? '${statLabels[k]}: $tVal (Mod)  '
                          : '${statLabels[k]}: $tVal  ',
                  style: TextStyle(
                    color: isIvDiff ? Colors.amber : Colors.white30,
                    fontWeight: isIvDiff ? FontWeight.bold : FontWeight.normal,
                    fontSize: 9,
                  ),
                ),
              );
            }

            memberDiffs.add(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (pId != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: OfflineImage(
                          pokemonId: pId,
                          width: 24,
                          height: 24,
                        ),
                      ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Slot ${idx + 1}: ${formatPokemonName(pName)}${isPIdDifferent ? " (Changed)" : ""}',
                            style: TextStyle(
                              color:
                                  isPIdDifferent ? Colors.amber : Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Wrap(
                            spacing: 12,
                            runSpacing: 2,
                            children: [abilityWidget, itemWidget, natureWidget],
                          ),
                          if (moveSpans.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text.rich(
                              TextSpan(
                                children: [
                                  const TextSpan(
                                    text: 'Moves: ',
                                    style: TextStyle(
                                      color: Colors.white30,
                                      fontSize: 9,
                                    ),
                                  ),
                                  ...moveSpans,
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 2),
                          Text.rich(
                            TextSpan(
                              children: [
                                const TextSpan(
                                  text: 'EVs: ',
                                  style: TextStyle(
                                    color: Colors.white30,
                                    fontSize: 9,
                                  ),
                                ),
                                ...evSpans,
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text.rich(
                            TextSpan(
                              children: [
                                const TextSpan(
                                  text: 'IVs: ',
                                  style: TextStyle(
                                    color: Colors.white30,
                                    fontSize: 9,
                                  ),
                                ),
                                ...ivSpans,
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
        }
      }

      final List<Widget> children = [];
      if (target['name'] != compare['name']) {
        children.add(_buildDiffText('Team Name', name, true));
      }
      if (memberDiffs.isNotEmpty) {
        children.add(const SizedBox(height: 12));
        children.add(
          const Text(
            'Different Members:',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
        children.add(const SizedBox(height: 6));
        children.addAll(memberDiffs);
      }
      children.addAll(
        _buildUnhandleJsonDiffs(target, compare, {'name', 'members'}),
      );
      if (children.isEmpty) {
        children.add(
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No differences in this section.',
              style: TextStyle(color: Colors.white30, fontSize: 12),
            ),
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      );
    }

    if (widget.item.category == 'rosters') {
      final String name = target['name'] ?? 'Unnamed Roster';
      final List members = target['members'] as List? ?? [];
      final List compareMembers = compare['members'] as List? ?? [];
      final List subTeams = target['teams'] as List? ?? [];
      final List compareSubTeams = compare['teams'] as List? ?? [];

      // Compare pool members
      final List<Widget> poolDiffs = [];
      for (final m in members) {
        final mId = m['id'];
        final pName = m['pokemon']?['name'] ?? 'Unknown';
        final pId = m['pokemon']?['id'] as int?;
        final ability = m['selectedAbility'] ?? 'None';

        final compM = compareMembers.firstWhere(
          (cm) => cm['id'] == mId,
          orElse: () => null,
        );
        if (compM == null) {
          poolDiffs.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  if (pId != null)
                    OfflineImage(pokemonId: pId, width: 20, height: 20),
                  const SizedBox(width: 6),
                  Text(
                    '[ADDED] ${formatPokemonName(pName)}',
                    style: const TextStyle(
                      color: Colors.amber,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          );
        } else {
          final bool abilityDiff =
              m['selectedAbility'] != compM['selectedAbility'];

          final Map targetPok = m['pokemon'] as Map? ?? {};
          final Map comparePok = compM['pokemon'] as Map? ?? {};

          bool pokeDiff = false;
          List<String> pokeChanges = [];
          if (targetPok['name'] != comparePok['name']) {
            pokeDiff = true;
            pokeChanges.add('Name');
          }
          if (targetPok['height'] != comparePok['height']) {
            pokeDiff = true;
            pokeChanges.add('Height');
          }
          if (targetPok['weight'] != comparePok['weight']) {
            pokeDiff = true;
            pokeChanges.add('Weight');
          }

          // Stats check
          final targetStats = targetPok['stats'] as List? ?? [];
          final compareStats = comparePok['stats'] as List? ?? [];
          bool statsDiff = false;
          if (targetStats.length != compareStats.length) {
            statsDiff = true;
          } else {
            for (int i = 0; i < targetStats.length; i++) {
              if (targetStats[i]?['base_stat'] !=
                  compareStats[i]?['base_stat']) {
                statsDiff = true;
                break;
              }
            }
          }
          if (statsDiff) {
            pokeDiff = true;
            pokeChanges.add('Stats');
          }

          // Custom relation check
          if (targetPok['customRelationType'] !=
                  comparePok['customRelationType'] ||
              targetPok['customRelationTarget'] !=
                  comparePok['customRelationTarget'] ||
              targetPok['customRelationMethod'] !=
                  comparePok['customRelationMethod']) {
            pokeDiff = true;
            pokeChanges.add('Evolution/Relation');
          }
          if (targetPok['customDescription'] !=
              comparePok['customDescription']) {
            pokeDiff = true;
            pokeChanges.add('Description');
          }

          if (abilityDiff || pokeDiff) {
            final List<String> changeDetails = [];
            if (abilityDiff) {
              changeDetails.add('Ability: $ability (Modified)');
            } else {
              changeDetails.add('Ability: $ability');
            }
            if (pokeChanges.isNotEmpty) {
              changeDetails.add('Pokemon changes: ${pokeChanges.join(", ")}');
            }
            poolDiffs.add(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    if (pId != null)
                      OfflineImage(pokemonId: pId, width: 20, height: 20),
                    const SizedBox(width: 6),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '[CHANGED] ${formatPokemonName(pName)}',
                          style: const TextStyle(
                            color: Colors.amber,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          changeDetails.join(' | '),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }
        }
      }

      // Compare sub-teams
      final List<Widget> subTeamDiffs = [];
      for (final t in subTeams) {
        final tId = t['id'];
        final tName = t['name'] ?? 'Unnamed Team';

        final compT = compareSubTeams.firstWhere(
          (ct) => ct['id'] == tId,
          orElse: () => null,
        );
        if (compT == null) {
          subTeamDiffs.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                '[ADDED] $tName',
                style: const TextStyle(
                  color: Colors.amber,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          );
        } else {
          final bool nameDiff = t['name'] != compT['name'];
          final List tSlots = t['slots'] as List? ?? [];
          final List compSlots = compT['slots'] as List? ?? [];

          List<Widget> slotChangesWidgets = [];

          for (int i = 0; i < 6; i++) {
            final s1 = i < tSlots.length ? tSlots[i] : null;
            final s2 = i < compSlots.length ? compSlots[i] : null;

            final s1MemberId = s1?['rosterMemberId'];
            final s2MemberId = s2?['rosterMemberId'];
            final s1Item = s1?['heldItem'];
            final s2Item = s2?['heldItem'];

            if (s1MemberId != s2MemberId || s1Item != s2Item) {
              String s1Name = 'Empty';
              if (s1MemberId != null) {
                final m = members.firstWhere(
                  (m) => m['id'] == s1MemberId,
                  orElse: () => null,
                );
                if (m != null) {
                  s1Name = formatPokemonName(
                    m['pokemon']?['name'] ?? 'Unknown',
                  );
                }
              }

              String details = '';
              if (s1MemberId != s2MemberId) {
                details += 'Member: $s1Name (Changed)';
              } else {
                details += 'Member: $s1Name';
              }

              if (s1Item != s2Item) {
                details += ' | Item: ${s1Item ?? "None"} (Changed)';
              } else if (s1Item != null) {
                details += ' | Item: $s1Item';
              }

              slotChangesWidgets.add(
                Padding(
                  padding: const EdgeInsets.only(left: 12, top: 2),
                  child: Text(
                    'Slot ${i + 1}: $details',
                    style: const TextStyle(color: Colors.amber, fontSize: 9),
                  ),
                ),
              );
            }
          }

          if (nameDiff || slotChangesWidgets.isNotEmpty) {
            subTeamDiffs.add(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '[CHANGED] $tName',
                      style: const TextStyle(
                        color: Colors.amber,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    ...slotChangesWidgets,
                  ],
                ),
              ),
            );
          }
        }
      }

      final List<Widget> children = [];
      if (target['name'] != compare['name']) {
        children.add(_buildDiffText('Roster Name', name, true));
      }
      if (poolDiffs.isNotEmpty) {
        children.add(const SizedBox(height: 12));
        children.add(
          const Text(
            'Pool Changes:',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
        children.add(const SizedBox(height: 6));
        children.addAll(poolDiffs);
      }
      if (subTeamDiffs.isNotEmpty) {
        children.add(const SizedBox(height: 12));
        children.add(
          const Text(
            'Sub-Team Changes:',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
        children.add(const SizedBox(height: 6));
        children.addAll(subTeamDiffs);
      }
      children.addAll(
        _buildUnhandleJsonDiffs(target, compare, {'name', 'members', 'teams'}),
      );
      if (children.isEmpty) {
        children.add(
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No differences in this section.',
              style: TextStyle(color: Colors.white30, fontSize: 12),
            ),
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      );
    }

    if (widget.item.category == 'regional_dexes') {
      final String name = target['name'] ?? 'Unnamed Regional Dex';
      final List ids = target['pokemonIds'] as List? ?? [];
      final List compareIds = compare['pokemonIds'] as List? ?? [];
      final List<Widget> children = [];

      if (target['name'] != compare['name']) {
        children.add(_buildDiffText('Dex Name', name, true));
      }
      if ((target['notes'] ?? '') != (compare['notes'] ?? '')) {
        final notesStr = (target['notes'] ?? '').toString();
        children.add(
          _buildDiffText(
            'Notes',
            notesStr.isEmpty ? '(Empty)' : notesStr,
            true,
          ),
        );
      }
      if ((target['tagOverrides']?.toString() ?? '') !=
          (compare['tagOverrides']?.toString() ?? '')) {
        final overrides = target['tagOverrides'] as Map? ?? {};
        children.add(
          _buildDiffText(
            'Tag Overrides',
            '${overrides.length} edited entries',
            true,
          ),
        );
      }
      if (ids.length != compareIds.length ||
          ids.toString() != compareIds.toString()) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Entries: ${ids.length} Pokémon',
              style: const TextStyle(
                color: Colors.amber,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
        children.add(const SizedBox(height: 6));
        children.add(
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children:
                ids.take(12).map((rawId) {
                  final pId =
                      rawId is int ? rawId : int.tryParse(rawId.toString());
                  if (pId == null) return const SizedBox.shrink();
                  return OfflineImage(pokemonId: pId, width: 24, height: 24);
                }).toList(),
          ),
        );
      }
      children.addAll(
        _buildUnhandleJsonDiffs(target, compare, {
          'name',
          'pokemonIds',
          'notes',
          'tagOverrides',
        }),
      );
      if (children.isEmpty) {
        children.add(
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No differences in this section.',
              style: TextStyle(color: Colors.white30, fontSize: 12),
            ),
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      );
    }

    if (widget.item.category == 'fakemon') {
      final String name = target['name'] ?? 'Unnamed Fakemon';
      final int height = target['height'] as int? ?? 0;
      final int weight = target['weight'] as int? ?? 0;

      // Extract artwork
      final sprites = target['sprites'] as Map<String, dynamic>? ?? {};
      final otherSprites = sprites['other'] as Map<String, dynamic>? ?? {};
      final officialArtwork =
          otherSprites['official-artwork'] as Map<String, dynamic>? ?? {};
      final artworkUrl = officialArtwork['front_default'] as String? ?? '';

      final compareSprites = compare['sprites'] as Map<String, dynamic>? ?? {};
      final compareOtherSprites =
          compareSprites['other'] as Map<String, dynamic>? ?? {};
      final compareOfficialArtwork =
          compareOtherSprites['official-artwork'] as Map<String, dynamic>? ??
          {};
      final compareArtworkUrl =
          compareOfficialArtwork['front_default'] as String? ?? '';

      final String targetFilename =
          artworkUrl.isEmpty
              ? ''
              : Uri.parse(
                artworkUrl,
              ).pathSegments.where((s) => s.isNotEmpty).last;
      final String compareFilename =
          compareArtworkUrl.isEmpty
              ? ''
              : Uri.parse(
                compareArtworkUrl,
              ).pathSegments.where((s) => s.isNotEmpty).last;
      final bool isImageDiff = targetFilename != compareFilename;

      // Extract types
      final List typesList = target['types'] as List? ?? [];
      final List<String> types =
          typesList
              .map((t) => (t['type']?['name']?.toString() ?? '').toLowerCase())
              .toList();

      final List compareTypesList = compare['types'] as List? ?? [];
      final List<String> compareTypes =
          compareTypesList
              .map((t) => (t['type']?['name']?.toString() ?? '').toLowerCase())
              .toList();
      final bool isTypesDiff = types.join(',') != compareTypes.join(',');

      // Extract abilities
      final List abilitiesList = target['abilities'] as List? ?? [];
      final List<String> abilities =
          abilitiesList
              .map((a) => (a['ability']?['name']?.toString() ?? ''))
              .toList();

      final List compareAbilitiesList = compare['abilities'] as List? ?? [];
      final List<String> compareAbilities =
          compareAbilitiesList
              .map((a) => (a['ability']?['name']?.toString() ?? ''))
              .toList();
      final bool isAbilitiesDiff =
          abilities.join(',') != compareAbilities.join(',');

      // Extract stats
      final Map<String, int> stats = {};
      final rawStats = target['stats'] as List? ?? [];
      for (final stat in rawStats) {
        final statName = stat['stat']?['name'] as String?;
        final baseStat = stat['base_stat'] as int?;
        if (statName != null && baseStat != null) {
          stats[statName] = baseStat;
        }
      }

      final Map<String, int> compareStats = {};
      final compareRawStats = compare['stats'] as List? ?? [];
      for (final stat in compareRawStats) {
        final statName = stat['stat']?['name'] as String?;
        final baseStat = stat['base_stat'] as int?;
        if (statName != null && baseStat != null) {
          compareStats[statName] = baseStat;
        }
      }

      // Extract moves
      final List movesList = target['moves'] as List? ?? [];
      final List<String> moves =
          movesList.map((m) => (m['move']?['name']?.toString() ?? '')).toList();

      final List compareMovesList = compare['moves'] as List? ?? [];
      final List<String> compareMoves =
          compareMovesList
              .map((m) => (m['move']?['name']?.toString() ?? ''))
              .toList();
      final bool isMovesDiff =
          moves.toSet().difference(compareMoves.toSet()).isNotEmpty ||
          compareMoves.toSet().difference(moves.toSet()).isNotEmpty;

      // Description
      final String desc = target['customDescription'] ?? '';
      final String compareDesc = compare['customDescription'] ?? '';
      final bool isDescDiff = desc != compareDesc;

      // Evolution relations
      final String? relType = target['customRelationType'];
      final String? compareRelType = compare['customRelationType'];
      final String? relTarget = target['customRelationTarget'];
      final String? compareRelTarget = compare['customRelationTarget'];
      final String? relMethod = target['customRelationMethod'];
      final String? compareRelMethod = compare['customRelationMethod'];
      final String? variantOf = target['customVariantOf'];
      final String? compareVariantOf = compare['customVariantOf'];
      final String? evolvesFrom = target['customEvolvesFrom'];
      final String? compareEvolvesFrom = compare['customEvolvesFrom'];
      final String? evolvesFromMethod = target['customEvolvesFromMethod'];
      final String? compareEvolvesFromMethod =
          compare['customEvolvesFromMethod'];

      // Additional Images comparison
      final List targetImagesRaw = target['customImages'] as List? ?? [];
      final List<String> targetImages =
          targetImagesRaw.map((item) {
            final str = item.toString();
            if (str.isEmpty) return str;
            final segments =
                Uri.parse(str).pathSegments.where((s) => s.isNotEmpty).toList();
            return segments.isNotEmpty ? segments.last : str;
          }).toList();

      final List compareImagesRaw = compare['customImages'] as List? ?? [];
      final List<String> compareImages =
          compareImagesRaw.map((item) {
            final str = item.toString();
            if (str.isEmpty) return str;
            final segments =
                Uri.parse(str).pathSegments.where((s) => s.isNotEmpty).toList();
            return segments.isNotEmpty ? segments.last : str;
          }).toList();

      final bool isCustomImagesDiff =
          targetImages.join(',') != compareImages.join(',');

      final List<Widget> children = [];

      if (isImageDiff) {
        children.add(
          Center(
            child: Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.amber, width: 2),
              ),
              alignment: Alignment.center,
              child: _buildFakemonImage(artworkUrl),
            ),
          ),
        );
        children.add(const SizedBox(height: 12));
      }

      if (target['name'] != compare['name']) {
        children.add(_buildDiffText('Name', name, true));
      }
      if (isTypesDiff) {
        children.add(
          _buildDiffText('Types', types.join(', ').toUpperCase(), true),
        );
      }
      if (isAbilitiesDiff) {
        children.add(
          _buildDiffText(
            'Abilities',
            abilities.map((a) => a.replaceAll('-', ' ')).join(', '),
            true,
          ),
        );
      }
      if (target['height'] != compare['height']) {
        children.add(
          _buildDiffText(
            'Height',
            '${(height / 10).toStringAsFixed(1)} m',
            true,
          ),
        );
      }
      if (target['weight'] != compare['weight']) {
        children.add(
          _buildDiffText(
            'Weight',
            '${(weight / 10).toStringAsFixed(1)} kg',
            true,
          ),
        );
      }
      if (relType != compareRelType) {
        children.add(_buildDiffText('Relation Type', relType ?? 'None', true));
      }
      if (relTarget != compareRelTarget) {
        children.add(
          _buildDiffText('Relation Target', relTarget ?? 'None', true),
        );
      }
      if (relMethod != compareRelMethod) {
        children.add(
          _buildDiffText('Relation Method', relMethod ?? 'None', true),
        );
      }
      if (variantOf != compareVariantOf) {
        children.add(
          _buildDiffText('Regional Variant Of', variantOf ?? 'None', true),
        );
      }
      if (evolvesFrom != compareEvolvesFrom) {
        children.add(
          _buildDiffText('Evolves From', evolvesFrom ?? 'None', true),
        );
      }
      if (evolvesFromMethod != compareEvolvesFromMethod) {
        children.add(
          _buildDiffText('Evolution Method', evolvesFromMethod ?? 'None', true),
        );
      }

      final String? evolvesTo = target['customEvolvesTo'];
      final String? compareEvolvesTo = compare['customEvolvesTo'];
      final String? evolvesToMethod = target['customEvolvesToMethod'];
      final String? compareEvolvesToMethod = compare['customEvolvesToMethod'];

      if (evolvesTo != compareEvolvesTo) {
        children.add(_buildDiffText('Evolves Into', evolvesTo ?? 'None', true));
      }
      if (evolvesToMethod != compareEvolvesToMethod) {
        children.add(
          _buildDiffText(
            'Evolves Into Method',
            evolvesToMethod ?? 'None',
            true,
          ),
        );
      }

      if (isCustomImagesDiff) {
        final targetText =
            targetImages.isEmpty
                ? '0 images'
                : '${targetImages.length} image(s) (${targetImages.join(", ")})';
        children.add(_buildDiffText('Additional Images', targetText, true));
      }

      // Stats diffs
      final List<Widget> statDiffs = [];
      for (final e in stats.entries) {
        final compareVal = compareStats[e.key];
        if (compareVal != e.value) {
          statDiffs.add(
            _buildDiffText(e.key.toUpperCase(), '${e.value}', true),
          );
        }
      }
      if (statDiffs.isNotEmpty) {
        children.add(const SizedBox(height: 12));
        children.add(
          const Text(
            'Base Stats:',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
        children.add(const SizedBox(height: 6));
        children.addAll(statDiffs);
      }

      if (isDescDiff) {
        children.add(const SizedBox(height: 12));
        children.add(
          const Text(
            'Description:',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11,
              fontStyle: FontStyle.italic,
            ),
          ),
        );
        children.add(const SizedBox(height: 4));
        children.add(
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.amber.withValues(alpha: 0.2)),
            ),
            child: Text(
              desc.isNotEmpty ? desc : 'No description.',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ),
        );
      }

      if (isMovesDiff) {
        final diffMoves =
            moves.where((m) => !compareMoves.contains(m)).toList();
        if (diffMoves.isNotEmpty) {
          children.add(const SizedBox(height: 12));
          children.add(
            Text(
              'Unique Moves (${diffMoves.length}):',
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          );
          children.add(const SizedBox(height: 6));
          children.add(
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children:
                  diffMoves.map((m) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        m.replaceAll('-', ' '),
                        style: const TextStyle(
                          color: Colors.amber,
                          fontSize: 10,
                        ),
                      ),
                    );
                  }).toList(),
            ),
          );
        }
      }

      children.addAll(
        _buildUnhandleJsonDiffs(target, compare, {
          'name',
          'types',
          'abilities',
          'height',
          'weight',
          'customRelationType',
          'customRelationTarget',
          'customRelationMethod',
          'customVariantOf',
          'customEvolvesFrom',
          'customEvolvesFromMethod',
          'customEvolvesTo',
          'customEvolvesToMethod',
          'stats',
          'customDescription',
          'moves',
          'sprites',
          'customImages',
          'custom_image_base64',
          'custom_image_filename',
          'additional_images_backup',
        }),
      );
      if (children.isEmpty) {
        final targetStr = const JsonEncoder.withIndent('  ').convert(target);
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Raw JSON Differences:',
                  style: TextStyle(
                    color: Colors.amber,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Text(
                      targetStr,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      );
    }

    if (widget.item.category == 'moves') {
      final type = target['type']?.toString().toUpperCase() ?? 'NORMAL';
      final dClass = target['damage_class']?.toString() ?? 'special';
      final power = target['power']?.toString() ?? '—';
      final acc = target['accuracy']?.toString() ?? '—';
      final pp = target['pp']?.toString() ?? '10';

      // Extract effect/description
      final List effectEntries = target['effect_entries'] as List? ?? [];
      final String effect =
          effectEntries.isNotEmpty
              ? (effectEntries.first['effect']?.toString() ?? '')
              : '';
      final List compareEffectEntries =
          compare['effect_entries'] as List? ?? [];
      final String compareEffect =
          compareEffectEntries.isNotEmpty
              ? (compareEffectEntries.first['effect']?.toString() ?? '')
              : '';

      final List<Widget> children = [];
      if (target['name'] != compare['name']) {
        children.add(_buildDiffText('Name', target['name'] ?? 'Unnamed', true));
      }
      if (target['type'] != compare['type']) {
        children.add(_buildDiffText('Type', type, true));
      }
      if (target['damage_class'] != compare['damage_class']) {
        children.add(_buildDiffText('Class', dClass, true));
      }
      if (target['power'] != compare['power']) {
        children.add(_buildDiffText('Power', power, true));
      }
      if (target['accuracy'] != compare['accuracy']) {
        children.add(_buildDiffText('Accuracy', acc, true));
      }
      if (target['pp'] != compare['pp']) {
        children.add(_buildDiffText('PP', pp, true));
      }
      if (effect != compareEffect) {
        children.add(const SizedBox(height: 12));
        children.add(
          const Text(
            'Description / Effect:',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
        children.add(const SizedBox(height: 4));
        children.add(
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.amber.withValues(alpha: 0.2)),
            ),
            child: Text(
              effect.isNotEmpty ? effect : 'No description.',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ),
        );
      }

      children.addAll(
        _buildUnhandleJsonDiffs(target, compare, {
          'name',
          'type',
          'damage_class',
          'power',
          'accuracy',
          'pp',
          'effect_entries',
        }),
      );
      if (children.isEmpty) {
        children.add(
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No differences in this section.',
              style: TextStyle(color: Colors.white30, fontSize: 12),
            ),
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      );
    }

    if (widget.item.category == 'abilities') {
      final String desc =
          target['description'] ??
          target['flavor_text'] ??
          (target['effect_entries'] is List &&
                  (target['effect_entries'] as List).isNotEmpty
              ? (target['effect_entries'] as List).first['effect']
                      ?.toString() ??
                  ''
              : '') ??
          'No description.';
      final String compDesc =
          compare['description'] ??
          compare['flavor_text'] ??
          (compare['effect_entries'] is List &&
                  (compare['effect_entries'] as List).isNotEmpty
              ? (compare['effect_entries'] as List).first['effect']
                      ?.toString() ??
                  ''
              : '') ??
          'No description.';

      final List<Widget> children = [];
      if (target['name'] != compare['name']) {
        children.add(_buildDiffText('Name', target['name'] ?? 'Unnamed', true));
      }
      if (desc != compDesc) {
        children.add(const SizedBox(height: 12));
        children.add(
          const Text(
            'Description:',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
        children.add(const SizedBox(height: 4));
        children.add(
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.amber.withValues(alpha: 0.2)),
            ),
            child: Text(
              desc,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ),
        );
      }

      children.addAll(
        _buildUnhandleJsonDiffs(target, compare, {
          'name',
          'description',
          'flavor_text',
          'effect_entries',
        }),
      );
      if (children.isEmpty) {
        children.add(
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No differences in this section.',
              style: TextStyle(color: Colors.white30, fontSize: 12),
            ),
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      );
    }

    final List<Widget> fallbackChildren = _buildUnhandleJsonDiffs(
      target,
      compare,
      {},
    );
    if (fallbackChildren.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: fallbackChildren,
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildDiffText(String label, String value, bool isDifferent) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '$label: ',
            style: const TextStyle(color: Colors.white30, fontSize: 11),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color:
                    isDifferent
                        ? Colors.amber.withValues(alpha: 0.1)
                        : Colors.transparent,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                value,
                textAlign: TextAlign.end,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isDifferent ? Colors.amber : Colors.white70,
                  fontSize: 11,
                  fontWeight: isDifferent ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
