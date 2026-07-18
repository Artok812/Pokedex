import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/poke_api_service.dart';
import '../providers/pokemon_provider.dart';
import '../widgets/offline_image.dart';
import 'home_screen.dart';
import 'pokemon_detail_screen.dart';

class AbilitiesScreen extends StatefulWidget {
  const AbilitiesScreen({super.key});

  @override
  State<AbilitiesScreen> createState() => _AbilitiesScreenState();
}

class _AbilitiesScreenState extends State<AbilitiesScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  List<Map<String, dynamic>> _allAbilities = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAbilities();
  }

  Future<void> _loadAbilities() async {
    final list = await PokeApiService().fetchAbilitiesList();
    if (mounted) {
      setState(() {
        _allAbilities = list;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _allAbilities.where((a) {
      final name = (a['name'] as String).replaceAll('-', ' ');
      return name.toLowerCase().contains(_searchQuery.toLowerCase());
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
                    Icons.star_rounded,
                    color: Color(0xFFFFD600),
                    size: 28,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Pokémon Abilities',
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
                          hintText: 'Search abilities...',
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

            // Abilities List
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFFFFD600)))
                  : filtered.isEmpty
                      ? Center(
                          child: Text(
                            'No abilities found',
                            style: TextStyle(color: Colors.grey[500], fontSize: 16),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final ability = filtered[index];
                            final name = ability['name'] as String;
                            final displayName = name
                                .split('-')
                                .map((w) => w[0].toUpperCase() + w.substring(1))
                                .join(' ');

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E1E2E),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: Colors.grey[800]!.withValues(alpha: 0.5),
                                ),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                title: Text(
                                  displayName,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                trailing: Icon(
                                  Icons.chevron_right_rounded,
                                  color: Colors.grey[400],
                                ),
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => AbilityDetailScreen(abilityName: name),
                                    ),
                                  );
                                },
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

class AbilityDetailScreen extends StatefulWidget {
  final String abilityName;

  const AbilityDetailScreen({
    super.key,
    required this.abilityName,
  });

  @override
  State<AbilityDetailScreen> createState() => _AbilityDetailScreenState();
}

class _AbilityDetailScreenState extends State<AbilityDetailScreen> {
  Map<String, dynamic>? _details;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    final syncData = PokeApiService().getAbilityDetailsSync(widget.abilityName);
    if (syncData != null && syncData['pokemon'] != null) {
      if (mounted) {
        setState(() {
          _details = syncData;
          _isLoading = false;
        });
      }
      return;
    }

    final data = await PokeApiService().fetchAbilityDetails(widget.abilityName);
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

  @override
  Widget build(BuildContext context) {
    final displayName = widget.abilityName
        .split('-')
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          displayName,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFFFD600)))
          : _details == null
              ? const Center(child: Text('Failed to load ability details', style: TextStyle(color: Colors.white)))
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Description Card
                      const Text(
                        'Effect Description',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E1E2E),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.grey[800]!.withValues(alpha: 0.5)),
                        ),
                        child: Text(
                          _details!['flavor_text'] as String,
                          style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.5),
                        ),
                      ),
                      const SizedBox(height: 28),

                      // Pokemon List
                      Text(
                        'Pokémon with $displayName',
                        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      (_details!['pokemon'] as List).isEmpty
                          ? Text(
                              'No Pokémon listed with this ability.',
                              style: TextStyle(color: Colors.grey[500], fontSize: 14),
                            )
                          : GridView.builder(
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
                                final isHidden = p['is_hidden'] as bool;
                                
                                final formattedName = name
                                    .split('-')
                                    .map((w) => w[0].toUpperCase() + w.substring(1))
                                    .join(' ');

                                return GestureDetector(
                                  onTap: () {
                                    context.read<PokemonProvider>().selectPokemon(id, name);
                                    
                                    // Trigger index switch to Pokedex Screen (index 0)
                                    HomeScreen.activeState?.setIndex(0);
                                    
                                    // Pop back to the main HomeScreen structure and push details screen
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
                                      color: const Color(0xFF1E1E2E),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.grey[800]!.withValues(alpha: 0.5)),
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        SizedBox(
                                          width: 50,
                                          height: 50,
                                          child: OfflineImage(pokemonId: id),
                                        ),
                                        const SizedBox(height: 6),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 4),
                                          child: Text(
                                            formattedName,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            textAlign: TextAlign.center,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (isHidden)
                                          Container(
                                            margin: const EdgeInsets.only(top: 4),
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.black38,
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: const Text(
                                              'Hidden',
                                              style: TextStyle(
                                                color: Colors.orangeAccent,
                                                fontSize: 8,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ],
                  ),
                ),
    );
  }
}
