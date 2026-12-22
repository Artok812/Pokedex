import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import '../models/pokemon.dart';
import '../services/fakemon_storage_service.dart';
import '../providers/pokemon_provider.dart';
import '../services/poke_api_service.dart';
import '../utils/app_colors.dart';
import '../widgets/type_badge.dart';

class FakemonCreatorScreen extends StatefulWidget {
  final Pokemon? fakemonToEdit;

  const FakemonCreatorScreen({super.key, this.fakemonToEdit});

  @override
  State<FakemonCreatorScreen> createState() => _FakemonCreatorScreenState();
}

class _FakemonCreatorScreenState extends State<FakemonCreatorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  
  // Abilities selection
  List<String> _allAbilities = [];
  bool _isLoadingAbilities = true;
  String? _selectedAbility1;
  String? _selectedAbility2;
  String? _selectedHiddenAbility;

  // Moves selection
  List<String> _allMoves = [];
  List<String> _selectedMoves = [];
  bool _isLoadingMoves = true;
  final _sheetSearchController = TextEditingController();

  // Types
  String _selectedType1 = 'normal';
  String? _selectedType2;

  // Relation
  String _relationType = 'new'; // 'new', 'variant', 'evolution', 'mega', 'related'
  String? _relationTarget;
  String? _variantOf;
  String? _evolvesFrom;
  String? _evolvesTo;
  bool _isVariant = false;
  final _relationMethodController = TextEditingController();
  final _relationToMethodController = TextEditingController();
  final _targetTotalController = TextEditingController();
  int? _targetTotal;
  final Map<String, TextEditingController> _statControllers = {};
  List<String> _availableTargets = [];
  bool _isLoadingTargets = true;
  int _genderRate = -1;

  // Stats
  final Map<String, int> _stats = {
    'hp': 60,
    'attack': 60,
    'defense': 60,
    'special-attack': 60,
    'special-defense': 60,
    'speed': 60,
  };

  // Image
  String? _artworkPath;
  List<String> _uploadedImages = [];
  bool _isPickingImage = false;

  final List<String> _typesList = [
    'normal', 'fire', 'water', 'electric', 'grass', 'ice',
    'fighting', 'poison', 'ground', 'flying', 'psychic', 'bug',
    'rock', 'ghost', 'dragon', 'dark', 'steel', 'fairy',
  ];

  @override
  void initState() {
    super.initState();
    _initFields();
    _stats.forEach((key, value) {
      _statControllers[key] = TextEditingController(text: '$value');
    });
    _loadRelationTargets();
    _loadMoves();
    _loadAbilities();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _sheetSearchController.dispose();
    _relationMethodController.dispose();
    _relationToMethodController.dispose();
    _targetTotalController.dispose();
    _statControllers.forEach((_, controller) => controller.dispose());
    super.dispose();
  }

  void _initFields() {
    final p = widget.fakemonToEdit;
    if (p != null) {
      _nameController.text = p.name;
      _descController.text = p.customDescription ?? '';
      _heightController.text = (p.height / 10).toString();
      _weightController.text = (p.weight / 10).toString();
      
      if (p.abilities.isNotEmpty) _selectedAbility1 = p.abilities[0];
      if (p.abilities.length > 1) _selectedAbility2 = p.abilities[1];
      if (p.abilities.length > 2) _selectedHiddenAbility = p.abilities[2];

      _selectedMoves = List<String>.from(p.moves);
      _selectedType1 = p.types.isNotEmpty ? p.types[0] : 'normal';
      _selectedType2 = p.types.length > 1 ? p.types[1] : null;

      _relationType = p.customRelationType ?? 'new';
      _relationTarget = p.customRelationTarget;
      _variantOf = p.effectiveVariantOf;
      _evolvesFrom = p.effectiveEvolvesFrom;
      _evolvesTo = p.effectiveEvolvesTo;
      _isVariant = _variantOf != null && _variantOf!.isNotEmpty && _relationType == 'evolution';
      _relationMethodController.text = p.effectiveEvolvesFromMethod ?? p.customRelationMethod ?? '';
      _relationToMethodController.text = p.effectiveEvolvesToMethod ?? '';

      p.stats.forEach((key, value) {
        if (_stats.containsKey(key)) {
          _stats[key] = value;
        }
      });

      _genderRate = p.genderRate;
      _artworkPath = p.artworkUrl;
      _uploadedImages = List<String>.from(p.customImages);
      if (_artworkPath != null && _artworkPath!.isNotEmpty && !_uploadedImages.contains(_artworkPath!)) {
        _uploadedImages.insert(0, _artworkPath!);
      }
    }
  }

  Future<void> _loadRelationTargets() async {
    setState(() => _isLoadingTargets = true);
    try {
      final provider = context.read<PokemonProvider>();
      
      // Ensure background data is loaded
      await provider.searchPokemon('a');
      final dbList = provider.allPokemonList.isNotEmpty ? provider.allPokemonList : await provider.searchPokemon('');
      final List<String> targets = dbList.map((item) => item.displayName).toList();

      // Load custom Pokémon list
      final customList = FakemonStorageService.loadAllFakemon();
      for (final fm in customList) {
        if (widget.fakemonToEdit == null || fm.id != widget.fakemonToEdit!.id) {
          targets.add(fm.displayName);
        }
      }

      // Sort alphabetically
      targets.sort((a, b) => a.compareTo(b));

      setState(() {
        _availableTargets = targets;
        _isLoadingTargets = false;
        // Reset relation target if it's no longer available
        if (_relationTarget != null && !_availableTargets.contains(_relationTarget)) {
          _relationTarget = null;
        }
      });
    } catch (e) {
      setState(() => _isLoadingTargets = false);
    }
  }

  Future<void> _loadMoves() async {
    setState(() => _isLoadingMoves = true);
    try {
      final provider = context.read<PokemonProvider>();
      final moves = await provider.fetchMovesList();
      final customMoves = FakemonStorageService.loadAllCustomMoves();
      final List<String> mList = moves.map((m) => m['name'] as String).toList();
      for (final cm in customMoves) {
        final name = cm['name'] as String;
        if (!mList.contains(name)) {
          mList.add(name);
        }
      }
      mList.sort();
      setState(() {
        _allMoves = mList;
        _isLoadingMoves = false;
      });
    } catch (e) {
      setState(() => _isLoadingMoves = false);
    }
  }

  Future<void> _loadAbilities() async {
    setState(() => _isLoadingAbilities = true);
    try {
      final list = await PokeApiService().fetchAbilitiesList();
      final customAbils = FakemonStorageService.loadAllCustomAbilities();
      final List<String> abils = list.map((a) => a['name'] as String).toList();
      for (final ca in customAbils) {
        if (!abils.contains(ca['name'])) {
          abils.add(ca['name'] as String);
        }
      }
      abils.sort();
      setState(() {
        _allAbilities = abils;
        _isLoadingAbilities = false;
      });
    } catch (e) {
      setState(() => _isLoadingAbilities = false);
    }
  }

  Future<void> _pickImage() async {
    if (_isPickingImage) return;
    setState(() => _isPickingImage = true);

    try {
      final picker = ImagePicker();
      final List<XFile> images = await picker.pickMultiImage();

      if (images.isNotEmpty) {
        final List<String> paths = [];
        final appDir = await getApplicationDocumentsDirectory();
        for (final image in images) {
          final rawExt = p.extension(image.path).toLowerCase();
          final ext = rawExt.isNotEmpty ? rawExt : '.png';
          final fileName = 'fakemon_artwork_${DateTime.now().millisecondsSinceEpoch}_${paths.length}$ext';
          final savedFile = await File(image.path).copy('${appDir.path}/$fileName');
          paths.add(savedFile.path);
        }

        setState(() {
          _uploadedImages.addAll(paths);
          if (_artworkPath == null || _artworkPath!.isEmpty) {
            _artworkPath = _uploadedImages.first;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to pick images: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      setState(() => _isPickingImage = false);
    }
  }

  void _deleteUploadedImage(String path) {
    setState(() {
      _uploadedImages.remove(path);
      if (_artworkPath == path) {
        if (_uploadedImages.isNotEmpty) {
          _artworkPath = _uploadedImages.first;
        } else {
          _artworkPath = null;
        }
      }
    });
  }

  void _saveFakemon() async {
    if (!_formKey.currentState!.validate()) return;

    final total = _stats.values.fold(0, (a, b) => a + b);
    if (_targetTotal != null && _targetTotal != total) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Base stats total ($total) must match target total ($_targetTotal).'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final name = _nameController.text.trim();
    final desc = _descController.text.trim();
    final heightMeters = double.tryParse(_heightController.text.trim()) ?? 1.0;
    final weightKg = double.tryParse(_weightController.text.trim()) ?? 10.0;
    final relationMethod = _relationMethodController.text.trim();

    // Convert height to decimeters, weight to hectograms
    final heightDecimeters = (heightMeters * 10).round();
    final weightHectograms = (weightKg * 10).round();

    // Abilities list
    final List<String> abilities = [];
    if (_selectedAbility1 != null) abilities.add(_selectedAbility1!);
    if (_selectedAbility2 != null) abilities.add(_selectedAbility2!);
    if (_selectedHiddenAbility != null) abilities.add(_selectedHiddenAbility!);
    if (abilities.isEmpty) abilities.add('none');

    // Determine ID
    int id;
    if (widget.fakemonToEdit != null) {
      id = widget.fakemonToEdit!.id;
    } else {
      id = FakemonStorageService.generateNextId();
    }

    final List<String> types = [_selectedType1];
    if (_selectedType2 != null && _selectedType2 != _selectedType1) {
      types.add(_selectedType2!);
    }

    if (_artworkPath != null && _artworkPath!.isNotEmpty && !_uploadedImages.contains(_artworkPath!)) {
      _uploadedImages.insert(0, _artworkPath!);
    }

    final String? primaryRelationType = _relationType == 'new' ? null : _relationType;

    String? primaryRelationTarget;
    if (_relationType == 'variant') {
      primaryRelationTarget = _variantOf ?? _relationTarget;
    } else if (_relationType == 'evolution') {
      primaryRelationTarget = _evolvesFrom ?? _relationTarget;
    } else if (_relationType == 'mega' || _relationType == 'related') {
      primaryRelationTarget = _relationTarget;
    }

    final newFakemon = Pokemon(
      id: id,
      speciesId: id,
      name: name,
      types: types,
      stats: Map<String, int>.from(_stats),
      spriteUrl: _artworkPath ?? '',
      artworkUrl: _artworkPath ?? '',
      shinyArtworkUrl: null,
      homeArtworkUrl: _artworkPath ?? '',
      abilities: abilities,
      moves: _selectedMoves,
      height: heightDecimeters,
      weight: weightHectograms,
      isCustom: true,
      customRelationType: primaryRelationType,
      customRelationTarget: primaryRelationTarget,
      customRelationMethod: relationMethod.isNotEmpty ? relationMethod : null,
      customVariantOf: _relationType == 'variant'
          ? (_variantOf ?? _relationTarget)
          : (_isVariant ? _variantOf : null),
      customEvolvesFrom: _relationType == 'evolution'
          ? (_evolvesFrom ?? _relationTarget)
          : null,
      customEvolvesFromMethod: _relationType == 'evolution' && relationMethod.isNotEmpty ? relationMethod : null,
      customEvolvesTo: _relationType == 'evolution' ? _evolvesTo : null,
      customEvolvesToMethod: _relationType == 'evolution' && _relationToMethodController.text.trim().isNotEmpty
          ? _relationToMethodController.text.trim()
          : null,
      customDescription: desc.isNotEmpty ? desc : null,
      genderRate: _genderRate,
      customImages: _uploadedImages,
    );

    await FakemonStorageService.saveFakemon(newFakemon);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${newFakemon.displayName} saved successfully!'),
          backgroundColor: AppColors.primary,
        ),
      );
      Navigator.pop(context, true);
    }
  }

  void _showMovesSelectorSheet(Color typeColor) {
    _sheetSearchController.clear();
    final tempSelected = List<String>.from(_selectedMoves);

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.background,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final query = _sheetSearchController.text.trim().toLowerCase();
            final filtered = _allMoves.where((m) => m.toLowerCase().contains(query)).toList();

            return Container(
              padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
              height: MediaQuery.of(context).size.height * 0.75,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Select Moves',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      TextButton(
                        onPressed: () {
                          setSheetState(() {
                            tempSelected.clear();
                          });
                        },
                        child: const Text('Clear All', style: TextStyle(color: Colors.redAccent)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.search, color: Colors.grey),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _sheetSearchController,
                            onChanged: (_) => setSheetState(() {}),
                            style: const TextStyle(color: Colors.white),
                            decoration: const InputDecoration(
                              hintText: 'Search moves...',
                              hintStyle: TextStyle(color: Colors.grey),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (query.isNotEmpty) ...[
                    ListTile(
                      leading: const Icon(Icons.add_circle_outline_rounded, color: Colors.greenAccent),
                      title: Text(
                        'Create custom move: "$query"',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                      onTap: () {
                        _showCustomMoveCreatorDialog(context, query, typeColor, (newMoveName) {
                          setSheetState(() {
                            if (!tempSelected.contains(newMoveName)) {
                              tempSelected.add(newMoveName);
                            }
                          });
                          _loadMoves(); // Refresh background cache
                        });
                      },
                    ),
                    const Divider(color: Colors.white24),
                  ],
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final move = filtered[index];
                        final isSelected = tempSelected.contains(move);

                        return CheckboxListTile(
                          title: Text(
                            move.replaceAll('-', ' ').toUpperCase(),
                            style: const TextStyle(color: Colors.white, fontSize: 14),
                          ),
                          value: isSelected,
                          activeColor: typeColor,
                          onChanged: (val) {
                            setSheetState(() {
                              if (val == true) {
                                tempSelected.add(move);
                              } else {
                                tempSelected.remove(move);
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: typeColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () {
                        setState(() {
                          _selectedMoves = List.from(tempSelected);
                        });
                        Navigator.pop(context);
                      },
                      child: const Text('Done', style: TextStyle(fontWeight: FontWeight.bold)),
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

  void _showCustomMoveCreatorDialog(BuildContext context, String initialName, Color typeColor, void Function(String) onCreated) {
    final nameController = TextEditingController(text: initialName);
    final descController = TextEditingController();
    final powerController = TextEditingController();
    final accuracyController = TextEditingController();
    final ppController = TextEditingController(text: '10');
    String selectedType = 'normal';
    String selectedClass = 'physical';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: AppColors.surface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Text('Create Custom Move', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Move Name',
                        labelStyle: TextStyle(color: Colors.grey),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedType,
                      dropdownColor: AppColors.surface,
                      decoration: const InputDecoration(
                        labelText: 'Type',
                        labelStyle: TextStyle(color: Colors.grey),
                      ),
                      items: _typesList.map((t) => DropdownMenuItem(value: t, child: Text(t.toUpperCase(), style: const TextStyle(color: Colors.white)))).toList(),
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selectedType = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedClass,
                      dropdownColor: AppColors.surface,
                      decoration: const InputDecoration(
                        labelText: 'Damage Class',
                        labelStyle: TextStyle(color: Colors.grey),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'physical', child: Text('Physical', style: TextStyle(color: Colors.white))),
                        DropdownMenuItem(value: 'special', child: Text('Special', style: TextStyle(color: Colors.white))),
                        DropdownMenuItem(value: 'status', child: Text('Status', style: TextStyle(color: Colors.white))),
                      ],
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selectedClass = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: powerController,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(color: Colors.white),
                            decoration: const InputDecoration(
                              labelText: 'Power',
                              labelStyle: TextStyle(color: Colors.grey),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: accuracyController,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(color: Colors.white),
                            decoration: const InputDecoration(
                              labelText: 'Accuracy',
                              labelStyle: TextStyle(color: Colors.grey),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: ppController,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(color: Colors.white),
                            decoration: const InputDecoration(
                              labelText: 'PP',
                              labelStyle: TextStyle(color: Colors.grey),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descController,
                      style: const TextStyle(color: Colors.white),
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Description / Effect',
                        labelStyle: TextStyle(color: Colors.grey),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: typeColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () async {
                    final name = nameController.text.trim().toLowerCase().replaceAll(' ', '-');
                    if (name.isEmpty) return;

                    final power = int.tryParse(powerController.text.trim());
                    final accuracy = int.tryParse(accuracyController.text.trim());
                    final pp = int.tryParse(ppController.text.trim()) ?? 10;
                    final desc = descController.text.trim();

                    final moveData = {
                      'name': name,
                      'type': selectedType,
                      'damage_class': selectedClass,
                      'power': power,
                      'accuracy': accuracy,
                      'pp': pp,
                      'effect_entries': [
                        {'effect': desc.isNotEmpty ? desc : 'A custom move.'}
                      ],
                    };

                    await FakemonStorageService.saveCustomMove(moveData);
                    onCreated(name);
                    if (context.mounted) Navigator.pop(context);
                  },
                  child: const Text('Create', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showAbilitySelectorSheet(Color typeColor, int positionIndex) {
    final searchController = TextEditingController();
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.background,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final query = searchController.text.trim().toLowerCase();
            final filtered = _allAbilities
                .where((a) => a.toLowerCase().contains(query))
                .toList();

            return Container(
              padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
              height: MediaQuery.of(context).size.height * 0.75,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Select Ability',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.search, color: Colors.grey),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: searchController,
                            onChanged: (_) => setSheetState(() {}),
                            style: const TextStyle(color: Colors.white),
                            decoration: const InputDecoration(
                              hintText: 'Search abilities...',
                              hintStyle: TextStyle(color: Colors.grey),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (query.isNotEmpty) ...[
                    ListTile(
                      leading: const Icon(Icons.add_circle_outline_rounded, color: Colors.greenAccent),
                      title: Text(
                        'Create custom ability: "$query"',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                      onTap: () {
                        _showCustomAbilityCreatorDialog(context, query, typeColor, (newAbilityName) {
                          setState(() {
                            if (positionIndex == 1) _selectedAbility1 = newAbilityName;
                            if (positionIndex == 2) _selectedAbility2 = newAbilityName;
                            if (positionIndex == 3) _selectedHiddenAbility = newAbilityName;
                          });
                          _loadAbilities(); // Refresh background list
                          Navigator.pop(context); // Close search sheet
                        });
                      },
                    ),
                    const Divider(color: Colors.white24),
                  ],
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final ability = filtered[index];
                        final isSelected = (positionIndex == 1 && _selectedAbility1 == ability) ||
                            (positionIndex == 2 && _selectedAbility2 == ability) ||
                            (positionIndex == 3 && _selectedHiddenAbility == ability);

                        return ListTile(
                          title: Text(
                            ability.replaceAll('-', ' ').toUpperCase(),
                            style: TextStyle(
                              color: isSelected ? typeColor : Colors.white,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                          trailing: isSelected ? Icon(Icons.check, color: typeColor) : null,
                          onTap: () {
                            setState(() {
                              if (positionIndex == 1) _selectedAbility1 = ability;
                              if (positionIndex == 2) _selectedAbility2 = ability;
                              if (positionIndex == 3) _selectedHiddenAbility = ability;
                            });
                            Navigator.pop(context);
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

  void _showCustomAbilityCreatorDialog(BuildContext context, String initialName, Color typeColor, void Function(String) onCreated) {
    final nameController = TextEditingController(text: initialName);
    final descController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Create Custom Ability', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Ability Name',
                  labelStyle: TextStyle(color: Colors.grey),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descController,
                style: const TextStyle(color: Colors.white),
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Description / Effect',
                  labelStyle: TextStyle(color: Colors.grey),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: typeColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () async {
                final name = nameController.text.trim().toLowerCase().replaceAll(' ', '-');
                if (name.isEmpty) return;
                final desc = descController.text.trim();

                final abilityData = {
                  'name': name,
                  'description': desc.isNotEmpty ? desc : 'A custom ability.',
                  'effect_entries': [
                    {'effect': desc.isNotEmpty ? desc : 'A custom ability.'}
                  ],
                };

                await FakemonStorageService.saveCustomAbility(abilityData);
                onCreated(name);
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Create', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _onRelationTargetSelected(String targetDisplayName) async {
    setState(() => _isLoadingTargets = true);
    try {
      final provider = context.read<PokemonProvider>();
      
      final customList = FakemonStorageService.loadAllFakemon();
      Pokemon? customMatch;
      for (final fm in customList) {
        if (fm.displayName == targetDisplayName) {
          customMatch = fm;
          break;
        }
      }

      Pokemon pokemon;
      int genderRate = -1;

      if (customMatch != null) {
        pokemon = customMatch;
        genderRate = customMatch.genderRate;
      } else {
        final dbList = provider.allPokemonList.isNotEmpty ? provider.allPokemonList : await provider.searchPokemon('');
        PokemonListItem? officialMatch;
        for (final item in dbList) {
          if (item.displayName == targetDisplayName) {
            officialMatch = item;
            break;
          }
        }

        if (officialMatch != null) {
          pokemon = await provider.fetchPokemonDetail(officialMatch.id);
          final species = await provider.fetchPokemonSpecies(pokemon.speciesId);
          genderRate = species.genderRate;
        } else {
          setState(() => _isLoadingTargets = false);
          return;
        }
      }

      setState(() {
        _relationTarget = targetDisplayName;
        
        // Smart Autofill: only overwrite if set to default 'normal' with no secondary type
        if (_selectedType1 == 'normal' && _selectedType2 == null) {
          _selectedType1 = pokemon.types.isNotEmpty ? pokemon.types[0] : 'normal';
          _selectedType2 = pokemon.types.length > 1 ? pokemon.types[1] : null;
        }
        
        // Only overwrite if empty
        if (_heightController.text.trim().isEmpty) {
          _heightController.text = (pokemon.height / 10).toString();
        }
        if (_weightController.text.trim().isEmpty) {
          _weightController.text = (pokemon.weight / 10).toString();
        }

        // Only overwrite if null
        if (_selectedAbility1 == null && pokemon.abilities.isNotEmpty) {
          _selectedAbility1 = pokemon.abilities[0];
        }
        if (_selectedAbility2 == null && pokemon.abilities.length > 1) {
          _selectedAbility2 = pokemon.abilities[1];
        }
        if (_selectedHiddenAbility == null && pokemon.abilities.length > 2) {
          _selectedHiddenAbility = pokemon.abilities[2];
        }

        // Only overwrite if moves list is empty
        if (_selectedMoves.isEmpty) {
          _selectedMoves = List<String>.from(pokemon.moves);
        }

        // Only overwrite if stat is default (60) or controller is empty
        pokemon.stats.forEach((key, value) {
          if (_stats.containsKey(key)) {
            final currentText = _statControllers[key]?.text.trim();
            if (currentText == null || currentText.isEmpty || currentText == '60') {
              _stats[key] = value;
              _statControllers[key]?.text = '$value';
            }
          }
        });

        // Only overwrite gender rate if it's default (-1)
        if (_genderRate == -1) {
          _genderRate = genderRate;
        }
        
        _isLoadingTargets = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Auto-filled information from $targetDisplayName'),
            backgroundColor: AppColors.primary,
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      setState(() => _isLoadingTargets = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load Pokémon details: $e'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _showRelationTargetSelector(Color typeColor, {void Function(String target)? onSelected}) {
    final searchController = TextEditingController();
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.background,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final query = searchController.text.trim().toLowerCase();
            final filtered = _availableTargets
                .where((t) => t.toLowerCase().contains(query))
                .toList();

            return Container(
              padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
              height: MediaQuery.of(context).size.height * 0.75,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Select Target Pokémon',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.search, color: Colors.grey),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: searchController,
                            onChanged: (_) => setSheetState(() {}),
                            style: const TextStyle(color: Colors.white),
                            decoration: const InputDecoration(
                              hintText: 'Search Pokémon by name...',
                              hintStyle: TextStyle(color: Colors.grey),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final target = filtered[index];
                        final isSelected = _relationTarget == target || _variantOf == target || _evolvesFrom == target;

                        return ListTile(
                          title: Text(
                            target,
                            style: TextStyle(
                              color: isSelected ? typeColor : Colors.white,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                          trailing: isSelected ? Icon(Icons.check, color: typeColor) : null,
                          onTap: () {
                            Navigator.pop(context);
                            if (onSelected != null) {
                              onSelected(target);
                            }
                            _onRelationTargetSelected(target);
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

  @override
  Widget build(BuildContext context) {
    final typeColor = TypeColors.getColor(_selectedType1);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(widget.fakemonToEdit != null ? 'Edit Fakemon' : 'Create Fakemon'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.check_rounded, color: AppColors.accent, size: 28),
            tooltip: 'Save Pokémon',
            onPressed: _saveFakemon,
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image Upload Card
              _buildImageSection(typeColor),
              const SizedBox(height: 24),

              // General Info Card
              _buildGeneralSection(),
              const SizedBox(height: 24),

              // Custom Relations Card
              _buildRelationSection(typeColor),
              const SizedBox(height: 24),

              // Abilities and Moves
              _buildAbilitiesMovesSection(typeColor),
              const SizedBox(height: 24),

              // Stats Sliders Card
              _buildStatsSection(typeColor),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImageSection(Color typeColor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey[850]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Pokémon Artwork (Optional)',
              style: TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                color: Colors.black12,
                shape: BoxShape.circle,
                border: Border.all(
                  color: _artworkPath != null ? typeColor : Colors.grey[800]!,
                  width: 2,
                ),
                gradient: RadialGradient(
                  colors: [
                    typeColor.withValues(alpha: 0.1),
                    typeColor.withValues(alpha: 0.01),
                  ],
                ),
              ),
              child: _artworkPath != null
                  ? ClipOval(
                      child: Image.file(
                        File(_artworkPath!),
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) => const Icon(Icons.catching_pokemon, size: 64, color: Colors.grey),
                      ),
                    )
                  : const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.camera_alt_outlined, size: 36, color: Colors.grey),
                        SizedBox(height: 4),
                        Text('No Image Selected', style: TextStyle(color: Colors.grey, fontSize: 10, fontWeight: FontWeight.bold)),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Uploaded Images (First is default, tap to set default)',
            style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 90,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _uploadedImages.length + 1,
              itemBuilder: (context, index) {
                if (index == _uploadedImages.length) {
                  // Add button
                  return GestureDetector(
                    onTap: _pickImage,
                    child: Container(
                      width: 70,
                      margin: const EdgeInsets.only(right: 8, top: 4, bottom: 4),
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey[800]!),
                      ),
                      child: const Icon(Icons.add_a_photo_outlined, color: Colors.grey, size: 24),
                    ),
                  );
                }
                
                final imgPath = _uploadedImages[index];
                final isPrimary = _artworkPath == imgPath;
                
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _artworkPath = imgPath;
                    });
                  },
                  child: Container(
                    width: 70,
                    margin: const EdgeInsets.only(right: 8, top: 4, bottom: 4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isPrimary ? typeColor : Colors.grey[800]!,
                        width: isPrimary ? 2 : 1,
                      ),
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: double.infinity,
                            height: double.infinity,
                            child: Image.file(
                              File(imgPath),
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(Icons.catching_pokemon, color: Colors.grey),
                            ),
                          ),
                        ),
                        if (isPrimary)
                          Positioned(
                            top: -4,
                            left: -4,
                            child: Container(
                              padding: const EdgeInsets.all(1),
                              decoration: BoxDecoration(
                                color: typeColor,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.star_rounded, color: Colors.white, size: 10),
                            ),
                          ),
                        Positioned(
                          top: -6,
                          right: -6,
                          child: GestureDetector(
                            onTap: () => _deleteUploadedImage(imgPath),
                            child: Container(
                              padding: const EdgeInsets.all(1),
                              decoration: const BoxDecoration(
                                color: Colors.redAccent,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.close_rounded, color: Colors.white, size: 12),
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
    );
  }

  Widget _buildGeneralSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey[850]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'General Information',
            style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          // Name field
          TextFormField(
            controller: _nameController,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              labelText: 'Pokémon Name',
              labelStyle: const TextStyle(color: Colors.grey),
              filled: true,
              fillColor: const Color(0xFF131322),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter a name';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          // Types dropdowns
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedType1,
                  decoration: InputDecoration(
                    labelText: 'Type 1',
                    labelStyle: const TextStyle(color: Colors.grey),
                    filled: true,
                    fillColor: const Color(0xFF131322),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                  dropdownColor: AppColors.surface,
                  items: _typesList.map((type) {
                    return DropdownMenuItem<String>(
                      value: type,
                      child: Text(type[0].toUpperCase() + type.substring(1), style: const TextStyle(color: Colors.white)),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedType1 = val;
                      });
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedType2,
                  decoration: InputDecoration(
                    labelText: 'Type 2 (Optional)',
                    labelStyle: const TextStyle(color: Colors.grey),
                    filled: true,
                    fillColor: const Color(0xFF131322),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                  dropdownColor: AppColors.surface,
                  items: [
                    const DropdownMenuItem<String>(
                      value: null,
                      child: Text('None', style: TextStyle(color: Colors.grey)),
                    ),
                    ..._typesList.map((type) {
                      return DropdownMenuItem<String>(
                        value: type,
                        child: Text(type[0].toUpperCase() + type.substring(1), style: const TextStyle(color: Colors.white)),
                      );
                    }),
                  ],
                  onChanged: (val) {
                    setState(() {
                      _selectedType2 = val;
                    });
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Physical parameters
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _heightController,
                  style: const TextStyle(color: Colors.white),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Height (m)',
                    labelStyle: const TextStyle(color: Colors.grey),
                    filled: true,
                    fillColor: const Color(0xFF131322),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _weightController,
                  style: const TextStyle(color: Colors.white),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Weight (kg)',
                    labelStyle: const TextStyle(color: Colors.grey),
                    filled: true,
                    fillColor: const Color(0xFF131322),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Description
          TextFormField(
            controller: _descController,
            style: const TextStyle(color: Colors.white),
            maxLines: 3,
            decoration: InputDecoration(
              labelText: 'Flavor Text / Description',
              labelStyle: const TextStyle(color: Colors.grey),
              filled: true,
              fillColor: const Color(0xFF131322),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 16),
          // Gender Ratio
          DropdownButtonFormField<int>(
            initialValue: _genderRate,
            decoration: InputDecoration(
              labelText: 'Gender Ratio',
              labelStyle: const TextStyle(color: Colors.grey),
              filled: true,
              fillColor: const Color(0xFF131322),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
            dropdownColor: AppColors.surface,
            items: const [
              DropdownMenuItem<int>(value: -1, child: Text('Genderless', style: TextStyle(color: Colors.white))),
              DropdownMenuItem<int>(value: 4, child: Text('50% Male / 50% Female', style: TextStyle(color: Colors.white))),
              DropdownMenuItem<int>(value: 0, child: Text('100% Male', style: TextStyle(color: Colors.white))),
              DropdownMenuItem<int>(value: 8, child: Text('100% Female', style: TextStyle(color: Colors.white))),
              DropdownMenuItem<int>(value: 2, child: Text('75% Male / 25% Female', style: TextStyle(color: Colors.white))),
              DropdownMenuItem<int>(value: 6, child: Text('25% Male / 75% Female', style: TextStyle(color: Colors.white))),
              DropdownMenuItem<int>(value: 1, child: Text('87.5% Male / 12.5% Female', style: TextStyle(color: Colors.white))),
              DropdownMenuItem<int>(value: 7, child: Text('12.5% Male / 87.5% Female', style: TextStyle(color: Colors.white))),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() {
                  _genderRate = val;
                });
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRelationSection(Color typeColor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey[850]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Relationship & Forms',
            style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          const Text(
            'Specify whether this is a standalone Pokémon, regional variant, evolution stage, mega evolution, or related form.',
            style: TextStyle(color: Colors.grey, fontSize: 11),
          ),
          const SizedBox(height: 16),

          // Relation Type Selector Dropdown
          DropdownButtonFormField<String>(
            initialValue: _relationType,
            dropdownColor: const Color(0xFF1E1E2E),
            decoration: InputDecoration(
              labelText: 'Relationship Type',
              labelStyle: const TextStyle(color: Colors.grey, fontSize: 12),
              filled: true,
              fillColor: const Color(0xFF131322),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            ),
            items: const [
              DropdownMenuItem(value: 'new', child: Text('Completely New Pokémon', style: TextStyle(color: Colors.white))),
              DropdownMenuItem(value: 'variant', child: Text('Regional Form / Variant', style: TextStyle(color: Colors.white))),
              DropdownMenuItem(value: 'evolution', child: Text('Evolution Stage (Evolves From...)', style: TextStyle(color: Colors.white))),
              DropdownMenuItem(value: 'mega', child: Text('Mega Evolution', style: TextStyle(color: Colors.white))),
              DropdownMenuItem(value: 'related', child: Text('Related Form', style: TextStyle(color: Colors.white))),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() {
                  _relationType = val;
                  if (val == 'new') {
                    _relationTarget = null;
                    _variantOf = null;
                    _evolvesFrom = null;
                    _isVariant = false;
                  }
                });
              }
            },
          ),
          const SizedBox(height: 16),

          // 1. Completely New
          if (_relationType == 'new') ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF131322),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'This is a standalone original Pokémon with no base species or evolution requirements.',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
          ],

          // 2. Regional Variant
          if (_relationType == 'variant') ...[
            const Text(
              'Base Pokémon species (e.g. Gyarados for Alolan Gyarados):',
              style: TextStyle(color: Colors.grey, fontSize: 11),
            ),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: _isLoadingTargets ? null : () => _showRelationTargetSelector(
                typeColor,
                onSelected: (target) {
                  setState(() {
                    _relationTarget = target;
                    _variantOf = target;
                  });
                },
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF131322),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey[800]!),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _isLoadingTargets ? 'Loading Pokémon list...' : ((_variantOf ?? _relationTarget) ?? 'Select Base Species...'),
                      style: TextStyle(
                        color: (_variantOf ?? _relationTarget) != null ? Colors.white : Colors.grey,
                        fontSize: 14,
                        fontWeight: (_variantOf ?? _relationTarget) != null ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    _isLoadingTargets
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.arrow_drop_down, color: Colors.grey),
                  ],
                ),
              ),
            ),
          ],

          // 3. Evolution Stage (Previous evolution, Next evolution, and optional Regional Variant)
          if (_relationType == 'evolution') ...[
            // 3a. Evolves FROM
            const Text(
              'Parent / Previous Evolution (e.g. Alolan Magikarp or Baby Lapras):',
              style: TextStyle(color: Colors.grey, fontSize: 11),
            ),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: _isLoadingTargets ? null : () => _showRelationTargetSelector(
                typeColor,
                onSelected: (target) {
                  setState(() {
                    _relationTarget = target;
                    _evolvesFrom = target;
                  });
                },
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF131322),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey[800]!),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _isLoadingTargets ? 'Loading Pokémon list...' : ((_evolvesFrom ?? _relationTarget) ?? 'Select Parent / Previous Evolution...'),
                      style: TextStyle(
                        color: (_evolvesFrom ?? _relationTarget) != null ? Colors.white : Colors.grey,
                        fontSize: 14,
                        fontWeight: (_evolvesFrom ?? _relationTarget) != null ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    _isLoadingTargets
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.arrow_drop_down, color: Colors.grey),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _relationMethodController,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Trigger to Evolve FROM Parent (e.g. Level 20, High Friendship)',
                labelStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                filled: true,
                fillColor: const Color(0xFF131322),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 16),

            // 3b. Evolves INTO (Next Evolution / Baby evolution link)
            const Text(
              'Next Evolution / Evolves INTO (e.g. Lapras):',
              style: TextStyle(color: Colors.grey, fontSize: 11),
            ),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: _isLoadingTargets ? null : () => _showRelationTargetSelector(
                typeColor,
                onSelected: (target) {
                  setState(() {
                    _evolvesTo = target;
                  });
                },
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF131322),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey[800]!),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _isLoadingTargets ? 'Loading Pokémon list...' : (_evolvesTo ?? 'Select Next Evolution / Evolves INTO...'),
                      style: TextStyle(
                        color: _evolvesTo != null ? Colors.white : Colors.grey,
                        fontSize: 14,
                        fontWeight: _evolvesTo != null ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    _isLoadingTargets
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.arrow_drop_down, color: Colors.grey),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _relationToMethodController,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Trigger to Evolve INTO Next Stage (e.g. Level 30, Water Stone)',
                labelStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                filled: true,
                fillColor: const Color(0xFF131322),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 16),

            // Optional Regional Form toggle for Evolution Stage
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF131322),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _isVariant ? AppColors.accent.withValues(alpha: 0.5) : Colors.grey[850]!,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.public_rounded, color: _isVariant ? AppColors.accent : Colors.grey, size: 18),
                          const SizedBox(width: 8),
                          const Text(
                            'Also a Regional Form of a Base Species?',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ],
                      ),
                      Switch(
                        value: _isVariant,
                        activeThumbColor: AppColors.accent,
                        onChanged: (val) {
                          setState(() {
                            _isVariant = val;
                            if (!val) _variantOf = null;
                          });
                        },
                      ),
                    ],
                  ),
                  if (_isVariant) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Base Pokémon Species (e.g. Gyarados for Alolan Gyarados):',
                      style: TextStyle(color: Colors.grey, fontSize: 11),
                    ),
                    const SizedBox(height: 6),
                    GestureDetector(
                      onTap: _isLoadingTargets ? null : () => _showRelationTargetSelector(
                        typeColor,
                        onSelected: (target) {
                          setState(() {
                            _variantOf = target;
                          });
                        },
                      ),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey[800]!),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _isLoadingTargets ? 'Loading Pokémon list...' : (_variantOf ?? 'Select Base Species...'),
                              style: TextStyle(
                                color: _variantOf != null ? Colors.white : Colors.grey,
                                fontSize: 14,
                                fontWeight: _variantOf != null ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                            _isLoadingTargets
                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.arrow_drop_down, color: Colors.grey),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],

          // 4. Mega Evolution
          if (_relationType == 'mega') ...[
            const Text(
              'Base Pokémon to Mega Evolve (e.g. Charizard for Mega Charizard X):',
              style: TextStyle(color: Colors.grey, fontSize: 11),
            ),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: _isLoadingTargets ? null : () => _showRelationTargetSelector(
                typeColor,
                onSelected: (target) {
                  setState(() {
                    _relationTarget = target;
                  });
                },
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF131322),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey[800]!),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _isLoadingTargets ? 'Loading Pokémon list...' : (_relationTarget ?? 'Select Base Pokémon...'),
                      style: TextStyle(
                        color: _relationTarget != null ? Colors.white : Colors.grey,
                        fontSize: 14,
                        fontWeight: _relationTarget != null ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    _isLoadingTargets
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.arrow_drop_down, color: Colors.grey),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _relationMethodController,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Mega Stone / Trigger Item (e.g. Charizardite X)',
                labelStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                filled: true,
                fillColor: const Color(0xFF131322),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
          ],

          // 5. Related Form
          if (_relationType == 'related') ...[
            const Text(
              'Related Base Pokémon (e.g. Greninja for Ash-Greninja):',
              style: TextStyle(color: Colors.grey, fontSize: 11),
            ),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: _isLoadingTargets ? null : () => _showRelationTargetSelector(
                typeColor,
                onSelected: (target) {
                  setState(() {
                    _relationTarget = target;
                  });
                },
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF131322),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey[800]!),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _isLoadingTargets ? 'Loading Pokémon list...' : (_relationTarget ?? 'Select Related Base Pokémon...'),
                      style: TextStyle(
                        color: _relationTarget != null ? Colors.white : Colors.grey,
                        fontSize: 14,
                        fontWeight: _relationTarget != null ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    _isLoadingTargets
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.arrow_drop_down, color: Colors.grey),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _relationMethodController,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Form Description / Note (e.g. Battle Bond Form)',
                labelStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                filled: true,
                fillColor: const Color(0xFF131322),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAbilitiesMovesSection(Color typeColor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey[850]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Abilities & Moves',
            style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          // Primary Ability Selector
          const Text(
            'Primary Ability',
            style: TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          _isLoadingAbilities
              ? const SizedBox(height: 48, child: Center(child: CircularProgressIndicator()))
              : GestureDetector(
                  onTap: () => _showAbilitySelectorSheet(typeColor, 1),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131322),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey[850]!),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _selectedAbility1 != null ? _selectedAbility1!.replaceAll('-', ' ').toUpperCase() : 'Select Primary Ability...',
                          style: TextStyle(
                            color: _selectedAbility1 != null ? Colors.white : Colors.grey,
                            fontSize: 14,
                          ),
                        ),
                        const Icon(Icons.arrow_drop_down, color: Colors.grey),
                      ],
                    ),
                  ),
                ),
          const SizedBox(height: 12),
          // Secondary Ability Selector
          const Text(
            'Secondary Ability (Optional)',
            style: TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          _isLoadingAbilities
              ? const SizedBox(height: 48, child: Center(child: CircularProgressIndicator()))
              : GestureDetector(
                  onTap: () => _showAbilitySelectorSheet(typeColor, 2),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131322),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey[850]!),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _selectedAbility2 != null ? _selectedAbility2!.replaceAll('-', ' ').toUpperCase() : 'None / Select Secondary Ability...',
                          style: TextStyle(
                            color: _selectedAbility2 != null ? Colors.white : Colors.grey,
                            fontSize: 14,
                          ),
                        ),
                        Row(
                          children: [
                            if (_selectedAbility2 != null)
                              IconButton(
                                icon: const Icon(Icons.clear, size: 16, color: Colors.redAccent),
                                constraints: const BoxConstraints(),
                                padding: EdgeInsets.zero,
                                onPressed: () => setState(() => _selectedAbility2 = null),
                              ),
                            const Icon(Icons.arrow_drop_down, color: Colors.grey),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
          const SizedBox(height: 12),
          // Hidden Ability Selector
          const Text(
            'Hidden Ability (Optional)',
            style: TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          _isLoadingAbilities
              ? const SizedBox(height: 48, child: Center(child: CircularProgressIndicator()))
              : GestureDetector(
                  onTap: () => _showAbilitySelectorSheet(typeColor, 3),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131322),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey[850]!),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _selectedHiddenAbility != null ? _selectedHiddenAbility!.replaceAll('-', ' ').toUpperCase() : 'None / Select Hidden Ability...',
                          style: TextStyle(
                            color: _selectedHiddenAbility != null ? Colors.white : Colors.grey,
                            fontSize: 14,
                          ),
                        ),
                        Row(
                          children: [
                            if (_selectedHiddenAbility != null)
                              IconButton(
                                icon: const Icon(Icons.clear, size: 16, color: Colors.redAccent),
                                constraints: const BoxConstraints(),
                                padding: EdgeInsets.zero,
                                onPressed: () => setState(() => _selectedHiddenAbility = null),
                              ),
                            const Icon(Icons.arrow_drop_down, color: Colors.grey),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
          const SizedBox(height: 20),
          const Text(
            'Pokémon Moves',
            style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          _isLoadingMoves
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: typeColor.withValues(alpha: 0.15),
                        foregroundColor: typeColor,
                        side: BorderSide(color: typeColor.withValues(alpha: 0.4)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add / Edit Moves', style: TextStyle(fontWeight: FontWeight.bold)),
                      onPressed: () => _showMovesSelectorSheet(typeColor),
                    ),
                    if (_selectedMoves.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _selectedMoves.map((m) {
                          return Chip(
                            backgroundColor: const Color(0xFF131322),
                            label: Text(
                              m.replaceAll('-', ' ').toUpperCase(),
                              style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                            side: BorderSide(color: typeColor.withValues(alpha: 0.3)),
                            deleteIcon: const Icon(Icons.close, size: 12, color: Colors.redAccent),
                            onDeleted: () {
                              setState(() {
                                _selectedMoves.remove(m);
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ] else ...[
                      const SizedBox(height: 8),
                      Text(
                        'No moves selected yet. Tap above to add moves.',
                        style: TextStyle(color: Colors.grey[500], fontSize: 12, fontStyle: FontStyle.italic),
                      ),
                    ],
                  ],
                ),
        ],
      ),
    );
  }

  Widget _buildStatsSection(Color typeColor) {
    final statKeys = {
      'hp': 'HP',
      'attack': 'Attack',
      'defense': 'Defense',
      'special-attack': 'Sp. Atk',
      'special-defense': 'Sp. Def',
      'speed': 'Speed',
    };

    final total = _stats.values.fold(0, (a, b) => a + b);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey[850]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Base Stats',
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: typeColor.withValues(alpha: 0.15),
                  border: Border.all(color: typeColor.withValues(alpha: 0.4)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      'Total: ',
                      style: TextStyle(color: typeColor.withValues(alpha: 0.7), fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(
                      width: 36,
                      height: 20,
                      child: TextFormField(
                        controller: _targetTotalController,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: typeColor, fontSize: 12, fontWeight: FontWeight.bold),
                        decoration: InputDecoration(
                          contentPadding: EdgeInsets.zero,
                          hintText: '$total',
                          hintStyle: TextStyle(color: typeColor.withValues(alpha: 0.5), fontSize: 12, fontWeight: FontWeight.bold),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                        onChanged: (val) {
                          setState(() {
                            _targetTotal = int.tryParse(val.trim());
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_targetTotal != null) ...[
            const SizedBox(height: 12),
            Builder(
              builder: (context) {
                final diff = _targetTotal! - total;
                String text;
                Color textColor;
                if (diff > 0) {
                  text = '$diff points remaining (Current: $total / Target: $_targetTotal)';
                  textColor = Colors.greenAccent;
                } else if (diff < 0) {
                  text = 'Over target by ${diff.abs()} points (Current: $total / Target: $_targetTotal)';
                  textColor = Colors.redAccent;
                } else {
                  text = 'Target reached exactly! ($total / $_targetTotal)';
                  textColor = Colors.green;
                }
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: textColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: textColor.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        diff == 0 ? Icons.check_circle_outline : Icons.info_outline,
                        color: textColor,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        text,
                        style: TextStyle(color: textColor, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 12),
          ...statKeys.entries.map((e) {
            final key = e.key;
            final label = e.value;
            final val = _stats[key] ?? 60;

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 70,
                    child: Text(
                      label,
                      style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: typeColor,
                        inactiveTrackColor: Colors.black26,
                        thumbColor: typeColor,
                        overlayColor: typeColor.withValues(alpha: 0.2),
                      ),
                      child: Slider(
                        value: val.toDouble(),
                        min: 0,
                        max: 255,
                        divisions: 255,
                        label: '$val',
                        onChanged: (newVal) {
                          int rounded = newVal.round();
                          if (_targetTotal != null) {
                            final otherStatsSum = total - (_stats[key] ?? 0);
                            final remaining = _targetTotal! - otherStatsSum;
                            rounded = rounded.clamp(0, remaining);
                          }
                          setState(() {
                            _stats[key] = rounded;
                            _statControllers[key]?.text = '$rounded';
                          });
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 48,
                    height: 32,
                    child: TextFormField(
                      key: ValueKey(key),
                      controller: _statControllers[key],
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                      decoration: InputDecoration(
                        contentPadding: EdgeInsets.zero,
                        filled: true,
                        fillColor: const Color(0xFF131322),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onChanged: (newValStr) {
                        final valStr = newValStr.trim();
                        if (valStr.isEmpty) {
                          setState(() {
                            _stats[key] = 0;
                          });
                          return;
                        }
                        int? parsed = int.tryParse(valStr);
                        if (parsed != null) {
                          if (parsed < 0) parsed = 0;
                          if (parsed > 255) parsed = 255;
                          int allowedVal = parsed;
                          if (_targetTotal != null) {
                            final otherStatsSum = total - (_stats[key] ?? 0);
                            final remaining = _targetTotal! - otherStatsSum;
                            allowedVal = parsed.clamp(0, remaining);
                          }
                          setState(() {
                            _stats[key] = allowedVal;
                            if (allowedVal != parsed || valStr != '$allowedVal') {
                              _statControllers[key]?.text = '$allowedVal';
                              _statControllers[key]?.selection = TextSelection.fromPosition(
                                TextPosition(offset: _statControllers[key]!.text.length),
                              );
                            }
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
