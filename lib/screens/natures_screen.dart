import 'package:flutter/material.dart';
import 'home_screen.dart';

class Nature {
  final String name;
  final String boosted;
  final String lowered;

  const Nature({
    required this.name,
    required this.boosted,
    required this.lowered,
  });

  bool get isNeutral => boosted == 'None (Neutral)';
}

class NaturesScreen extends StatefulWidget {
  const NaturesScreen({super.key});

  @override
  State<NaturesScreen> createState() => _NaturesScreenState();
}

class _NaturesScreenState extends State<NaturesScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  static const List<Nature> _natures = [
    Nature(name: 'Adamant', boosted: 'Attack', lowered: 'Sp. Atk'),
    Nature(name: 'Bashful', boosted: 'None (Neutral)', lowered: 'None (Neutral)'),
    Nature(name: 'Bold', boosted: 'Defense', lowered: 'Attack'),
    Nature(name: 'Brave', boosted: 'Attack', lowered: 'Speed'),
    Nature(name: 'Calm', boosted: 'Sp. Def', lowered: 'Attack'),
    Nature(name: 'Careful', boosted: 'Sp. Def', lowered: 'Sp. Atk'),
    Nature(name: 'Docile', boosted: 'None (Neutral)', lowered: 'None (Neutral)'),
    Nature(name: 'Gentle', boosted: 'Sp. Def', lowered: 'Defense'),
    Nature(name: 'Hardy', boosted: 'None (Neutral)', lowered: 'None (Neutral)'),
    Nature(name: 'Hasty', boosted: 'Speed', lowered: 'Defense'),
    Nature(name: 'Impish', boosted: 'Defense', lowered: 'Sp. Atk'),
    Nature(name: 'Jolly', boosted: 'Speed', lowered: 'Sp. Atk'),
    Nature(name: 'Lax', boosted: 'Defense', lowered: 'Sp. Def'),
    Nature(name: 'Lonely', boosted: 'Attack', lowered: 'Defense'),
    Nature(name: 'Mild', boosted: 'Sp. Atk', lowered: 'Defense'),
    Nature(name: 'Modest', boosted: 'Sp. Atk', lowered: 'Attack'),
    Nature(name: 'Naive', boosted: 'Speed', lowered: 'Sp. Def'),
    Nature(name: 'Naughty', boosted: 'Attack', lowered: 'Sp. Def'),
    Nature(name: 'Quiet', boosted: 'Sp. Atk', lowered: 'Speed'),
    Nature(name: 'Quirky', boosted: 'None (Neutral)', lowered: 'None (Neutral)'),
    Nature(name: 'Rash', boosted: 'Sp. Atk', lowered: 'Sp. Def'),
    Nature(name: 'Relaxed', boosted: 'Defense', lowered: 'Speed'),
    Nature(name: 'Sassy', boosted: 'Sp. Def', lowered: 'Speed'),
    Nature(name: 'Serious', boosted: 'None (Neutral)', lowered: 'None (Neutral)'),
    Nature(name: 'Timid', boosted: 'Speed', lowered: 'Attack'),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filteredNatures = _natures.where((nature) {
      return nature.name.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.menu, color: Colors.white, size: 28),
                    onPressed: () => HomeScreen.scaffoldKey.currentState?.openDrawer(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 16),
                  const Icon(
                    Icons.psychology_rounded,
                    color: Color(0xFFFFD600),
                    size: 28,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Pokémon Natures',
                    style: TextStyle(
                      color: Colors.grey[100],
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
            ),

            // Search Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E2E),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey[800]!),
                ),
                child: Row(
                  children: [
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Icon(Icons.search_rounded, color: Colors.grey),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (val) {
                          setState(() {
                            _searchQuery = val;
                          });
                        },
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: 'Search natures...',
                          hintStyle: TextStyle(color: Colors.grey[600]),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                    if (_searchQuery.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.clear, color: Colors.grey),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _searchQuery = '';
                          });
                        },
                      ),
                  ],
                ),
              ),
            ),

            // Natures List
            Expanded(
              child: filteredNatures.isEmpty
                  ? Center(
                      child: Text(
                        'No natures found',
                        style: TextStyle(color: Colors.grey[500], fontSize: 16),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: filteredNatures.length,
                      itemBuilder: (context, index) {
                        final nature = filteredNatures[index];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E1E2E),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.grey[800]!.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Theme(
                            data: Theme.of(context).copyWith(
                              dividerColor: Colors.transparent,
                              splashColor: Colors.transparent,
                            ),
                            child: ExpansionTile(
                              iconColor: const Color(0xFFFFD600),
                              collapsedIconColor: Colors.grey[400],
                              title: Text(
                                nature.name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: nature.isNeutral
                                  ? Text(
                                      'Neutral',
                                      style: TextStyle(color: Colors.grey[500], fontSize: 13),
                                    )
                                  : RichText(
                                      text: TextSpan(
                                        style: const TextStyle(fontSize: 13),
                                        children: [
                                          const TextSpan(text: 'Boosts: ', style: TextStyle(color: Colors.grey)),
                                          TextSpan(
                                            text: nature.boosted,
                                            style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.w600),
                                          ),
                                          const TextSpan(text: '  |  ', style: TextStyle(color: Colors.grey)),
                                          const TextSpan(text: 'Lowers: ', style: TextStyle(color: Colors.grey)),
                                          TextSpan(
                                            text: nature.lowered,
                                            style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ),
                                    ),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: nature.isNeutral
                                      ? const Text(
                                          'Neutral Nature. All base stats grow at standard 1.0x rates.',
                                          style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.5),
                                        )
                                      : Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                const Icon(Icons.arrow_upward_rounded, color: Colors.greenAccent, size: 18),
                                                const SizedBox(width: 8),
                                                Text(
                                                  'Boosted Stat: +10% ${nature.boosted}',
                                                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 8),
                                            Row(
                                              children: [
                                                const Icon(Icons.arrow_downward_rounded, color: Colors.redAccent, size: 18),
                                                const SizedBox(width: 8),
                                                Text(
                                                  'Lowered Stat: -10% ${nature.lowered}',
                                                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
