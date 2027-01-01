import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/pokemon.dart';
import '../models/fake_shiny_entry.dart';
import '../providers/roster_provider.dart';
import '../services/fakemon_storage_service.dart';
import '../widgets/dialogs/fake_shiny_editor_dialog.dart';
import '../widgets/dialogs/pokemon_image_viewer_dialog.dart';
import '../widgets/offline_image.dart';
import '../widgets/type_badge.dart';
import '../utils/app_colors.dart';
import 'fakemon_creator_screen.dart';
import 'pokemon_detail_screen.dart';
import '../providers/pokemon_provider.dart';
import 'home_screen.dart';

class FakemonIslandScreen extends StatefulWidget {
  final bool isActive;
  const FakemonIslandScreen({super.key, this.isActive = false});

  @override
  State<FakemonIslandScreen> createState() => _FakemonIslandScreenState();
}

class _FakemonIslandScreenState extends State<FakemonIslandScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  List<Pokemon> _fakemonList = [];
  List<Map<String, dynamic>> _customMovesList = [];
  List<Map<String, dynamic>> _customAbilitiesList = [];
  List<FakeShinyEntry> _fakeShiniesList = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      setState(() {}); // Rebuild to update floating action button
    });
    _loadData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Listen to PokemonProvider so that whenever it notifies (e.g. backup restore), we reload our lists
    Provider.of<PokemonProvider>(context);
    
    // Reload local variables directly so that they are ready for build
    _fakemonList = FakemonStorageService.loadAllFakemon();
    _customMovesList = FakemonStorageService.loadAllCustomMoves();
    _customAbilitiesList = FakemonStorageService.loadAllCustomAbilities();
    _fakeShiniesList = FakemonStorageService.loadAllFakeShinyEntries();
  }

  @override
  void didUpdateWidget(covariant FakemonIslandScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _loadData();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _loadData() {
    setState(() {
      _fakemonList = FakemonStorageService.loadAllFakemon();
      _customMovesList = FakemonStorageService.loadAllCustomMoves();
      _customAbilitiesList = FakemonStorageService.loadAllCustomAbilities();
      _fakeShiniesList = FakemonStorageService.loadAllFakeShinyEntries();
    });
  }

  void _deleteFakemon(Pokemon p) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Delete Pokémon', style: TextStyle(color: Colors.white)),
        content: Text('Are you sure you want to delete ${p.displayName}? This will also remove it from any rosters.', style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              await FakemonStorageService.deleteFakemon(p.id);
              if (!context.mounted) return;
              
              // Clean up from active rosters if necessary
              final rosterProvider = context.read<RosterProvider>();
              for (final roster in rosterProvider.rosters) {
                final toRemove = roster.members.where((m) => m.pokemon.id == p.id).toList();
                for (final member in toRemove) {
                  rosterProvider.removePokemonFromRoster(member.id);
                }
              }
              
              Navigator.pop(context);
              _loadData();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('${p.displayName} deleted.')),
              );
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _navigateToCreator({Pokemon? fakemon}) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FakemonCreatorScreen(fakemonToEdit: fakemon),
      ),
    );
    if (result == true) {
      _loadData();
    }
  }

  void _deleteCustomMove(String name) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Delete Custom Move', style: TextStyle(color: Colors.white)),
        content: Text('Are you sure you want to delete the move "$name"?', style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              await FakemonStorageService.deleteCustomMove(name);
              if (!context.mounted) return;
              Navigator.pop(context);
              _loadData();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Move "$name" deleted.')),
              );
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _deleteCustomAbility(String name) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Delete Custom Ability', style: TextStyle(color: Colors.white)),
        content: Text('Are you sure you want to delete the ability "$name"?', style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              await FakemonStorageService.deleteCustomAbility(name);
              if (!context.mounted) return;
              Navigator.pop(context);
              _loadData();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Ability "$name" deleted.')),
              );
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showCreateMoveDialog() {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final powerCtrl = TextEditingController();
    final accCtrl = TextEditingController();
    final ppCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    String selectedType = 'normal';
    String selectedCategory = 'physical';

    final types = [
      'normal', 'fire', 'water', 'electric', 'grass', 'ice',
      'fighting', 'poison', 'ground', 'flying', 'psychic', 'bug',
      'rock', 'ghost', 'dragon', 'dark', 'steel', 'fairy'
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Create Custom Move', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Move Name',
                      labelStyle: TextStyle(color: Colors.grey),
                      enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white30)),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Enter a name';
                      final existing = _customMovesList.any((m) => m['name'].toString().toLowerCase() == v.trim().toLowerCase());
                      if (existing) return 'Move already exists';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    dropdownColor: AppColors.surface,
                    initialValue: selectedType,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Type',
                      labelStyle: TextStyle(color: Colors.grey),
                    ),
                    items: types.map((t) => DropdownMenuItem(value: t, child: Text(t.toUpperCase()))).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => selectedType = val);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    dropdownColor: AppColors.surface,
                    initialValue: selectedCategory,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Category',
                      labelStyle: TextStyle(color: Colors.grey),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'physical', child: Text('Physical')),
                      DropdownMenuItem(value: 'special', child: Text('Special')),
                      DropdownMenuItem(value: 'status', child: Text('Status')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => selectedCategory = val);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: powerCtrl,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(color: Colors.white),
                          decoration: const InputDecoration(labelText: 'Power', labelStyle: TextStyle(color: Colors.grey)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: accCtrl,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(color: Colors.white),
                          decoration: const InputDecoration(labelText: 'Accuracy %', labelStyle: TextStyle(color: Colors.grey)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: ppCtrl,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(color: Colors.white),
                          decoration: const InputDecoration(labelText: 'PP', labelStyle: TextStyle(color: Colors.grey)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: descCtrl,
                    maxLines: 2,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      labelStyle: TextStyle(color: Colors.grey),
                      enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white30)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.black),
              onPressed: () async {
                if (formKey.currentState?.validate() ?? false) {
                  final move = {
                    'name': nameCtrl.text.trim(),
                    'type': selectedType,
                    'damage_class': selectedCategory,
                    'power': int.tryParse(powerCtrl.text),
                    'accuracy': int.tryParse(accCtrl.text),
                    'pp': int.tryParse(ppCtrl.text) ?? 20,
                    'flavor_text': descCtrl.text.trim().isNotEmpty ? descCtrl.text.trim() : 'A custom move.',
                    'pokemon': [],
                  };
                  await FakemonStorageService.saveCustomMove(move);
                  _loadData();
                  if (context.mounted) {
                    Navigator.pop(ctx);
                  }
                }
              },
              child: const Text('Save', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _showCreateAbilityDialog() {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Create Custom Ability', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Ability Name',
                  labelStyle: TextStyle(color: Colors.grey),
                  enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white30)),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Enter a name';
                  final existing = _customAbilitiesList.any((a) => a['name'].toString().toLowerCase() == v.trim().toLowerCase());
                  if (existing) return 'Ability already exists';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: descCtrl,
                maxLines: 3,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Description',
                  labelStyle: TextStyle(color: Colors.grey),
                  enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white30)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.black),
            onPressed: () async {
              if (formKey.currentState?.validate() ?? false) {
                final ability = {
                  'name': nameCtrl.text.trim(),
                  'flavor_text': descCtrl.text.trim().isNotEmpty ? descCtrl.text.trim() : 'A custom ability.',
                  'pokemon': [],
                };
                await FakemonStorageService.saveCustomAbility(ability);
                _loadData();
                if (context.mounted) {
                  Navigator.pop(ctx);
                }
              }
            },
            child: const Text('Save', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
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
        title: const Text('Imagination Island'),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primary,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.grey,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold),
          tabs: const [
            Tab(icon: Icon(Icons.catching_pokemon), text: 'Pokémon'),
            Tab(icon: Icon(Icons.bolt_rounded), text: 'Moves'),
            Tab(icon: Icon(Icons.star_rounded), text: 'Abilities'),
            Tab(icon: Icon(Icons.auto_awesome_rounded), text: 'Shinies'),
          ],
        ),
      ),
      floatingActionButton: _buildFAB(),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: TextField(
              controller: _searchCtrl,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
              decoration: InputDecoration(
                isDense: true,
                hintText: switch (_tabController.index) {
                  0 => 'Search custom Pokémon or type...',
                  1 => 'Search custom moves or type...',
                  2 => 'Search custom abilities...',
                  _ => 'Search fake shinies or #ID...',
                },
                hintStyle: TextStyle(color: Colors.grey[500], fontSize: 13),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: Colors.grey,
                  size: 20,
                ),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.grey,
                          size: 18,
                        ),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey[850]!),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey[850]!),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.primary),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildPokemonTab(),
                _buildMovesTab(),
                _buildAbilitiesTab(),
                _buildFakeShiniesTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget? _buildFAB() {
    switch (_tabController.index) {
      case 0:
        return FloatingActionButton.extended(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.black,
          icon: const Icon(Icons.add),
          label: const Text('Create Pokémon', style: TextStyle(fontWeight: FontWeight.bold)),
          onPressed: () => _navigateToCreator(),
        );
      case 1:
        return FloatingActionButton.extended(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.black,
          icon: const Icon(Icons.add),
          label: const Text('Create Move', style: TextStyle(fontWeight: FontWeight.bold)),
          onPressed: _showCreateMoveDialog,
        );
      case 2:
        return FloatingActionButton.extended(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.black,
          icon: const Icon(Icons.add),
          label: const Text('Create Ability', style: TextStyle(fontWeight: FontWeight.bold)),
          onPressed: _showCreateAbilityDialog,
        );
      case 3:
        return FloatingActionButton(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.black,
          tooltip: 'Add fake shiny images',
          onPressed: _openFakeShinyEditor,
          child: const Icon(Icons.add),
        );
      default:
        return null;
    }
  }

  Future<void> _openFakeShinyEditor({FakeShinyEntry? entry}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => FakeShinyEditorDialog(initialEntry: entry),
    );
    if (saved == true) {
      _loadData();
    }
  }

  void _deleteFakeShiny(FakeShinyEntry entry) {
    final displayName = formatPokemonName(entry.pokemonName);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Delete Fake Shinies', style: TextStyle(color: Colors.white)),
        content: Text(
          'Remove custom shiny settings and images for $displayName?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              await FakemonStorageService.deleteFakeShinyEntry(entry.pokemonId);
              if (!context.mounted) return;
              Navigator.pop(context);
              _loadData();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Removed fake shinies for $displayName.')),
              );
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildFakeShinyImageWidget(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return CachedNetworkImage(
        imageUrl: path,
        fit: BoxFit.contain,
        placeholder: (_, __) => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        errorWidget: (_, __, ___) => const Icon(
          Icons.image_not_supported_rounded,
          color: Colors.grey,
          size: 80,
        ),
      );
    } else if (!kIsWeb) {
      final file = File(path);
      if (file.existsSync()) {
        return Image.file(
          file,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          isAntiAlias: true,
        );
      }
    }
    return const Icon(
      Icons.image_not_supported_rounded,
      color: Colors.grey,
      size: 80,
    );
  }

  void _openFakeShinyArtViewer(FakeShinyEntry entry) {
    final normalUrl =
        'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/${entry.pokemonId}.png';
    final shinyUrl =
        'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/shiny/${entry.pokemonId}.png';

    final stubPokemon = Pokemon(
      id: entry.pokemonId,
      speciesId: entry.pokemonId,
      name: entry.pokemonName,
      types: const [],
      stats: const {},
      spriteUrl: normalUrl,
      artworkUrl: normalUrl,
      shinyArtworkUrl: shinyUrl,
      homeArtworkUrl: '',
      abilities: const [],
      moves: const [],
      height: 0,
      weight: 0,
    );

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: Colors.black.withValues(alpha: 0.95),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, anim1, anim2) {
        return PokemonImageViewerDialog(
          pokemon: stubPokemon,
          imageWidget: CachedNetworkImage(
            imageUrl: normalUrl,
            fit: BoxFit.contain,
            placeholder: (_, __) => const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
            errorWidget: (_, __, ___) => const Icon(
              Icons.image_not_supported_rounded,
              color: Colors.grey,
              size: 80,
            ),
          ),
          isShinyAvailable: true,
          normalUrl: normalUrl,
          shinyUrl: shinyUrl,
          allImages: const [],
          fakeShinyImages: entry.images,
          includeOfficialShiny: !entry.hideOfficialShiny,
          officialShinyIndex: entry.officialShinyIndex,
          buildImageWidget: _buildFakeShinyImageWidget,
        );
      },
    );
  }

  Widget _buildFakeShiniesTab() {
    if (_fakeShiniesList.isEmpty) {
      return _buildEmptyState(
        Icons.auto_awesome_rounded,
        'No Fake Shinies Yet',
        'Assign custom shiny images to official Pokémon without duplicating them as Fakemon. You can also hide the official shiny art. These changes only appear when opened from this tab.',
        _openFakeShinyEditor,
        'Add Fake Shiny',
      );
    }

    final filteredShinies = _searchQuery.isEmpty
        ? _fakeShiniesList
        : _fakeShiniesList.where((entry) {
            final name = formatPokemonName(entry.pokemonName).toLowerCase();
            final raw = entry.pokemonName.toLowerCase();
            return name.contains(_searchQuery) ||
                raw.contains(_searchQuery) ||
                entry.pokemonId.toString().contains(_searchQuery);
          }).toList();

    if (filteredShinies.isEmpty) {
      return Center(
        child: Text(
          'No fake shinies match "$_searchQuery".',
          style: TextStyle(color: Colors.grey[400], fontSize: 14),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      itemCount: filteredShinies.length,
      itemBuilder: (context, index) {
        final entry = filteredShinies[index];
        final officialArtUrl =
            'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/${entry.pokemonId}.png';
        final displayName = formatPokemonName(entry.pokemonName);

        final subtitleParts = <String>[
          '${entry.images.length} custom ${entry.images.length == 1 ? 'image' : 'images'}',
          if (entry.hideOfficialShiny) 'Official shiny removed',
        ];

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey[850]!, width: 1.5),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            onTap: () => _openFakeShinyArtViewer(entry),
            leading: SizedBox(
              width: 52,
              height: 52,
              child: CachedNetworkImage(
                imageUrl: officialArtUrl,
                fit: BoxFit.contain,
                errorWidget: (_, __, ___) => const Icon(
                  Icons.catching_pokemon,
                  color: Colors.grey,
                  size: 32,
                ),
              ),
            ),
            title: Text(
              displayName,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                subtitleParts.join(' • '),
                style: TextStyle(color: Colors.grey[400], fontSize: 12),
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_rounded, color: Colors.white70, size: 20),
                  tooltip: 'Edit fake shinies',
                  onPressed: () => _openFakeShinyEditor(entry: entry),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                  tooltip: 'Delete fake shinies',
                  onPressed: () => _deleteFakeShiny(entry),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPokemonTab() {
    if (_fakemonList.isEmpty) {
      return _buildEmptyState(
        Icons.explore_outlined,
        'Welcome to Imagination Island!',
        'A completely separate, isolated sandbox where you can create your own custom Pokémon. Customize their types, stats, relationships, and even upload an image! They will never soil official Pokédex data, but can be added to your Rotating Roster.',
        () => _navigateToCreator(),
        'Create Your First Pokémon',
      );
    }
    return _buildGrid();
  }

  Widget _buildMovesTab() {
    if (_customMovesList.isEmpty) {
      return _buildEmptyState(
        Icons.bolt_rounded,
        'No Custom Moves Yet',
        'Create custom moves with unique names, types, power levels, and effects. These can be assigned to custom Pokémon as well as real ones inside the Team Builder!',
        _showCreateMoveDialog,
        'Create Custom Move',
      );
    }
    final filteredMoves = _searchQuery.isEmpty
        ? _customMovesList
        : _customMovesList.where((m) {
            final name = (m['name'] as String? ?? '').toLowerCase();
            final type = (m['type'] as String? ?? '').toLowerCase();
            return name.contains(_searchQuery) || type.contains(_searchQuery);
          }).toList();

    if (filteredMoves.isEmpty) {
      return Center(
        child: Text(
          'No moves match "$_searchQuery".',
          style: TextStyle(color: Colors.grey[400], fontSize: 14),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
      itemCount: filteredMoves.length,
      itemBuilder: (context, index) {
        final m = filteredMoves[index];
        final type = m['type'] as String? ?? 'normal';
        final typeColor = TypeColors.getColor(type);

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey[850]!, width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      m['name'] as String,
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => _deleteCustomMove(m['name'] as String),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    TypeBadge(type: type),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: typeColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: typeColor.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        (m['damage_class'] as String? ?? 'status').toUpperCase(),
                        style: TextStyle(color: typeColor, fontSize: 9, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _buildMiniStat('POWER', m['power']?.toString() ?? '--'),
                    const SizedBox(width: 16),
                    _buildMiniStat('ACCURACY', m['accuracy'] != null ? '${m['accuracy']}%' : '--'),
                    const SizedBox(width: 16),
                    _buildMiniStat('PP', m['pp']?.toString() ?? '--'),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  m['flavor_text'] as String? ?? 'No description.',
                  style: TextStyle(color: Colors.grey[400], fontSize: 13, height: 1.4),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMiniStat(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: Colors.grey[500], fontSize: 9, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildAbilitiesTab() {
    if (_customAbilitiesList.isEmpty) {
      return _buildEmptyState(
        Icons.star_rounded,
        'No Custom Abilities Yet',
        'Design custom passive abilities and effects to customize how your Pokémon play in battle. These can be assigned to custom and real Pokémon in the Roster customizers!',
        _showCreateAbilityDialog,
        'Create Custom Ability',
      );
    }
    final filteredAbilities = _searchQuery.isEmpty
        ? _customAbilitiesList
        : _customAbilitiesList.where((a) {
            final name = (a['name'] as String? ?? '').toLowerCase();
            final desc = (a['flavor_text'] as String? ?? '').toLowerCase();
            return name.contains(_searchQuery) || desc.contains(_searchQuery);
          }).toList();

    if (filteredAbilities.isEmpty) {
      return Center(
        child: Text(
          'No abilities match "$_searchQuery".',
          style: TextStyle(color: Colors.grey[400], fontSize: 14),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
      itemCount: filteredAbilities.length,
      itemBuilder: (context, index) {
        final a = filteredAbilities[index];

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey[850]!, width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      a['name'] as String,
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => _deleteCustomAbility(a['name'] as String),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  a['flavor_text'] as String? ?? 'No description.',
                  style: TextStyle(color: Colors.grey[400], fontSize: 13, height: 1.4),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onAction,
    String actionLabel,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.grey[850]!, width: 2),
              ),
              child: Icon(icon, size: 64, color: AppColors.primary.withValues(alpha: 0.8)),
            ),
            const SizedBox(height: 24),
            Text(
              title,
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              subtitle,
              style: TextStyle(color: Colors.grey[400], fontSize: 13, height: 1.5),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.add),
              label: Text(actionLabel, style: const TextStyle(fontWeight: FontWeight.bold)),
              onPressed: onAction,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGrid() {
    if (_fakemonList.isEmpty) {
      return const Center(
        child: Text(
          'No custom Fakemon created yet.',
          style: TextStyle(color: Colors.white38, fontSize: 14),
        ),
      );
    }

    final filteredFakemon = _searchQuery.isEmpty
        ? _fakemonList
        : _fakemonList.where((p) {
            final name = p.displayName.toLowerCase();
            final raw = p.name.toLowerCase();
            final matchesType =
                p.types.any((t) => t.toLowerCase().contains(_searchQuery));
            return name.contains(_searchQuery) ||
                raw.contains(_searchQuery) ||
                matchesType;
          }).toList();

    if (filteredFakemon.isEmpty) {
      return Center(
        child: Text(
          'No custom Pokémon match "$_searchQuery".',
          style: TextStyle(color: Colors.grey[400], fontSize: 14),
        ),
      );
    }

    final canReorder = _searchQuery.isEmpty;

    return Theme(
      data: Theme.of(context).copyWith(
        canvasColor: const Color(0xFF131322),
      ),
      child: ReorderableListView.builder(
        buildDefaultDragHandles: canReorder,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
        itemCount: filteredFakemon.length,
        onReorderItem: (oldIndex, newIndex) {
          if (!canReorder) return;
          setState(() {
            final item = _fakemonList.removeAt(oldIndex);
            _fakemonList.insert(newIndex, item);
          });
          FakemonStorageService.saveFakemonOrder(
            _fakemonList.map((p) => p.id).toList(),
          );
        },
        itemBuilder: (context, index) {
          final p = filteredFakemon[index];
          final typeColor = TypeColors.getColor(p.primaryType);

          return Container(
            key: ValueKey(p.id),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.surface,
                  Color.lerp(AppColors.surface, typeColor, 0.06)!,
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey[850]!, width: 1.5),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              leading: GestureDetector(
                onTap: () {
                  context.read<PokemonProvider>().selectPokemon(p.id, p.name);
                  Navigator.push(
                    context,
                    CupertinoPageRoute(
                      builder: (_) => PokemonDetailScreen(initialPokemonId: p.id),
                    ),
                  );
                },
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        typeColor.withValues(alpha: 0.15),
                        typeColor.withValues(alpha: 0.01),
                      ],
                    ),
                  ),
                  child: Hero(
                    tag: 'pokemon-${p.id}',
                    child: OfflineImage(
                      pokemonId: p.id,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
              title: Text(
                p.displayName,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 6),
                  Row(
                    children: p.types.map((t) {
                      final color = TypeColors.getColor(t);
                      return Container(
                        width: 52,
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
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
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  Builder(builder: (context) {
                    final variantOf = p.effectiveVariantOf;
                    final evolvesFrom = p.effectiveEvolvesFrom;
                    final rels = <String>[];
                    if (variantOf != null) rels.add('Variant of $variantOf');
                    if (evolvesFrom != null) rels.add('Evolves from $evolvesFrom');
                    if (rels.isEmpty && p.customRelationType != null && p.customRelationType != 'new' && p.customRelationTarget != null) {
                      rels.add('${p.customRelationType == 'variant' ? 'Variant' : p.customRelationType == 'evolution' ? 'Evolution' : p.customRelationType == 'mega' ? 'Mega' : 'Related'} of ${p.customRelationTarget}');
                    }
                    if (rels.isEmpty) return const SizedBox.shrink();

                    return Padding(
                      padding: const EdgeInsets.only(top: 6.0),
                      child: Text(
                        rels.join(' • '),
                        style: TextStyle(
                          color: Colors.grey[500],
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          fontStyle: FontStyle.italic,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }),
                ],
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_rounded, color: Colors.white70, size: 20),
                    tooltip: 'Edit Pokémon',
                    onPressed: () => _navigateToCreator(fakemon: p),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                    tooltip: 'Delete Pokémon',
                    onPressed: () => _deleteFakemon(p),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.drag_handle_rounded,
                    color: Colors.grey[700],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
