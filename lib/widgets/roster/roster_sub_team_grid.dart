import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../models/roster.dart';
import '../../providers/roster_provider.dart';
import '../../services/poke_api_service.dart';
import '../../screens/pokemon_detail_screen.dart';
import '../../utils/app_colors.dart';
import '../type_badge.dart';
import '../offline_image.dart';
import '../dialogs/roster_dialogs.dart';

class RosterSubTeamGrid extends StatefulWidget {
  final RotatingRoster roster;

  const RosterSubTeamGrid({
    super.key,
    required this.roster,
  });

  @override
  State<RosterSubTeamGrid> createState() => _RosterSubTeamGridState();
}

class _RosterSubTeamGridState extends State<RosterSubTeamGrid> {
  int? _draggingIndex;
  int? _hoveredIndex;

  String _formatName(String name) {
    return name.replaceAll('-', ' ').split(' ').map((w) {
      if (w.isEmpty) return '';
      return w[0].toUpperCase() + w.substring(1);
    }).join(' ');
  }

  void _showItemSelector(BuildContext context, int slotIndex) async {
    final rosterProvider = context.read<RosterProvider>();
    final api = PokeApiService();
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(child: CircularProgressIndicator(color: AppColors.accent)),
    );

    List<Map<String, dynamic>> items = [];
    try {
      items = await api.fetchItemsList();
    } catch (e) {
      debugPrint('Error loading items list: $e');
    } finally {
      if (context.mounted) Navigator.pop(context);
    }

    if (!context.mounted) return;

    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to load items')),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        String searchQuery = '';
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filtered = items.where((i) {
              final name = i['name'] as String? ?? '';
              return name.toLowerCase().contains(searchQuery.toLowerCase());
            }).toList();

            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Text(
                    'Select Held Item',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: TextField(
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        hintText: 'Search items...',
                        hintStyle: TextStyle(color: Colors.grey),
                        border: InputBorder.none,
                      ),
                      onChanged: (val) {
                        setModalState(() {
                          searchQuery = val;
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    title: const Text('None / Remove Item', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                    leading: const Icon(Icons.clear, color: Colors.redAccent),
                    onTap: () {
                      rosterProvider.updateSubTeamSlotHeldItem(slotIndex, null);
                      Navigator.pop(ctx);
                    },
                  ),
                  const Divider(color: Colors.white12),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        final itemName = item['name'] as String;
                        return ListTile(
                          leading: Image.network(
                            'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/$itemName.png',
                            width: 32,
                            height: 32,
                            errorBuilder: (c, e, s) => const Icon(Icons.backpack, color: Colors.grey),
                          ),
                          title: Text(_formatName(itemName), style: const TextStyle(color: Colors.white)),
                          onTap: () {
                            rosterProvider.updateSubTeamSlotHeldItem(slotIndex, itemName);
                            Navigator.pop(ctx);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showRosterMemberSelectorForSlot(BuildContext context, int slotIndex, RotatingRoster roster) {
    final rosterProvider = context.read<RosterProvider>();
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Assign to Slot',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: roster.members.isEmpty
                    ? const Center(
                        child: Text(
                          'No members in Roster Pool yet.\nAdd Pokémon from database below.',
                          style: TextStyle(color: Colors.grey),
                          textAlign: TextAlign.center,
                        ),
                      )
                    : ListView.builder(
                        itemCount: roster.members.length,
                        itemBuilder: (context, index) {
                          final member = roster.members[index];
                          final mon = member.pokemon;
                          
                          // Check if already deployed in active team
                          final isDeployed = roster.activeTeam?.slots.any((s) => s.rosterMemberId == member.id) ?? false;

                          return ListTile(
                            leading: OfflineImage(
                              pokemonId: mon.id,
                              width: 40,
                              height: 40,
                            ),
                            title: Text(mon.displayName, style: const TextStyle(color: Colors.white)),
                            subtitle: Text(_formatName(member.selectedAbility), style: const TextStyle(color: Colors.grey)),
                            trailing: isDeployed 
                                ? const Text('Deployed', style: TextStyle(color: AppColors.accent, fontSize: 11, fontWeight: FontWeight.bold))
                                : const Text('Select', style: TextStyle(color: Colors.grey, fontSize: 11)),
                            onTap: () {
                              rosterProvider.setSubTeamSlot(slotIndex, member.id);
                              Navigator.pop(ctx);
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final rosterProvider = context.watch<RosterProvider>();
    final activeTeam = widget.roster.activeTeam;

    if (activeTeam == null) {
      return Container(
        height: 100,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Center(
          child: Text('No active team found in this roster', style: TextStyle(color: Colors.grey)),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const crossAxisCount = 3;
        const spacing = 10.0;
        final itemWidth = (constraints.maxWidth - spacing * (crossAxisCount - 1)) / crossAxisCount;
        final itemHeight = itemWidth * 1.68;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
            childAspectRatio: itemWidth / itemHeight,
          ),
          itemCount: 6,
          itemBuilder: (context, index) {
            int visualIndex = index;
            if (_draggingIndex != null && _hoveredIndex != null) {
              if (index == _draggingIndex) {
                visualIndex = _hoveredIndex!;
              } else if (index == _hoveredIndex) {
                visualIndex = _draggingIndex!;
              }
            }
            final slot = activeTeam.slots[visualIndex];
            final RosterMember? member = slot.rosterMemberId != null
                ? widget.roster.members.where((m) => m.id == slot.rosterMemberId).firstOrNull
                : null;
            
            Widget slotWidget;

            if (member == null) {
              slotWidget = GestureDetector(
                key: const ValueKey('empty'),
                onTap: () => _showRosterMemberSelectorForSlot(context, index, widget.roster),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.grey[700]!.withValues(alpha: 0.5),
                      width: 2,
                      strokeAlign: BorderSide.strokeAlignInside,
                    ),
                    color: AppColors.drawerBackground,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.grey[800]!.withValues(alpha: 0.5),
                        ),
                        child: const Icon(
                          Icons.add_rounded,
                          color: Colors.grey,
                          size: 24,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Empty Slot',
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            } else {
              final mon = member.pokemon;
              final typeColor = TypeColors.getColor(mon.primaryType);
              final heldItemName = slot.heldItem;

              slotWidget = GestureDetector(
                key: ValueKey(mon.id),
                onTap: () {
                  Navigator.push(
                    context,
                    CupertinoPageRoute(
                      builder: (_) => PokemonDetailScreen(initialPokemonId: mon.id),
                    ),
                  );
                },
                onDoubleTap: () {
                  HapticFeedback.mediumImpact();
                  RosterDialogs.showRemoveConfirmation(
                    context,
                    mon,
                    title: 'Remove ${mon.displayName}?',
                    content: 'Are you sure you want to remove ${mon.displayName} from this sub-team slot?',
                    onConfirm: () => rosterProvider.removeMemberFromSubTeam(index),
                  );
                },
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppColors.surface,
                        Color.lerp(AppColors.surface, typeColor, 0.25)!,
                      ],
                    ),
                    border: Border.all(
                      color: typeColor.withValues(alpha: 0.3),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: typeColor.withValues(alpha: 0.15),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -10,
                        bottom: -10,
                        child: Icon(
                          Icons.catching_pokemon,
                          size: 60,
                          color: Colors.white.withValues(alpha: 0.03),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: OfflineImage(
                                pokemonId: mon.id,
                                fit: BoxFit.contain,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              mon.displayName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: mon.types.map((t) {
                                final color = TypeColors.getColor(t);
                                return Container(
                                  width: 48,
                                  margin: const EdgeInsets.symmetric(horizontal: 2),
                                  padding: const EdgeInsets.symmetric(vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: color.withValues(alpha: 0.3),
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Text(
                                    t.toUpperCase(),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: color.withValues(alpha: 0.95),
                                      fontSize: 7.5,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _formatName(member.selectedAbility),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 9,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            InkWell(
                              onTap: () => _showItemSelector(context, index),
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.3),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: heldItemName != null ? AppColors.accent.withValues(alpha: 0.3) : Colors.transparent,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (heldItemName != null) ...[
                                      Image.network(
                                        'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/$heldItemName.png',
                                        width: 14,
                                        height: 14,
                                        errorBuilder: (c, e, s) => const Icon(Icons.backpack_rounded, color: AppColors.accent, size: 10),
                                      ),
                                      const SizedBox(width: 2),
                                      Flexible(
                                        child: Text(
                                          _formatName(heldItemName),
                                          style: const TextStyle(
                                            color: AppColors.accent,
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ] else ...[
                                      const Icon(Icons.backpack_rounded, color: Colors.grey, size: 10),
                                      const SizedBox(width: 2),
                                      const Text(
                                        'No Item',
                                        style: TextStyle(
                                          color: Colors.grey,
                                          fontSize: 9,
                                        ),
                                      ),
                                    ]
                                  ],
                                ),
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

            return DragTarget<int>(
              onWillAcceptWithDetails: (details) {
                if (details.data != index) {
                  setState(() {
                    _hoveredIndex = index;
                  });
                  HapticFeedback.lightImpact();
                  return true;
                }
                return false;
              },
              onLeave: (data) {
                if (_hoveredIndex == index) {
                  setState(() {
                    _hoveredIndex = null;
                  });
                }
              },
              onAcceptWithDetails: (details) {
                rosterProvider.swapSubTeamSlots(details.data, index);
                HapticFeedback.mediumImpact();
                setState(() {
                  _draggingIndex = null;
                  _hoveredIndex = null;
                });
              },
              builder: (context, candidateData, rejectedData) {
                final animatedSlotWidget = AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  layoutBuilder: (Widget? currentChild, List<Widget> previousChildren) {
                    return Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        ...previousChildren,
                        if (currentChild != null) currentChild,
                      ],
                    );
                  },
                  transitionBuilder: (Widget child, Animation<double> animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 0.92, end: 1.0).animate(
                          CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
                        ),
                        child: child,
                      ),
                    );
                  },
                  child: slotWidget,
                );

                return LongPressDraggable<int>(
                  data: index,
                  onDragStarted: () {
                    setState(() {
                      _draggingIndex = index;
                    });
                    HapticFeedback.lightImpact();
                  },
                  onDragEnd: (details) {
                    setState(() {
                      _draggingIndex = null;
                      _hoveredIndex = null;
                    });
                  },
                  onDraggableCanceled: (velocity, offset) {
                    setState(() {
                      _draggingIndex = null;
                      _hoveredIndex = null;
                    });
                  },
                  feedback: Material(
                    color: Colors.transparent,
                    child: SizedBox(
                      width: itemWidth,
                      height: itemHeight,
                      child: Opacity(
                        opacity: 0.8,
                        child: animatedSlotWidget,
                      ),
                    ),
                  ),
                  childWhenDragging: Opacity(
                    opacity: 0.3,
                    child: animatedSlotWidget,
                  ),
                  child: animatedSlotWidget,
                );
              },
            );
          },
        );
      },
    );
  }
}
