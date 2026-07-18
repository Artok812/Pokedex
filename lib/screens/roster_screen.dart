import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/roster_provider.dart';
import '../providers/pokemon_provider.dart';
import '../widgets/dialogs/roster_dialogs.dart';
import '../widgets/dialogs/roster_team_dialogs.dart';
import '../widgets/sheets/roster_selector_sheet.dart';
import '../widgets/sheets/roster_team_selector_sheet.dart';
import '../widgets/roster/roster_sub_team_grid.dart';
import '../widgets/roster/roster_search_section.dart';
import '../widgets/roster/roster_pool_section.dart';
import '../utils/app_colors.dart';
import 'home_screen.dart';

class RosterScreen extends StatefulWidget {
  const RosterScreen({super.key});

  @override
  State<RosterScreen> createState() => _RosterScreenState();
}

class _RosterScreenState extends State<RosterScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _isSearchVisible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Clear database search filter for roster scope
      context.read<PokemonProvider>().setTypeFilter(null, null, FilterScope.roster);
      context.read<PokemonProvider>().setSearchQuery('', FilterScope.roster);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white, size: 28),
          onPressed: () => HomeScreen.scaffoldKey.currentState?.openDrawer(),
        ),
        title: const Text('Rotating Roster'),
        actions: [
          IconButton(
            icon: Icon(
              _isSearchVisible ? Icons.search_off_rounded : Icons.search_rounded,
              color: _isSearchVisible ? AppColors.accent : Colors.white,
            ),
            onPressed: () {
              setState(() {
                _isSearchVisible = !_isSearchVisible;
              });
            },
          ),
        ],
      ),
      body: SafeArea(
        bottom: true,
        child: Consumer<RosterProvider>(
          builder: (context, rosterProvider, child) {
            final roster = rosterProvider.activeRoster;
            if (roster == null) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('No Roster Selected', style: TextStyle(color: Colors.white, fontSize: 18)),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                      onPressed: () => RosterDialogs.showCreateRosterDialog(context),
                      child: const Text('Create Roster'),
                    ),
                  ],
                ),
              );
            }

            return CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Side-by-side Roster and Active Team Headers
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Roster Selector
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Colors.grey[850]!),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text(
                                      'ROSTER',
                                      style: TextStyle(
                                        color: Colors.grey,
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: GestureDetector(
                                            onTap: () => RosterSelectorSheet.show(
                                              context,
                                              rosterProvider: rosterProvider,
                                              activeRoster: roster,
                                              onNewRosterCreated: () {
                                                setState(() {
                                                  _isSearchVisible = false;
                                                });
                                              },
                                            ),
                                            child: Stack(
                                              clipBehavior: Clip.none,
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.only(bottom: 2, right: 12),
                                                  decoration: const BoxDecoration(
                                                    border: Border(
                                                      bottom: BorderSide(
                                                        color: Colors.white38,
                                                        width: 1.2,
                                                      ),
                                                    ),
                                                  ),
                                                  child: Text(
                                                    roster.name,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 15,
                                                      fontWeight: FontWeight.bold,
                                                    ),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                Positioned(
                                                  bottom: 0,
                                                  right: 0,
                                                  child: CustomPaint(
                                                    size: const Size(8, 6),
                                                    painter: TrianglePainter(),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        IconButton(
                                          icon: const Icon(Icons.edit_outlined, color: Colors.grey, size: 16),
                                          tooltip: 'Rename Roster',
                                          constraints: const BoxConstraints(),
                                          padding: const EdgeInsets.all(4),
                                          onPressed: () => RosterDialogs.showRenameRosterDialog(context, roster),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 16),
                                          tooltip: 'Delete Roster',
                                          constraints: const BoxConstraints(),
                                          padding: const EdgeInsets.all(4),
                                          onPressed: () => RosterDialogs.showDeleteRosterConfirmation(
                                            context,
                                            roster,
                                            onDeleted: () {
                                              setState(() {
                                                _isSearchVisible = false;
                                              });
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Active Team Selector
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Colors.grey[850]!),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text(
                                      'ACTIVE SUB-TEAM',
                                      style: TextStyle(
                                        color: Colors.grey,
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: GestureDetector(
                                            onTap: () => RosterTeamSelectorSheet.show(
                                              context,
                                              rosterProvider: rosterProvider,
                                              activeRoster: roster,
                                              activeTeam: roster.activeTeam ?? roster.teams.first,
                                              onNewTeamCreated: () {},
                                            ),
                                            child: Stack(
                                              clipBehavior: Clip.none,
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.only(bottom: 2, right: 12),
                                                  decoration: const BoxDecoration(
                                                    border: Border(
                                                      bottom: BorderSide(
                                                        color: Colors.white38,
                                                        width: 1.2,
                                                      ),
                                                    ),
                                                  ),
                                                  child: Text(
                                                    roster.activeTeam?.name ?? 'None',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 15,
                                                      fontWeight: FontWeight.bold,
                                                    ),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                Positioned(
                                                  bottom: 0,
                                                  right: 0,
                                                  child: CustomPaint(
                                                    size: const Size(8, 6),
                                                    painter: TrianglePainter(),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        if (roster.activeTeam != null) ...[
                                          IconButton(
                                            icon: const Icon(Icons.edit_outlined, color: Colors.grey, size: 16),
                                            tooltip: 'Rename Team',
                                            constraints: const BoxConstraints(),
                                            padding: const EdgeInsets.all(4),
                                            onPressed: () => RosterTeamDialogs.showRenameTeamDialog(context, roster.activeTeam!),
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 16),
                                            tooltip: 'Delete Team',
                                            constraints: const BoxConstraints(),
                                            padding: const EdgeInsets.all(4),
                                            onPressed: () => RosterTeamDialogs.showDeleteTeamConfirmation(context, roster.activeTeam!),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // Sub-team grid (6 active slots)
                        RosterSubTeamGrid(roster: roster),
                        const SizedBox(height: 24),

                        // Search box to add database Pokémon to roster
                        RosterSearchSection(
                          isVisible: _isSearchVisible,
                          onAddComplete: () {
                            // Keep search active when a Pokémon is added
                          },
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),

                // Roster pool list and filter section
                RosterPoolSection(
                  roster: roster,
                  scrollController: _scrollController,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class TrianglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.grey[600]!
      ..style = PaintingStyle.fill;
    final path = Path();
    path.moveTo(0, size.height);
    path.lineTo(size.width, size.height);
    path.lineTo(size.width, 0);
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
