import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';
import '../providers/team_provider.dart';
import '../providers/pokemon_provider.dart';
import '../widgets/type_badge.dart';
import '../widgets/offline_image.dart';
import 'pokemon_detail_screen.dart';
import '../widgets/customizer/customizer_details_tab.dart';
import '../widgets/customizer/customizer_moves_tab.dart';
import '../widgets/customizer/customizer_ev_iv_tabs.dart';
import '../widgets/customizer/customizer_stats_tab.dart';
import '../widgets/customizer/customizer_empty_tab.dart';

enum CustomizeTab { details, moves, evs, ivs, stats }

class TeamMemberCustomizerScreen extends StatefulWidget {
  final int initialIndex;

  const TeamMemberCustomizerScreen({
    super.key,
    required this.initialIndex,
  });

  @override
  State<TeamMemberCustomizerScreen> createState() => _TeamMemberCustomizerScreenState();
}

class _TeamMemberCustomizerScreenState extends State<TeamMemberCustomizerScreen> with SingleTickerProviderStateMixin {
  late PageController _pageController;
  late TabController _tabController;
  late int _currentIndex;
  CustomizeTab _currentTab = CustomizeTab.details;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    _tabController = TabController(
      length: 5,
      vsync: this,
      initialIndex: CustomizeTab.values.indexOf(_currentTab),
    );
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() {
          _currentTab = CustomizeTab.values[_tabController.index];
        });
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<TeamProvider>(
      builder: (context, teamProvider, _) {
        final team = teamProvider.activeTeam;
        if (team == null) {
          return const Scaffold(
            body: Center(child: Text('Team not found', style: TextStyle(color: Colors.white))),
          );
        }

        // Selected slot might have been updated
        final member = _currentIndex < team.members.length ? team.members[_currentIndex] : null;
        final pokemon = member?.pokemon;
        final themeColor = pokemon != null ? TypeColors.getColor(pokemon.primaryType) : const Color(0xFF3F51B5);

        return Scaffold(
          backgroundColor: const Color(0xFF0F0F1A),
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            title: Text(
              team.name,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
          body: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF0F0F1A),
                  Color.lerp(const Color(0xFF0F0F1A), themeColor, 0.12)!,
                  const Color(0xFF0F0F1A),
                ],
              ),
            ),
            child: SafeArea(
              bottom: true,
              child: Column(
                children: [
                // Top avatars bar (Slots 1-6)
                Container(
                  height: 80,
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: List.generate(6, (index) {
                      final m = index < team.members.length ? team.members[index] : null;
                      final p = m?.pokemon;
                      final isSelected = index == _currentIndex;
                      final slotColor = p != null ? TypeColors.getColor(p.primaryType) : Colors.grey;

                      return GestureDetector(
                        onTap: () {
                          _pageController.animateToPage(
                            index,
                            duration: const Duration(milliseconds: 350),
                            curve: Curves.easeInOutCubic,
                          );
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isSelected
                                ? slotColor.withValues(alpha: 0.15)
                                : Colors.white.withValues(alpha: 0.03),
                            border: Border.all(
                              color: isSelected ? slotColor : Colors.white10,
                              width: isSelected ? 2.5 : 1.0,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: slotColor.withValues(alpha: 0.3),
                                      blurRadius: 10,
                                      spreadRadius: 1,
                                    )
                                  ]
                                : null,
                          ),
                          child: Center(
                            child: p != null
                                ? OfflineImage(
                                    pokemonId: p.id,
                                    width: 38,
                                    height: 38,
                                    fit: BoxFit.contain,
                                  )
                                : Icon(
                                    Icons.add_rounded,
                                    color: Colors.grey[600],
                                    size: 18,
                                  ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),

                // PageView
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    physics: const BouncingScrollPhysics(), // Allows both tabs and slots to be swiped
                    onPageChanged: (page) {
                      setState(() {
                        _currentIndex = page;
                      });
                    },
                    itemCount: 6,
                    itemBuilder: (context, index) {
                      final pgMember = index < team.members.length ? team.members[index] : null;
                      if (pgMember == null) {
                        return CustomizerEmptyTab(slotIndex: index);
                      }

                      final pgPokemon = pgMember.pokemon;
                      final pgThemeColor = TypeColors.getColor(pgPokemon.primaryType);

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header showing Large image, Name, and Types
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  width: 90,
                                  height: 90,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.04),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: Colors.white10),
                                  ),
                                  child: OfflineImage(
                                    pokemonId: pgPokemon.id,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                                const SizedBox(width: 20),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        pgPokemon.displayName,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 22,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: pgPokemon.types
                                            .map((t) => Padding(
                                                  padding: const EdgeInsets.only(right: 6),
                                                  child: TypeBadge(type: t),
                                                ))
                                            .toList(),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton.icon(
                                  icon: const Icon(
                                    Icons.info_outline,
                                    color: Colors.blueAccent,
                                    size: 18,
                                  ),
                                  label: const Text(
                                    'Info',
                                    style: TextStyle(color: Colors.blueAccent),
                                  ),
                                  onPressed: () {
                                    context.read<PokemonProvider>().selectPokemon(
                                      pgPokemon.id,
                                      pgPokemon.name,
                                    );
                                    Navigator.push(
                                      context,
                                      CupertinoPageRoute(
                                        builder: (_) => PokemonDetailScreen(
                                          initialPokemonId: pgPokemon.id,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Tab Selection Row
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            decoration: const BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: Colors.white10, width: 1.0),
                              ),
                            ),
                            child: TabBar(
                              controller: _tabController,
                              indicatorColor: pgThemeColor,
                              indicatorWeight: 2.5,
                              labelColor: Colors.white,
                              unselectedLabelColor: Colors.grey[500],
                              labelStyle: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                              ),
                              unselectedLabelStyle: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.normal,
                              ),
                              tabs: const [
                                Tab(text: 'Details'),
                                Tab(text: 'Moves'),
                                Tab(text: 'EVs'),
                                Tab(text: 'IVs'),
                                Tab(text: 'Stats'),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Tab Body Content (Expanded TabBarView)
                          Expanded(
                            child: TabBarView(
                              controller: _tabController,
                              children: [
                                SingleChildScrollView(
                                  padding: const EdgeInsets.symmetric(horizontal: 20),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      CustomizerDetailsTab(
                                        slotIndex: index,
                                        member: pgMember,
                                        themeColor: pgThemeColor,
                                      ),
                                      const SizedBox(height: 30),
                                    ],
                                  ),
                                ),
                                SingleChildScrollView(
                                  padding: const EdgeInsets.symmetric(horizontal: 20),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      CustomizerMovesTab(
                                        slotIndex: index,
                                        member: pgMember,
                                        themeColor: pgThemeColor,
                                      ),
                                      const SizedBox(height: 30),
                                    ],
                                  ),
                                ),
                                SingleChildScrollView(
                                  padding: const EdgeInsets.symmetric(horizontal: 20),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      CustomizerEvsTab(
                                        slotIndex: index,
                                        member: pgMember,
                                        themeColor: pgThemeColor,
                                      ),
                                      const SizedBox(height: 30),
                                    ],
                                  ),
                                ),
                                SingleChildScrollView(
                                  padding: const EdgeInsets.symmetric(horizontal: 20),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      CustomizerIvsTab(
                                        slotIndex: index,
                                        member: pgMember,
                                        themeColor: pgThemeColor,
                                      ),
                                      const SizedBox(height: 30),
                                    ],
                                  ),
                                ),
                                SingleChildScrollView(
                                  padding: const EdgeInsets.symmetric(horizontal: 20),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      CustomizerStatsTab(
                                        slotIndex: index,
                                        member: pgMember,
                                        themeColor: pgThemeColor,
                                      ),
                                      const SizedBox(height: 30),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),),
        );
      },
    );
  }
}
