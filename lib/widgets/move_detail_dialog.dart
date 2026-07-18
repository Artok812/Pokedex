import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/pokemon_provider.dart';
import '../widgets/offline_image.dart';
import '../widgets/type_badge.dart';
import '../screens/home_screen.dart';
import '../screens/pokemon_detail_screen.dart';

class MoveDetailDialog extends StatefulWidget {
  final String moveName;
  final bool showLearnedBy;

  const MoveDetailDialog({
    super.key,
    required this.moveName,
    this.showLearnedBy = false,
  });

  static void show(BuildContext context, String moveName, {bool showLearnedBy = false}) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => MoveDetailDialog(
        moveName: moveName,
        showLearnedBy: showLearnedBy,
      ),
    );
  }

  @override
  State<MoveDetailDialog> createState() => _MoveDetailDialogState();
}

class _MoveDetailDialogState extends State<MoveDetailDialog> {
  Map<String, dynamic>? _details;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    final syncData = context.read<PokemonProvider>().getMoveDetailsSync(widget.moveName);
    if (syncData != null) {
      if (mounted) {
        setState(() {
          _details = syncData;
          _isLoading = false;
        });
      }
      return;
    }

    final data = await context.read<PokemonProvider>().fetchMoveDetails(widget.moveName);
    if (mounted) {
      setState(() {
        _details = data;
        _isLoading = false;
      });
    }
  }

  int _parsePokemonId(String url) {
    final uri = Uri.parse(url);
    final segments = uri.pathSegments;
    final idStr = segments[segments.length - 2];
    return int.tryParse(idStr) ?? 1;
  }

  String _formatName(String name) {
    return name
        .split('-')
        .map((w) => w.isEmpty ? '' : w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  Color _getDamageClassColor(String? cls) {
    switch (cls?.toLowerCase()) {
      case 'physical':
        return const Color(0xFFC03028); // Physical - Red
      case 'special':
        return const Color(0xFF6890F0); // Special - Blue
      default:
        return const Color(0xFF9E9E9E); // Status - Grey
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayName = _formatName(widget.moveName);

    return Dialog(
      backgroundColor: const Color(0xFF1E1E2E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 450,
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: _isLoading
            ? Container(
                height: 200,
                alignment: Alignment.center,
                child: const CircularProgressIndicator(color: Color(0xFFFFD600)),
              )
            : _details == null
                ? Container(
                    height: 200,
                    alignment: Alignment.center,
                    child: Text(
                      'Failed to load details.',
                      style: TextStyle(color: Colors.grey[400], fontSize: 16),
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 12, 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    displayName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      TypeBadge(type: _details!['type'] as String? ?? 'normal'),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: _getDamageClassColor(_details!['damage_class'] as String?).withValues(alpha: 0.2),
                                          borderRadius: BorderRadius.circular(20),
                                          border: Border.all(
                                            color: _getDamageClassColor(_details!['damage_class'] as String?).withValues(alpha: 0.5),
                                            width: 1,
                                          ),
                                        ),
                                        child: Text(
                                          (_details!['damage_class'] as String? ?? 'status').toUpperCase(),
                                          style: TextStyle(
                                            color: _getDamageClassColor(_details!['damage_class'] as String?),
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close_rounded, color: Colors.grey),
                              onPressed: () => Navigator.pop(context),
                            ),
                          ],
                        ),
                      ),
                      const Divider(color: Colors.white12, height: 1),

                      // Scrollable content
                      Flexible(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Description Card
                              const Text(
                                'Effect Description',
                                style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: Colors.grey[850]!),
                                ),
                                child: Text(
                                  _details!['flavor_text'] as String? ?? 'No description available.',
                                  style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.5),
                                ),
                              ),
                              const SizedBox(height: 20),

                              // Stats Row
                              Row(
                                children: [
                                  Expanded(child: _buildStatCard('POWER', _details!['power']?.toString() ?? '--')),
                                  const SizedBox(width: 10),
                                  Expanded(child: _buildStatCard('ACCURACY', _details!['accuracy'] != null ? '${_details!['accuracy']}%' : '--')),
                                  const SizedBox(width: 10),
                                  Expanded(child: _buildStatCard('PP', _details!['pp']?.toString() ?? '--')),
                                ],
                              ),
                              
                              if (widget.showLearnedBy && (_details!['pokemon'] as List? ?? []).isNotEmpty) ...[
                                const SizedBox(height: 28),
                                Text(
                                  'Pokémon that learn $displayName',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 3,
                                    crossAxisSpacing: 10,
                                    mainAxisSpacing: 10,
                                    childAspectRatio: 0.85,
                                  ),
                                  itemCount: (_details!['pokemon'] as List).length,
                                  itemBuilder: (context, index) {
                                    final p = (_details!['pokemon'] as List)[index];
                                    final name = p['name'] as String;
                                    final url = p['url'] as String;
                                    final id = _parsePokemonId(url);
                                    final formattedPkmName = _formatName(name);

                                    return GestureDetector(
                                      onTap: () {
                                        context.read<PokemonProvider>().selectPokemon(id, name);
                                        
                                        // Switch to Pokédex tab (index 0)
                                        HomeScreen.activeState?.setIndex(0);
                                        
                                        // Close dialog/screens and push the detail screen on the root navigator
                                        final navigator = Navigator.of(context);
                                        navigator.popUntil((route) => route.isFirst);
                                        navigator.push(
                                          MaterialPageRoute(
                                            builder: (_) => PokemonDetailScreen(initialPokemonId: id),
                                          ),
                                        );
                                      },
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF151525),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: Colors.grey[850]!),
                                        ),
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            SizedBox(
                                              width: 44,
                                              height: 44,
                                              child: OfflineImage(pokemonId: id),
                                            ),
                                            const SizedBox(height: 4),
                                            Padding(
                                              padding: const EdgeInsets.symmetric(horizontal: 4),
                                              child: Text(
                                                formattedPkmName,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                                textAlign: TextAlign.center,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _buildStatCard(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF151525),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[850]!),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
