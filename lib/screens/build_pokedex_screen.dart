import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import '../models/evolution_chain.dart';
import '../models/pokemon_species.dart';
import '../models/regional_dex.dart';
import '../providers/pokemon_provider.dart';
import '../providers/regional_dex_provider.dart';
import '../services/regional_dex_csv_importer.dart';
import '../utils/app_colors.dart';
import '../widgets/regional_dex/dex_entry_pills.dart';
import '../widgets/regional_dex/regional_dex_analytics_tab.dart';
import '../widgets/regional_dex/regional_dex_catalog_tab.dart';
import '../widgets/regional_dex/regional_dex_notes_tab.dart';
import '../widgets/regional_dex/regional_dex_sequence_tab.dart';
import 'home_screen.dart';
import 'pokemon_detail_screen.dart';

class BuildPokedexScreen extends StatefulWidget {
  static BuildPokedexScreenState? activeState;

  final int Function(int id)? statTotalLookup;
  final Map<String, int> Function(int id)? statMapLookup;
  final Future<PokemonSpecies> Function(int speciesId)? fetchSpecies;
  final Future<EvolutionChain> Function(String url)? fetchChain;
  final int Function(int varietyId)? varietyToSpeciesId;

  const BuildPokedexScreen({
    super.key,
    this.statTotalLookup,
    this.statMapLookup,
    this.fetchSpecies,
    this.fetchChain,
    this.varietyToSpeciesId,
  });

  @override
  State<BuildPokedexScreen> createState() => BuildPokedexScreenState();
}

class BuildPokedexScreenState extends State<BuildPokedexScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final ScrollController _seqScrollController = ScrollController();

  SequenceSortMode _sortMode = SequenceSortMode.sequenceOrder;
  SequenceQuickFilter _quickFilter = SequenceQuickFilter.all;
  String? _selectedType;
  BstTier? _selectedBstTier;
  int? _highlightedPokemonId;

  // Lightweight catalog memoization
  List<CatalogPokemonEntry> _baseCatalog = const [];
  int _lastOfficialCount = -1;
  int _lastFakemonVersion = -1;
  int _fakemonBoxVersion = 0;
  ValueListenable<Box<String>>? _fakemonListenable;

  @override
  void initState() {
    super.initState();
    BuildPokedexScreen.activeState = this;
    _tabController = TabController(length: 4, vsync: this);
    if (Hive.isBoxOpen('fakemon_box')) {
      _fakemonListenable = Hive.box<String>('fakemon_box').listenable();
      _fakemonListenable!.addListener(_onFakemonBoxChanged);
    }
  }

  /// Returns true if back was handled by returning to the Sequence tab.
  bool handleBack() {
    if (_tabController.index != 0) {
      _tabController.animateTo(0);
      return true;
    }
    return false;
  }

  void _onFakemonBoxChanged() {
    if (!mounted) return;
    setState(() {
      _fakemonBoxVersion++;
    });
  }

  @override
  void dispose() {
    if (BuildPokedexScreen.activeState == this) {
      BuildPokedexScreen.activeState = null;
    }
    _fakemonListenable?.removeListener(_onFakemonBoxChanged);
    _tabController.dispose();
    _seqScrollController.dispose();
    super.dispose();
  }

  void _ensureCatalogBuilt(PokemonProvider pokemonProvider) {
    final officialCount = pokemonProvider.allPokemonList.length;
    if (officialCount != _lastOfficialCount ||
        _fakemonBoxVersion != _lastFakemonVersion) {
      _baseCatalog = RegionalDexProvider.buildCatalogEntries(
        pokemonProvider,
        statTotalLookup: widget.statTotalLookup,
        statMapLookup: widget.statMapLookup,
      );
      _lastOfficialCount = officialCount;
      _lastFakemonVersion = _fakemonBoxVersion;
    }
  }

  void _resetSequenceView() {
    setState(() {
      _sortMode = SequenceSortMode.sequenceOrder;
      _quickFilter = SequenceQuickFilter.all;
      _selectedType = null;
      _selectedBstTier = null;
    });
  }

  void _openDetail(int pokemonId) {
    final activeDex = context.read<RegionalDexProvider>().activeDex;
    final memberIds = activeDex?.pokemonIds.toSet();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PokemonDetailScreen(
          initialPokemonId: pokemonId,
          regionalDexMemberIds: memberIds,
        ),
      ),
    );
  }

  void _jumpToExistingInSequence(CatalogPokemonEntry entry, RegionalDex dex) {
    final idx = dex.pokemonIds.indexOf(entry.id);
    if (idx == -1) return;
    _resetSequenceView();
    setState(() {
      _highlightedPokemonId = entry.id;
    });
    _tabController.animateTo(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_seqScrollController.hasClients) {
        const estimatedRowExtent = 96.0;
        final targetOffset = (idx * estimatedRowExtent).clamp(
          0.0,
          _seqScrollController.position.maxScrollExtent,
        );
        _seqScrollController.animateTo(
          targetOffset,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted && _highlightedPokemonId == entry.id) {
        setState(() => _highlightedPokemonId = null);
      }
    });
  }

  Future<void> _importCsv() async {
    final dexProvider = context.read<RegionalDexProvider>();
    final pokemonProvider = context.read<PokemonProvider>();
    final activeDex = dexProvider.activeDex;
    if (activeDex == null) return;

    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['csv'],
        withData: true,
      );
      if (picked == null || picked.files.isEmpty) return;

      final file = picked.files.first;
      String content;
      if (file.bytes != null) {
        content = utf8.decode(file.bytes!, allowMalformed: true);
      } else if (file.path != null && !kIsWeb) {
        content = await File(file.path!).readAsString();
      } else {
        throw Exception('Could not read CSV file contents.');
      }

      if (pokemonProvider.allPokemonList.isEmpty) {
        await pokemonProvider.searchPokemon('');
      }

      final result = RegionalDexCsvImporter.validateAndParse(
        csvContent: content,
        officialPokemonList: pokemonProvider.allPokemonList,
        existingDexIds: activeDex.pokemonIds.toSet(),
      );

      if (!mounted) return;

      if (!result.isSuccess) {
        final shownErrors = result.errors.take(15).toList();
        final extraCount = result.errors.length - shownErrors.length;
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Row(
              children: [
                Icon(Icons.error_outline_rounded, color: Colors.redAccent),
                SizedBox(width: 8),
                Text(
                  'CSV Import Failed',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'No Pokémon were imported because ${result.errors.length} ${result.errors.length == 1 ? 'error was' : 'errors were'} found:',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 10),
                  for (final err in shownErrors)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '• $err',
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  if (extraCount > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '...and $extraCount more errors.',
                        style: TextStyle(color: Colors.grey[400], fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.black,
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'OK',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        );
        return;
      }

      final added = dexProvider.appendManyPokemon(result.idsToInsert);
      final skipped = result.skippedDuplicates + result.skippedAlreadyInDex;
      final skippedNote =
          skipped > 0 ? ' ($skipped duplicate/existing skipped)' : '';
      _showSnack('Imported $added Pokémon$skippedNote.');
    } catch (e) {
      if (!mounted) return;
      _showSnack('CSV import failed: $e');
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(milliseconds: 1600),
          backgroundColor: AppColors.surface,
        ),
      );
  }

  Future<void> _showCreateOrRenameDialog({RegionalDex? existing}) async {
    final controller = TextEditingController(text: existing?.name ?? '');
    final isRename = existing != null;
    final submitted = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          isRename ? 'Rename Regional Dex' : 'New Regional Dex',
          style: const TextStyle(color: Colors.white),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'e.g. Kanto-North Dex',
            hintStyle: TextStyle(color: Colors.grey[500]),
            filled: true,
            fillColor: AppColors.background,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onSubmitted: (val) => Navigator.pop(ctx, val),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: Text(isRename ? 'Save' : 'Create'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || submitted == null || submitted.trim().isEmpty) return;
    final dexProvider = context.read<RegionalDexProvider>();
    if (isRename) {
      dexProvider.renameDex(existing.id, submitted);
    } else {
      dexProvider.createDex(submitted);
    }
  }

  Future<void> _confirmDeleteDex(RegionalDex dex) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Delete Regional Dex?',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Delete "${dex.name}" (${dex.pokemonIds.length} entries)? This cannot be undone.',
          style: TextStyle(color: Colors.grey[300]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      context.read<RegionalDexProvider>().deleteDex(dex.id);
    }
  }

  void _showManageDexesSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return Consumer<RegionalDexProvider>(
          builder: (ctx, dexProvider, _) {
            final dexes = dexProvider.dexes;
            final activeId = dexProvider.activeDex?.id;
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[700],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Regional Pokédexes',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            _showCreateOrRenameDialog();
                          },
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('New Dex'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.of(ctx).size.height * 0.5,
                      ),
                      child: ReorderableListView.builder(
                        shrinkWrap: true,
                        itemCount: dexes.length,
                        onReorderItem: dexProvider.reorderDexesDirect,
                        itemBuilder: (itemCtx, index) {
                          final dex = dexes[index];
                          final isSelected = dex.id == activeId;
                          return ListTile(
                            key: ValueKey('dex_sheet_${dex.id}'),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                            ),
                            leading: Icon(
                              isSelected
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              color: isSelected
                                  ? AppColors.accent
                                  : Colors.grey[500],
                            ),
                            title: Text(
                              dex.name,
                              style: TextStyle(
                                color: isSelected ? Colors.white : Colors.grey[300],
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                              ),
                            ),
                            subtitle: Text(
                              '${dex.pokemonIds.length} entries',
                              style: TextStyle(
                                color: Colors.grey[500],
                                fontSize: 12,
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                    color: Colors.white70,
                                  ),
                                  onPressed: () {
                                    Navigator.pop(sheetCtx);
                                    _showCreateOrRenameDialog(existing: dex);
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: Colors.redAccent,
                                  ),
                                  onPressed: () {
                                    Navigator.pop(sheetCtx);
                                    _confirmDeleteDex(dex);
                                  },
                                ),
                              ],
                            ),
                            onTap: () {
                              dexProvider.setActiveDex(dex.id);
                              Navigator.pop(sheetCtx);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final dexProvider = context.watch<RegionalDexProvider>();
    final pokemonProvider = context.watch<PokemonProvider>();
    _ensureCatalogBuilt(pokemonProvider);

    final activeDex = dexProvider.activeDex;
    final overrides = activeDex?.tagOverrides ?? const <int, List<String>>{};
    final effectiveCatalog = overrides.isEmpty
        ? _baseCatalog
        : [
            for (final e in _baseCatalog)
              e.withTagOverrides(overrides[e.id]),
          ];
    final effectiveEntryMap = <int, CatalogPokemonEntry>{
      for (final e in effectiveCatalog) e.id: e,
    };

    final sequenceIds = activeDex?.pokemonIds ?? const <int>[];
    final inDexSlotMap = <int, int>{
      for (int i = 0; i < sequenceIds.length; i++) sequenceIds[i]: i + 1,
    };
    final sequenceEntries = <CatalogPokemonEntry>[
      for (final id in sequenceIds)
        if (effectiveEntryMap[id] != null) effectiveEntryMap[id]!,
    ];

    final pinnedIdx = dexProvider.insertAfterSlotIndex;
    CatalogPokemonEntry? pinnedEntry;
    if (pinnedIdx != null &&
        pinnedIdx >= 0 &&
        pinnedIdx < sequenceIds.length) {
      pinnedEntry = effectiveEntryMap[sequenceIds[pinnedIdx]];
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white, size: 28),
          onPressed: () => HomeScreen.scaffoldKey.currentState?.openDrawer(),
        ),
        title: const Text('Build Your Own Pokédex'),
        actions: [
          if (activeDex != null)
            IconButton(
              icon: const Icon(Icons.upload_file_rounded, color: Colors.white),
              tooltip: 'Import CSV',
              onPressed: _importCsv,
            ),
        ],
      ),
      body: SafeArea(
        bottom: true,
        child: activeDex == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_stories_outlined,
                        size: 56,
                        color: Colors.grey[600],
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'No Regional Pokédex Yet',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Create a custom Regional Pokédex to start adding official Pokémon and Fakemon.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => _showCreateOrRenameDialog(),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Create New Dex'),
                      ),
                    ],
                  ),
                ),
              )
            : Column(
          children: [
            // Active Regional Dex Switcher Strip
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
              child: InkWell(
                onTap: _showManageDexesSheet,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.auto_stories_rounded,
                        color: AppColors.accent,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          activeDex.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${sequenceIds.length} Entries',
                          style: const TextStyle(
                            color: Colors.lightBlueAccent,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.swap_horiz_rounded,
                        color: Colors.white70,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // 4 Top Tabs: Sequence | Catalog | Analytics | Notes
            Container(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
              ),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                indicatorColor: AppColors.accent,
                indicatorWeight: 3,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.grey[500],
                labelStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
                tabs: [
                  Tab(text: 'Sequence (${sequenceIds.length})'),
                  const Tab(text: 'Catalog'),
                  const Tab(text: 'Analytics'),
                  const Tab(text: 'Notes'),
                ],
              ),
            ),

            // Shared Insertion Cursor Banner
            if (pinnedIdx != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.14),
                  border: Border(
                    bottom: BorderSide(
                      color: AppColors.accent.withValues(alpha: 0.4),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.my_location_rounded,
                      size: 15,
                      color: AppColors.accent,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        pinnedEntry != null
                            ? 'Insert after ${formatRegionalId(pinnedIdx + 1)} ${pinnedEntry.name} -> Next: ${formatRegionalId(dexProvider.nextInsertIndex + 1)}'
                            : 'Next insert slot: ${formatRegionalId(dexProvider.nextInsertIndex + 1)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.accent,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: dexProvider.clearInsertionCursor,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(
                        'Clear',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Tab Views
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  RegionalDexSequenceTab(
                    sequenceIds: sequenceIds,
                    entryMap: effectiveEntryMap,
                    sortMode: _sortMode,
                    quickFilter: _quickFilter,
                    selectedType: _selectedType,
                    selectedBstTier: _selectedBstTier,
                    insertAfterSlotIndex: pinnedIdx,
                    highlightedPokemonId: _highlightedPokemonId,
                    scrollController: _seqScrollController,
                    onSortModeChanged: (mode) =>
                        setState(() => _sortMode = mode),
                    onQuickFilterChanged: (filter) {
                      setState(() {
                        _quickFilter =
                            (_quickFilter == filter &&
                                filter != SequenceQuickFilter.all)
                            ? SequenceQuickFilter.all
                            : filter;
                      });
                    },
                    onTypeFilterChanged: (type) =>
                        setState(() => _selectedType = type),
                    onResetView: _resetSequenceView,
                    onReorder: dexProvider.reorderDirect,
                    onMoveStep: dexProvider.moveStep,
                    onJumpSlot: (zeroIdx, oneBasedTarget) {
                      final entry = effectiveEntryMap[sequenceIds[zeroIdx]];
                      final movedTo = dexProvider.moveToSlot(
                        zeroIdx,
                        oneBasedTarget,
                      );
                      if (movedTo != null && entry != null) {
                        _showSnack(
                          'Moved ${entry.name} to ${formatRegionalId(movedTo)}',
                        );
                      }
                    },
                    onToggleCursor: dexProvider.toggleInsertionCursor,
                    onRemoveAt: (zeroIdx) {
                      final entry = effectiveEntryMap[sequenceIds[zeroIdx]];
                      final removed = dexProvider.removeAt(zeroIdx);
                      if (removed != null && entry != null) {
                        _showSnack('Removed ${entry.name} from Regional Dex');
                      }
                    },
                    onOpenDetail: _openDetail,
                    onEditTags: (entry) =>
                        showEditDexTagsDialog(context, entry, dexProvider),
                    onGoToCatalog: () => _tabController.animateTo(1),
                  ),
                  RegionalDexCatalogTab(
                    allCatalogEntries: effectiveCatalog,
                    inDexSlotMap: inDexSlotMap,
                    nextInsertSlotOneBased: dexProvider.nextInsertIndex + 1,
                    hasPinnedCursor: pinnedIdx != null,
                    onAppend: (entry) {
                      final slot = dexProvider.appendPokemon(entry.id);
                      if (slot != null) {
                        _showSnack(
                          'Added ${entry.name} at ${formatRegionalId(slot)}',
                        );
                      }
                    },
                    onInsertAtCursor: (entry) {
                      final slot = dexProvider.insertAtCursor(entry.id);
                      if (slot != null) {
                        _showSnack(
                          'Inserted ${entry.name} at ${formatRegionalId(slot)}',
                        );
                      }
                    },
                    onJumpToExisting: (entry) {
                      _jumpToExistingInSequence(entry, activeDex);
                    },
                    onOpenDetail: _openDetail,
                    onEditTags: (entry) =>
                        showEditDexTagsDialog(context, entry, dexProvider),
                  ),
                  RegionalDexAnalyticsTab(
                    dexId: activeDex.id,
                    sequenceEntries: sequenceEntries,
                    activeBstTier: _selectedBstTier,
                    onTapBstTier: (tier) {
                      setState(() {
                        _selectedBstTier =
                            _selectedBstTier?.id == tier.id ? null : tier;
                      });
                      if (_selectedBstTier != null) {
                        _tabController.animateTo(0);
                      }
                    },
                    onOpenDetail: _openDetail,
                    onViewRegional: () {
                      setState(() {
                        _quickFilter = SequenceQuickFilter.regional;
                      });
                      _tabController.animateTo(0);
                    },
                    onViewMega: () {
                      setState(() {
                        _quickFilter = SequenceQuickFilter.mega;
                      });
                      _tabController.animateTo(0);
                    },
                    onTapStatSort: (statKey) {
                      setState(() {
                        _sortMode = SequenceSortModeX.fromStatKey(
                          statKey,
                          descending: true,
                        );
                      });
                      _tabController.animateTo(0);
                    },
                    fetchSpecies: widget.fetchSpecies,
                    fetchChain: widget.fetchChain,
                    varietyToSpeciesId: widget.varietyToSpeciesId,
                  ),
                  RegionalDexNotesTab(
                    dexId: activeDex.id,
                    dexName: activeDex.name,
                    initialNotes: activeDex.notes,
                    onNotesChanged: dexProvider.updateNotes,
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
