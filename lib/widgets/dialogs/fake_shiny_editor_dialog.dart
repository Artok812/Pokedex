import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../models/fake_shiny_entry.dart';
import '../../models/pokemon.dart';
import '../../providers/pokemon_provider.dart';
import '../../services/fakemon_storage_service.dart';
import '../../utils/app_colors.dart';

class FakeShinyEditorDialog extends StatefulWidget {
  final FakeShinyEntry? initialEntry;

  const FakeShinyEditorDialog({super.key, this.initialEntry});

  @override
  State<FakeShinyEditorDialog> createState() => _FakeShinyEditorDialogState();
}

class _FakeShinyEditorDialogState extends State<FakeShinyEditorDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  int? _selectedPokemonId;
  String? _selectedPokemonName;
  bool _hideOfficialShiny = false;
  // Contains fake shiny file paths and optionally FakeShinyEntry.officialShinyToken
  // to represent the exact user-defined order (official non-shiny art is never included).
  List<String> _orderedItems = [];
  final Map<String, String> _imageLabels = {};
  bool _isLoadingList = false;
  bool _isSaving = false;
  String _searchQuery = '';

  bool get _isEditing => widget.initialEntry != null;

  List<String> get _fakeImages => _orderedItems
      .where((e) => e != FakeShinyEntry.officialShinyToken)
      .toList();

  @override
  void initState() {
    super.initState();
    final initial = widget.initialEntry;
    if (initial != null) {
      _selectedPokemonId = initial.pokemonId;
      _selectedPokemonName = initial.pokemonName;
      _hideOfficialShiny = initial.hideOfficialShiny;
      _orderedItems = List<String>.from(initial.images);
      if (!_hideOfficialShiny) {
        final idx = initial.officialShinyIndex.clamp(0, _orderedItems.length);
        _orderedItems.insert(idx, FakeShinyEntry.officialShinyToken);
      }
    } else {
      _ensureOfficialPokemonLoaded();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _ensureOfficialPokemonLoaded() async {
    final provider = context.read<PokemonProvider>();
    if (provider.allPokemonList.any((p) => p.id > 0)) return;
    setState(() => _isLoadingList = true);
    try {
      await provider.searchPokemon('');
    } catch (_) {}
    if (mounted) {
      setState(() => _isLoadingList = false);
    }
  }

  void _selectPokemon(PokemonListItem item) {
    final existing = FakemonStorageService.getFakeShinyEntry(item.id);
    setState(() {
      _selectedPokemonId = item.id;
      _selectedPokemonName = item.name;
      if (existing != null) {
        _hideOfficialShiny = existing.hideOfficialShiny;
        _orderedItems = List<String>.from(existing.images);
        if (!_hideOfficialShiny) {
          final idx = existing.officialShinyIndex.clamp(0, _orderedItems.length);
          _orderedItems.insert(idx, FakeShinyEntry.officialShinyToken);
        }
      } else {
        _hideOfficialShiny = false;
        _orderedItems = [FakeShinyEntry.officialShinyToken];
      }
      _searchQuery = '';
      _searchCtrl.clear();
    });
  }

  void _toggleOfficialShiny(bool hide) {
    setState(() {
      _hideOfficialShiny = hide;
      if (hide) {
        _orderedItems.remove(FakeShinyEntry.officialShinyToken);
      } else if (!_orderedItems.contains(FakeShinyEntry.officialShinyToken)) {
        _orderedItems.insert(0, FakeShinyEntry.officialShinyToken);
      }
    });
  }

  Future<void> _pickImages() async {
    try {
      final picked = await _picker.pickMultiImage();
      if (picked.isEmpty) return;

      final savedPaths = <String>[];
      if (!kIsWeb) {
        final appDir = await getApplicationDocumentsDirectory();
        final dir = Directory(p.join(appDir.path, 'fake_shinies'));
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        const uuid = Uuid();
        for (final file in picked) {
          final ext = p.extension(file.path).isNotEmpty
              ? p.extension(file.path)
              : '.png';
          final targetPath = p.join(dir.path, '${uuid.v4()}$ext');
          await File(file.path).copy(targetPath);
          savedPaths.add(targetPath);
          _imageLabels[targetPath] = file.name.isNotEmpty
              ? file.name
              : p.basename(file.path);
        }
      } else {
        for (final file in picked) {
          savedPaths.add(file.path);
          _imageLabels[file.path] = file.name.isNotEmpty
              ? file.name
              : p.basename(file.path);
        }
      }

      if (!mounted) return;
      setState(() {
        _orderedItems.addAll(savedPaths);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not pick images: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<List<List<String>>> _findDuplicateImageGroups() async {
    final images = _fakeImages;
    if (kIsWeb || images.length < 2) return const [];
    final hashToLabels = <String, List<String>>{};
    for (int i = 0; i < images.length; i++) {
      final path = images[i];
      final file = File(path);
      if (!await file.exists()) continue;
      final bytes = await file.readAsBytes();
      final hash = sha256.convert(bytes).toString();
      final label = _imageLabels[path] ?? 'Image ${i + 1}';
      hashToLabels.putIfAbsent(hash, () => []).add(label);
    }
    return hashToLabels.values.where((group) => group.length > 1).toList();
  }

  Future<bool> _confirmSaveWithDuplicates(List<List<String>> groups) async {
    final lines = groups.map((group) {
      if (group.length == 2) {
        return '• ${group[0]} and ${group[1]}';
      }
      final head = group.sublist(0, group.length - 1).join(', ');
      return '• $head, and ${group.last}';
    }).join('\n');

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Duplicate images detected',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'The following images look identical:\n\n$lines\n\nDo you still want to save?',
          style: const TextStyle(color: Colors.white70, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.black,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Save anyway',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _save() async {
    if (_selectedPokemonId == null || _selectedPokemonName == null) return;
    final fakeImages = _fakeImages;
    if (fakeImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add at least one fake shiny image to save.'),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final duplicateGroups = await _findDuplicateImageGroups();
      if (duplicateGroups.isNotEmpty) {
        if (!mounted) return;
        setState(() => _isSaving = false);
        final proceed = await _confirmSaveWithDuplicates(duplicateGroups);
        if (!proceed || !mounted) return;
        setState(() => _isSaving = true);
      }

      final officialIdx = _orderedItems.indexOf(FakeShinyEntry.officialShinyToken);

      await FakemonStorageService.saveFakeShinyEntry(
        FakeShinyEntry(
          pokemonId: _selectedPokemonId!,
          pokemonName: _selectedPokemonName!,
          hideOfficialShiny: _hideOfficialShiny,
          images: fakeImages,
          officialShinyIndex: officialIdx >= 0 ? officialIdx : 0,
        ),
      );
      if (mounted) {
        Navigator.pop(context, true);
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  String _officialArtUrl(int id) =>
      'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/$id.png';

  String _officialShinyUrl(int id) =>
      'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/shiny/$id.png';

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PokemonProvider>();
    final officialList = provider.allPokemonList
        .where((p) => p.id > 0)
        .toList();

    final query = _searchQuery.trim().toLowerCase();
    final filtered = query.isEmpty
        ? <PokemonListItem>[]
        : officialList
            .where((p) =>
                p.name.toLowerCase().contains(query) ||
                p.id.toString() == query)
            .take(40)
            .toList();

    final hasFakeImage = _fakeImages.isNotEmpty;

    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 580),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _isEditing ? 'Edit Fake Shinies' : 'Add Fake Shiny',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!_isEditing && _selectedPokemonId == null) ...[
                        TextField(
                          controller: _searchCtrl,
                          style: const TextStyle(color: Colors.white),
                          onChanged: (v) => setState(() => _searchQuery = v),
                          decoration: InputDecoration(
                            hintText: 'Search official Pokémon or #ID...',
                            hintStyle: TextStyle(color: Colors.grey[500]),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: Colors.grey,
                            ),
                            filled: true,
                            fillColor: AppColors.background,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                        ),
                        if (_isLoadingList)
                          const Padding(
                            padding: EdgeInsets.all(20),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: AppColors.primary,
                              ),
                            ),
                          )
                        else if (query.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          if (filtered.isEmpty)
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                'No official Pokémon found.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.grey[500]),
                              ),
                            )
                          else
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 240),
                              child: ListView.builder(
                                shrinkWrap: true,
                                itemCount: filtered.length,
                                itemBuilder: (context, index) {
                                  final item = filtered[index];
                                  return ListTile(
                                    dense: true,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    leading: SizedBox(
                                      width: 38,
                                      height: 38,
                                      child: CachedNetworkImage(
                                        imageUrl: _officialArtUrl(item.id),
                                        fit: BoxFit.contain,
                                        errorWidget: (_, __, ___) =>
                                            const Icon(
                                          Icons.catching_pokemon,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ),
                                    title: Text(
                                      formatPokemonName(item.name),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '#${item.id.toString().padLeft(4, '0')}',
                                      style: TextStyle(
                                        color: Colors.grey[500],
                                        fontSize: 11,
                                      ),
                                    ),
                                    onTap: () => _selectPokemon(item),
                                  );
                                },
                              ),
                            ),
                        ],
                      ],
                      if (_selectedPokemonId != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[850]!),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 52,
                                height: 52,
                                child: CachedNetworkImage(
                                  imageUrl:
                                      _officialArtUrl(_selectedPokemonId!),
                                  fit: BoxFit.contain,
                                  errorWidget: (_, __, ___) => const Icon(
                                    Icons.catching_pokemon,
                                    color: Colors.grey,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      formatPokemonName(
                                        _selectedPokemonName ?? '',
                                      ),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      '#${_selectedPokemonId!.toString().padLeft(4, '0')}',
                                      style: TextStyle(
                                        color: Colors.grey[500],
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (!_isEditing)
                                TextButton(
                                  onPressed: () => setState(() {
                                    _selectedPokemonId = null;
                                    _selectedPokemonName = null;
                                    _hideOfficialShiny = false;
                                    _orderedItems = [];
                                  }),
                                  child: const Text('Change'),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[850]!),
                          ),
                          child: SwitchListTile(
                            value: _hideOfficialShiny,
                            activeThumbColor: AppColors.primary,
                            title: const Text(
                              'Remove official shiny image',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              'Only show official normal art and your fake shiny images.',
                              style: TextStyle(
                                color: Colors.grey[500],
                                fontSize: 12,
                              ),
                            ),
                            onChanged: _toggleOfficialShiny,
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (!hasFakeImage)
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: _pickImages,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 28,
                                horizontal: 16,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey[800]!),
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.add_photo_alternate_outlined,
                                    color: AppColors.primary.withValues(alpha: 0.9),
                                    size: 32,
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Tap to add fake shiny images',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'At least 1 image is required to save.',
                                    style: TextStyle(
                                      color: Colors.grey[500],
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else ...[
                          Theme(
                            data: Theme.of(context).copyWith(
                              canvasColor: Colors.transparent,
                            ),
                            child: ReorderableListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              buildDefaultDragHandles: false,
                              itemCount: _orderedItems.length,
                              onReorderItem: (oldIndex, newIndex) {
                                setState(() {
                                  final item = _orderedItems.removeAt(oldIndex);
                                  _orderedItems.insert(newIndex, item);
                                });
                              },
                              itemBuilder: (context, idx) {
                                final item = _orderedItems[idx];
                                final isOfficial =
                                    item == FakeShinyEntry.officialShinyToken;

                                final fakeNumber = isOfficial
                                    ? 0
                                    : _orderedItems
                                        .sublist(0, idx + 1)
                                        .where((e) =>
                                            e !=
                                            FakeShinyEntry.officialShinyToken)
                                        .length;

                                final String title = isOfficial
                                    ? 'Official Shiny'
                                    : (_imageLabels[item] ??
                                        'Fake Shiny $fakeNumber');

                                return Container(
                                  key: ValueKey('shiny_item_$item'),
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.background,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isOfficial
                                          ? const Color(0xFFFFD600)
                                              .withValues(alpha: 0.4)
                                          : Colors.grey[850]!,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      ReorderableDragStartListener(
                                        index: idx,
                                        child: Padding(
                                          padding: const EdgeInsets.only(right: 8),
                                          child: Icon(
                                            Icons.drag_indicator_rounded,
                                            color: Colors.grey[500],
                                            size: 20,
                                          ),
                                        ),
                                      ),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Container(
                                          width: 44,
                                          height: 44,
                                          color: AppColors.surface,
                                          child: isOfficial
                                              ? CachedNetworkImage(
                                                  imageUrl: _officialShinyUrl(
                                                    _selectedPokemonId!,
                                                  ),
                                                  fit: BoxFit.contain,
                                                  errorWidget: (_, __, ___) =>
                                                      const Icon(
                                                    Icons.auto_awesome_rounded,
                                                    color: Color(0xFFFFD600),
                                                    size: 20,
                                                  ),
                                                )
                                              : (!kIsWeb &&
                                                      File(item).existsSync()
                                                  ? Image.file(
                                                      File(item),
                                                      fit: BoxFit.cover,
                                                    )
                                                  : const Icon(
                                                      Icons.broken_image_rounded,
                                                      color: Colors.grey,
                                                    )),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: isOfficial
                                                    ? const Color(0xFFFFD600)
                                                    : Colors.white,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            Text(
                                              isOfficial
                                                  ? 'Drag to reorder'
                                                  : 'Fake shiny • Drag to reorder',
                                              style: TextStyle(
                                                color: Colors.grey[500],
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (!isOfficial)
                                        IconButton(
                                          icon: const Icon(
                                            Icons.close_rounded,
                                            color: Colors.white60,
                                            size: 18,
                                          ),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          onPressed: () => setState(() {
                                            _orderedItems.removeAt(idx);
                                          }),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 4),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              side: BorderSide(color: Colors.grey[800]!),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: _pickImages,
                            icon: const Icon(
                              Icons.add_photo_alternate_rounded,
                              size: 18,
                            ),
                            label: const Text('Add more images'),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: (_selectedPokemonId == null ||
                            !hasFakeImage ||
                            _isSaving)
                        ? null
                        : _save,
                    child: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.black,
                            ),
                          )
                        : const Text(
                            'Save',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
