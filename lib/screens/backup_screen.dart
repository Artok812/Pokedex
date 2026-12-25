import 'dart:ui';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/backup_service.dart';
import '../providers/team_provider.dart';
import '../providers/roster_provider.dart';
import '../providers/regional_dex_provider.dart';
import '../providers/pokemon_provider.dart';
import '../utils/app_colors.dart';
import '../widgets/offline_image.dart';
import 'package:file_picker/file_picker.dart';
import '../widgets/dialogs/compare_choose_dialog.dart';
export '../widgets/dialogs/compare_choose_dialog.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen>
    with SingleTickerProviderStateMixin {
  bool _isLoading = false;
  String? _lastBackupTime;
  String _resolvedBackupFilePath = '';
  List<SyncItem> _syncItems = [];
  final Set<String> _selectedItemIds = {};
  String? _chosenBackupZipPath;

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    _loadSyncItems();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadSyncItems() async {
    setState(() => _isLoading = true);
    try {
      final chosenZipPath = await BackupService.getChosenBackupJsonPath();
      final items = await BackupService.getSyncItems();
      final lastTime = await BackupService.getLastBackupTime();
      final path = await BackupService.getSyncFilePath();

      if (mounted) {
        setState(() {
          _syncItems = items;
          _lastBackupTime = lastTime;
          _chosenBackupZipPath =
              (chosenZipPath != null &&
                      chosenZipPath.toLowerCase().endsWith('.zip'))
                  ? chosenZipPath
                  : null;
          _resolvedBackupFilePath = path;
          // Clean up selection
          _selectedItemIds.removeWhere((id) => !items.any((i) => i.id == id));
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _reloadProviders() {
    context.read<TeamProvider>().reload();
    context.read<RosterProvider>().reload();
    context.read<RegionalDexProvider>().reload();
    context.read<PokemonProvider>().refresh();
  }

  String _formatDateTime(String? isoString) {
    if (isoString == null) return 'Never';
    final dt = DateTime.tryParse(isoString);
    if (dt == null) return 'Never';
    final local = dt.toLocal();
    final year = local.year;
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$year-$month-$day $hour:$minute';
  }

  Future<void> _handleSaveSelected() async {
    final toSync =
        _syncItems
            .where(
              (i) =>
                  _selectedItemIds.contains(i.id) &&
                  i.state != SyncState.backupOnly,
            )
            .toList();
    if (toSync.isEmpty) return;

    setState(() => _isLoading = true);
    final success = await BackupService.saveToBackup(toSync);
    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${toSync.length} items saved to backup successfully!',
            ),
            backgroundColor: Colors.greenAccent[700],
            behavior: SnackBarBehavior.floating,
          ),
        );
        _selectedItemIds.clear();
        _loadSyncItems();
        _reloadProviders();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to save selected items to backup.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _handleLoadSelected() async {
    final payload = await BackupService.loadBackupPayload();
    if (!mounted) return;
    if (payload == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Backup file is missing or invalid.'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final toRestore =
        _syncItems
            .where(
              (i) =>
                  _selectedItemIds.contains(i.id) &&
                  i.state != SyncState.appOnly,
            )
            .toList();
    if (toRestore.isEmpty) return;

    setState(() => _isLoading = true);
    final success = await BackupService.loadIntoApp(toRestore, payload);
    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${toRestore.length} items loaded into app successfully!',
            ),
            backgroundColor: Colors.greenAccent[700],
            behavior: SnackBarBehavior.floating,
          ),
        );
        _selectedItemIds.clear();
        _loadSyncItems();
        _reloadProviders();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to load selected items into app.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _handleDeleteSelected() async {
    final selectedItems =
        _syncItems.where((i) => _selectedItemIds.contains(i.id)).toList();
    if (selectedItems.isEmpty) return;

    final choice = await showDialog<String>(
      context: context,
      builder:
          (context) => AlertDialog(
            backgroundColor: const Color(0xFF1E1E2E),
            title: const Text(
              'Delete Selected Items',
              style: TextStyle(color: Colors.white),
            ),
            content: Text(
              'Choose where to delete the ${selectedItems.length} selected items. This action is permanent.',
              style: const TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, 'cancel'),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, 'app'),
                child: const Text(
                  'Delete from App',
                  style: TextStyle(color: Colors.redAccent),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, 'backup'),
                child: const Text(
                  'Delete from Backup File',
                  style: TextStyle(color: Colors.orangeAccent),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () => Navigator.pop(context, 'both'),
                child: const Text(
                  'Delete from Both',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
    );

    if (choice == null || choice == 'cancel') return;

    setState(() => _isLoading = true);
    bool success = true;

    if (choice == 'app' || choice == 'both') {
      final localItems =
          selectedItems.where((i) => i.localVal != null).toList();
      if (localItems.isNotEmpty) {
        success = success && await BackupService.deleteFromApp(localItems);
      }
    }
    if (choice == 'backup' || choice == 'both') {
      final remoteItems =
          selectedItems.where((i) => i.remoteVal != null).toList();
      if (remoteItems.isNotEmpty) {
        success = success && await BackupService.deleteFromBackup(remoteItems);
      }
    }

    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Selected items deleted successfully!'),
            backgroundColor: Colors.greenAccent[700],
            behavior: SnackBarBehavior.floating,
          ),
        );
        _selectedItemIds.clear();
        _loadSyncItems();
        _reloadProviders();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Some deletion operations failed.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _handleChooseBackupJson() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['zip'],
      );
      if (result == null || result.files.isEmpty) return;

      setState(() => _isLoading = true);

      final pickedFile = result.files.first;
      if (pickedFile.path == null) {
        throw 'The selected file path could not be resolved.';
      }

      final filename = pickedFile.name;
      if (filename.startsWith('.trashed') ||
          pickedFile.path!.contains('.trashed')) {
        throw 'The selected file is a temporary Android OS system file ($filename). Please select your main "pokedex_backup.zip" file instead.';
      }

      final file = File(pickedFile.path!);
      if (!await file.exists()) {
        throw 'The selected file does not exist.';
      }

      // Verify the ZIP archive signature and structure on a background isolate
      final payload = await BackupService.loadBackupPayloadFromFile(
        pickedFile.path!,
      );
      if (payload == null) {
        throw 'Invalid backup ZIP file or signature mismatch. The file may have been modified or corrupted.';
      }

      await BackupService.setChosenBackupJsonPath(pickedFile.path!);

      await _loadSyncItems();
      _reloadProviders();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Successfully selected backup ZIP file!'),
            backgroundColor: Colors.greenAccent[700],
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        showDialog(
          context: context,
          builder:
              (context) => AlertDialog(
                backgroundColor: const Color(0xFF1E1E2E),
                title: const Text(
                  'Invalid Backup File',
                  style: TextStyle(
                    color: Colors.redAccent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                content: Text(
                  e.toString().replaceAll('Exception: ', ''),
                  style: const TextStyle(color: Colors.white70),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      'OK',
                      style: TextStyle(color: AppColors.accent),
                    ),
                  ),
                ],
              ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleUnchooseBackupJson() async {
    await BackupService.setChosenBackupJsonPath(null);
    if (!mounted) return;
    await _loadSyncItems();
    if (!mounted) return;
    _reloadProviders();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Reverted back to default app backup ZIP.'),
        backgroundColor: Colors.greenAccent[700],
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleSaveAll() async {
    final toSync =
        _syncItems
            .where(
              (i) =>
                  i.state == SyncState.appOnly || i.state == SyncState.mismatch,
            )
            .toList();
    if (toSync.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No changes to save to backup.'),
          backgroundColor: Colors.grey,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            backgroundColor: const Color(0xFF1E1E2E),
            title: const Text(
              'Save All to Backup',
              style: TextStyle(color: Colors.white),
            ),
            content: Text(
              'This will save all ${toSync.length} items (either only in App or Out of Sync) to the backup file, overwriting the backup versions. Proceed?',
              style: const TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                ),
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  'Save All',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);
    final success = await BackupService.saveToBackup(toSync);
    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'All local changes saved to backup successfully!',
            ),
            backgroundColor: Colors.greenAccent[700],
            behavior: SnackBarBehavior.floating,
          ),
        );
        _loadSyncItems();
        _reloadProviders();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to save all changes.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _handleLoadAll() async {
    final payload = await BackupService.loadBackupPayload();
    if (!mounted) return;
    if (payload == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Backup file is missing or invalid.'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final toSync =
        _syncItems
            .where(
              (i) =>
                  i.state == SyncState.backupOnly ||
                  i.state == SyncState.mismatch,
            )
            .toList();
    if (toSync.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No changes to load from backup.'),
          backgroundColor: Colors.grey,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            backgroundColor: const Color(0xFF1E1E2E),
            title: const Text(
              'Load All into App',
              style: TextStyle(color: Colors.white),
            ),
            content: Text(
              'This will load all ${toSync.length} items (either only in Backup or Out of Sync) into the App, overwriting any current App data. Proceed?',
              style: const TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                ),
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  'Load All',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);
    final success = await BackupService.loadIntoApp(toSync, payload);
    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'All backup changes loaded into app successfully!',
            ),
            backgroundColor: Colors.greenAccent[700],
            behavior: SnackBarBehavior.floating,
          ),
        );
        _loadSyncItems();
        _reloadProviders();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to load all changes.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _handleCompareAndResolve(SyncItem item) async {
    final payload = await BackupService.loadBackupPayload();
    if (!mounted) return;
    if (payload == null) return;

    final keepLocal = await showDialog<bool>(
      context: context,
      builder: (context) => CompareChooseDialog(item: item),
    );

    if (keepLocal == null) return; // User cancelled

    setState(() => _isLoading = true);
    bool success;
    if (keepLocal) {
      // Keep App version -> push to backup
      success = await BackupService.saveToBackup([item]);
    } else {
      // Keep Backup version -> pull to app
      success = await BackupService.loadIntoApp([item], payload);
    }

    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Resolved: kept ${keepLocal ? 'App' : 'Backup'} version.',
            ),
            backgroundColor: Colors.greenAccent[700],
            behavior: SnackBarBehavior.floating,
          ),
        );
        _loadSyncItems();
        _reloadProviders();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Resolution failed to save.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Color _getStateColor(SyncState state) {
    switch (state) {
      case SyncState.appOnly:
        return const Color(0xFF2979FF); // Blue
      case SyncState.backupOnly:
        return const Color(0xFFFF9100); // Orange
      case SyncState.mismatch:
        return const Color(0xFFFF1744); // Red
      case SyncState.synced:
        return const Color(0xFF00E676); // Green
    }
  }

  String _getStateText(SyncState state) {
    switch (state) {
      case SyncState.appOnly:
        return 'Only in App';
      case SyncState.backupOnly:
        return 'Only in Backup';
      case SyncState.mismatch:
        return 'Out of Sync';
      case SyncState.synced:
        return 'Up to Date';
    }
  }

  @override
  Widget build(BuildContext context) {
    final appOnlyItems =
        _syncItems.where((i) => i.state == SyncState.appOnly).toList();
    final backupOnlyItems =
        _syncItems.where((i) => i.state == SyncState.backupOnly).toList();
    final mismatchItems =
        _syncItems.where((i) => i.state == SyncState.mismatch).toList();
    final syncedItems =
        _syncItems.where((i) => i.state == SyncState.synced).toList();

    final teamsList = _syncItems.where((i) => i.category == 'teams').toList();
    final rostersList =
        _syncItems.where((i) => i.category == 'rosters').toList();
    final regionalDexesList =
        _syncItems.where((i) => i.category == 'regional_dexes').toList();
    final assetsList =
        _syncItems
            .where(
              (i) =>
                  i.category == 'fakemon' ||
                  i.category == 'moves' ||
                  i.category == 'abilities',
            )
            .toList();

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Data Synchronization',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 20,
            letterSpacing: 0.5,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            onPressed: _loadSyncItems,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: AppColors.primary,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white38,
          tabs: [
            const Tab(text: 'Overview'),
            Tab(
              child: Row(
                children: [const Text('Teams'), _buildTabBadge(teamsList)],
              ),
            ),
            Tab(
              child: Row(
                children: [const Text('Rosters'), _buildTabBadge(rostersList)],
              ),
            ),
            Tab(
              child: Row(
                children: [
                  const Text('Regional Dexes'),
                  _buildTabBadge(regionalDexesList),
                ],
              ),
            ),
            Tab(
              child: Row(
                children: [
                  const Text('Imagination Assets'),
                  _buildTabBadge(assetsList),
                ],
              ),
            ),
            const Tab(text: 'Settings'),
          ],
        ),
      ),
      body:
          _isLoading
              ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              )
              : Stack(
                children: [
                  // Backdrop blur blobs
                  Positioned(
                    top: -100,
                    right: -100,
                    child: Container(
                      width: 250,
                      height: 250,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.primary.withValues(alpha: 0.15),
                      ),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 80, sigmaY: 80),
                        child: const SizedBox.shrink(),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -150,
                    left: -100,
                    child: Container(
                      width: 300,
                      height: 300,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF673AB7).withValues(alpha: 0.12),
                      ),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 90, sigmaY: 90),
                        child: const SizedBox.shrink(),
                      ),
                    ),
                  ),

                  TabBarView(
                    controller: _tabController,
                    children: [
                      _buildOverviewTab(
                        appOnlyItems,
                        backupOnlyItems,
                        mismatchItems,
                        syncedItems,
                      ),
                      _buildSyncListTab(teamsList),
                      _buildSyncListTab(rostersList),
                      _buildSyncListTab(regionalDexesList),
                      _buildSyncListTab(assetsList, isAssetTab: true),
                      _buildSettingsTab(),
                    ],
                  ),

                  if (_selectedItemIds.isNotEmpty) _buildMultiSelectBottomBar(),
                ],
              ),
    );
  }

  Widget _buildTabBadge(List<SyncItem> list) {
    final count = list.where((i) => i.state != SyncState.synced).length;
    if (count == 0) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.all(4),
      decoration: const BoxDecoration(
        color: Colors.redAccent,
        shape: BoxShape.circle,
      ),
      child: Text(
        '$count',
        style: const TextStyle(
          fontSize: 8,
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildOverviewTab(
    List<SyncItem> appOnlyItems,
    List<SyncItem> backupOnlyItems,
    List<SyncItem> mismatchItems,
    List<SyncItem> syncedItems,
  ) {
    final appOnly = appOnlyItems.length;
    final backupOnly = backupOnlyItems.length;
    final mismatch = mismatchItems.length;
    final synced = syncedItems.length;

    final totalCount = _syncItems.length;
    final outOfSync = appOnly + backupOnly + mismatch;
    final bool allSynced = outOfSync == 0 && totalCount > 0;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Visual Status Dashboard Card
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 30,
                  offset: const Offset(0, 15),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: (allSynced ? Colors.green : AppColors.primary)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: (allSynced
                                    ? Colors.green
                                    : AppColors.primary)
                                .withValues(alpha: 0.25),
                          ),
                        ),
                        child: Icon(
                          allSynced
                              ? Icons.cloud_done_rounded
                              : Icons.sync_problem_rounded,
                          size: 32,
                          color:
                              allSynced ? Colors.greenAccent : AppColors.accent,
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              allSynced
                                  ? 'All Data Up to Date!'
                                  : 'Data Sync Pending',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 0.2,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              allSynced
                                  ? 'Your App and Backup File are fully in sync.'
                                  : '$outOfSync items require your attention.',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[400],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Icon(
                        Icons.history_toggle_off_rounded,
                        size: 14,
                        color: Colors.white38,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Last Sync Time: ${_formatDateTime(_lastBackupTime)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[500],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Count Grid Cards
          GridView.count(
            crossAxisCount: 2,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.4,
            children: [
              _buildOverviewCountCard(
                'Only in App',
                appOnly,
                const Color(0xFF2979FF),
                Icons.phone_android_rounded,
                () => _showStateDetailBottomSheet(
                  'Only in App',
                  SyncState.appOnly,
                  appOnlyItems,
                ),
              ),
              _buildOverviewCountCard(
                'Only in Backup',
                backupOnly,
                const Color(0xFFFF9100),
                Icons.drive_folder_upload_rounded,
                () => _showStateDetailBottomSheet(
                  'Only in Backup',
                  SyncState.backupOnly,
                  backupOnlyItems,
                ),
              ),
              _buildOverviewCountCard(
                'Out of Sync',
                mismatch,
                const Color(0xFFFF1744),
                Icons.difference_rounded,
                () => _showStateDetailBottomSheet(
                  'Out of Sync',
                  SyncState.mismatch,
                  mismatchItems,
                ),
              ),
              _buildOverviewCountCard(
                'Up to Date',
                synced,
                const Color(0xFF00E676),
                Icons.check_circle_outline_rounded,
                () => _showStateDetailBottomSheet(
                  'Up to Date',
                  SyncState.synced,
                  syncedItems,
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),

          // All Action Buttons
          if (!allSynced && totalCount > 0) ...[
            const Text(
              'BULK SYNC OPTIONS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: Colors.white38,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: const LinearGradient(
                        colors: [AppColors.primary, Color(0xFF673AB7)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.3),
                          blurRadius: 15,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: _handleSaveAll,
                      icon: const Icon(
                        Icons.backup_outlined,
                        color: Colors.white,
                        size: 18,
                      ),
                      label: const Text(
                        'Save All to Backup',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                      color: Colors.white.withValues(alpha: 0.02),
                    ),
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide.none,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: _handleLoadAll,
                      icon: const Icon(
                        Icons.restore_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      label: const Text(
                        'Load All into App',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOverviewCountCard(
    String title,
    int count,
    Color color,
    IconData icon,
    VoidCallback onTap,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          splashColor: color.withValues(alpha: 0.1),
          highlightColor: color.withValues(alpha: 0.05),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(icon, color: color.withValues(alpha: 0.8), size: 20),
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$count',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.white38,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showStateDetailBottomSheet(
    String title,
    SyncState state,
    List<SyncItem> items,
  ) async {
    final payload = await BackupService.loadBackupPayload();
    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1E2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          maxChildSize: 0.9,
          minChildSize: 0.4,
          expand: false,
          builder: (context, scrollController) {
            return Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey[700],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$title (${items.length})',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.grey),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child:
                        items.isEmpty
                            ? const Center(
                              child: Text(
                                'No items in this category.',
                                style: TextStyle(color: Colors.white38),
                              ),
                            )
                            : ListView.builder(
                              controller: scrollController,
                              itemCount: items.length,
                              itemBuilder: (context, idx) {
                                final item = items[idx];
                                IconData catIcon = Icons.catching_pokemon;
                                if (item.category == 'teams') {
                                  catIcon = Icons.group_rounded;
                                }
                                if (item.category == 'rosters') {
                                  catIcon = Icons.grid_view_rounded;
                                }
                                if (item.category == 'regional_dexes') {
                                  catIcon = Icons.auto_stories_rounded;
                                }
                                if (item.category == 'moves') {
                                  catIcon = Icons.bolt_rounded;
                                }
                                if (item.category == 'abilities') {
                                  catIcon = Icons.star_rounded;
                                }

                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    catIcon,
                                    color: _getStateColor(state),
                                    size: 22,
                                  ),
                                  title: Text(
                                    item.name
                                        .replaceAll('-', ' ')
                                        .toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                  subtitle: Text(
                                    item.category.toUpperCase(),
                                    style: TextStyle(
                                      color: Colors.grey[500],
                                      fontSize: 10,
                                    ),
                                  ),
                                  trailing:
                                      state == SyncState.mismatch
                                          ? ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.redAccent
                                                  .withValues(alpha: 0.1),
                                              foregroundColor: Colors.redAccent,
                                              elevation: 0,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 4,
                                                  ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                            ),
                                            onPressed: () {
                                              Navigator.pop(ctx);
                                              _handleCompareAndResolve(item);
                                            },
                                            child: const Text(
                                              'Compare',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          )
                                          : null,
                                );
                              },
                            ),
                  ),
                  if (items.isNotEmpty && state != SyncState.synced) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _getStateColor(state),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          setState(() => _isLoading = true);
                          bool success = false;

                          if (state == SyncState.appOnly) {
                            success = await BackupService.saveToBackup(items);
                          } else if (state == SyncState.backupOnly &&
                              payload != null) {
                            success = await BackupService.loadIntoApp(
                              items,
                              payload,
                            );
                          } else if (state == SyncState.mismatch) {
                            final choice = await showDialog<bool>(
                              context: context,
                              builder:
                                  (context) => AlertDialog(
                                    backgroundColor: const Color(0xFF1E1E2E),
                                    title: const Text(
                                      'Bulk Resolve Mismatches',
                                      style: TextStyle(color: Colors.white),
                                    ),
                                    content: const Text(
                                      'Do you want to overwrite the Backup file with all your Local App versions of these items?',
                                      style: TextStyle(color: Colors.white70),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed:
                                            () => Navigator.pop(context, false),
                                        child: const Text(
                                          'Cancel',
                                          style: TextStyle(color: Colors.grey),
                                        ),
                                      ),
                                      ElevatedButton(
                                        onPressed:
                                            () => Navigator.pop(context, true),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.redAccent,
                                        ),
                                        child: const Text(
                                          'Resolve with App Version',
                                        ),
                                      ),
                                    ],
                                  ),
                            );
                            if (choice == true) {
                              success = await BackupService.saveToBackup(items);
                            } else {
                              setState(() => _isLoading = false);
                              return;
                            }
                          }

                          if (mounted) {
                            setState(() => _isLoading = false);
                            final messenger = ScaffoldMessenger.of(
                              this.context,
                            );
                            if (success) {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: const Text(
                                    'Bulk synchronization completed successfully!',
                                  ),
                                  backgroundColor: Colors.greenAccent[700],
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                              _loadSyncItems();
                              _reloadProviders();
                            } else {
                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text('Bulk synchronization failed.'),
                                  backgroundColor: Colors.redAccent,
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          }
                        },
                        child: Text(
                          state == SyncState.appOnly
                              ? 'Save All to Backup'
                              : state == SyncState.backupOnly
                              ? 'Load All into App'
                              : 'Resolve All using App Version',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSyncListTab(List<SyncItem> items, {bool isAssetTab = false}) {
    if (items.isEmpty) {
      return const Center(
        child: Text(
          'No items found in this category.',
          style: TextStyle(color: Colors.white38, fontSize: 14),
        ),
      );
    }

    final allCategoryIds = items.map((i) => i.id).toSet();
    final isAllSelected = allCategoryIds.every(
      (id) => _selectedItemIds.contains(id),
    );
    final isAnySelected =
        allCategoryIds.any((id) => _selectedItemIds.contains(id)) &&
        !isAllSelected;

    return Column(
      children: [
        // Select All Header Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: Colors.black.withValues(alpha: 0.2),
          child: Row(
            children: [
              Checkbox(
                value: isAllSelected ? true : (isAnySelected ? null : false),
                tristate: true,
                activeColor: AppColors.primary,
                checkColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
                onChanged: (val) {
                  setState(() {
                    if (val == true) {
                      _selectedItemIds.addAll(allCategoryIds);
                    } else {
                      _selectedItemIds.removeAll(allCategoryIds);
                    }
                  });
                },
              ),
              const SizedBox(width: 8),
              const Text(
                'Select All Category Items',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Text(
                '${items.length} items',
                style: const TextStyle(color: Colors.white30, fontSize: 11),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 90.0),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final isChecked = _selectedItemIds.contains(item.id);

              return _buildSyncItemRow(item, isChecked, isAssetTab);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSyncItemRow(SyncItem item, bool isChecked, bool showAssetBadge) {
    String stateLabel = _getStateText(item.state);
    Color stateColor = _getStateColor(item.state);

    Widget itemContent = const SizedBox.shrink();
    if (item.category == 'teams' ||
        item.category == 'rosters' ||
        item.category == 'regional_dexes') {
      if (item.pokemonIds.isNotEmpty) {
        itemContent = Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Row(
            children:
                item.pokemonIds.take(6).map((pId) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: OfflineImage(
                        pokemonId: pId,
                        width: 32,
                        height: 32,
                      ),
                    ),
                  );
                }).toList(),
          ),
        );
      }
    } else if (item.category == 'moves' && item.extraData != null) {
      final moveType =
          item.extraData!['type']?.toString().toUpperCase() ?? 'NORMAL';
      final moveClass =
          item.extraData!['damage_class']?.toString() ?? 'special';
      final movePower = item.extraData!['power']?.toString() ?? '—';
      final moveAcc = item.extraData!['accuracy']?.toString() ?? '—';

      itemContent = Padding(
        padding: const EdgeInsets.only(top: 6.0),
        child: Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            _buildMoveBadge('Type', moveType, _getTypeColor(moveType)),
            _buildMoveBadge('Class', moveClass, Colors.purpleAccent),
            _buildMoveBadge('Power', movePower, Colors.redAccent),
            _buildMoveBadge('Accuracy', moveAcc, Colors.amberAccent),
          ],
        ),
      );
    } else if (item.category == 'fakemon' && item.pokemonIds.isNotEmpty) {
      itemContent = Padding(
        padding: const EdgeInsets.only(top: 8.0),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: OfflineImage(
            pokemonId: item.pokemonIds.first,
            width: 36,
            height: 36,
          ),
        ),
      );
    }

    Widget trailingButton;
    switch (item.state) {
      case SyncState.appOnly:
        trailingButton = TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: stateColor,
            textStyle: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          onPressed: () async {
            setState(() => _isLoading = true);
            await BackupService.saveToBackup([item]);
            _loadSyncItems();
            _reloadProviders();
          },
          icon: const Icon(Icons.backup_outlined, size: 14),
          label: const Text('Save'),
        );
        break;
      case SyncState.backupOnly:
        trailingButton = TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: stateColor,
            textStyle: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          onPressed: () async {
            final payload = await BackupService.loadBackupPayload();
            if (payload != null) {
              setState(() => _isLoading = true);
              await BackupService.loadIntoApp([item], payload);
              _loadSyncItems();
              _reloadProviders();
            }
          },
          icon: const Icon(Icons.restore_rounded, size: 14),
          label: const Text('Load'),
        );
        break;
      case SyncState.mismatch:
        trailingButton = IconButton(
          icon: const Icon(
            Icons.compare_arrows_rounded,
            size: 18,
            color: Colors.amber,
          ),
          tooltip: 'Compare',
          onPressed: () => _handleCompareAndResolve(item),
        );
        break;
      case SyncState.synced:
        trailingButton = const SizedBox.shrink();
        break;
    }

    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.white10, width: 0.5)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Row(
        children: [
          Checkbox(
            value: isChecked,
            activeColor: AppColors.primary,
            checkColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
            onChanged: (val) {
              setState(() {
                if (val == true) {
                  _selectedItemIds.add(item.id);
                } else {
                  _selectedItemIds.remove(item.id);
                }
              });
            },
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.name.replaceAll('-', ' ').toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: stateColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: stateColor.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Text(
                        stateLabel,
                        style: TextStyle(
                          color: stateColor,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (showAssetBadge) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Text(
                          item.category.toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                itemContent,
              ],
            ),
          ),
          const SizedBox(width: 12),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              trailingButton,
              if (item.localVal != null || item.remoteVal != null) ...[
                const SizedBox(width: 4),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: Colors.white30,
                  ),
                  onPressed: () async {
                    final isLocal = item.localVal != null;
                    final isRemote = item.remoteVal != null;

                    final confirm = await showDialog<bool>(
                      context: context,
                      builder:
                          (context) => AlertDialog(
                            backgroundColor: const Color(0xFF1E1E2E),
                            title: const Text(
                              'Delete Item',
                              style: TextStyle(color: Colors.white),
                            ),
                            content: Text(
                              'Delete "${item.name.replaceAll('-', ' ').toUpperCase()}" from ${isLocal && isRemote
                                  ? 'both App and Backup File'
                                  : isLocal
                                  ? 'App'
                                  : 'Backup File'}?',
                              style: const TextStyle(color: Colors.white70),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context, false),
                                child: const Text(
                                  'Cancel',
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red,
                                ),
                                onPressed: () => Navigator.pop(context, true),
                                child: const Text(
                                  'Delete',
                                  style: TextStyle(color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                    );

                    if (confirm != true) return;

                    setState(() => _isLoading = true);
                    if (isLocal) {
                      await BackupService.deleteFromApp([item]);
                    }
                    if (isRemote) {
                      await BackupService.deleteFromBackup([item]);
                    }

                    _loadSyncItems();
                    _reloadProviders();
                  },
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMoveBadge(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildMultiSelectBottomBar() {
    final count = _selectedItemIds.length;
    final selectedItems =
        _syncItems.where((i) => _selectedItemIds.contains(i.id)).toList();
    final hasAppOnly = selectedItems.any(
      (i) => i.state == SyncState.appOnly || i.state == SyncState.mismatch,
    );
    final hasBackupOnly = selectedItems.any(
      (i) => i.state == SyncState.backupOnly || i.state == SyncState.mismatch,
    );

    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E2E).withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.5),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Row(
              children: [
                Text(
                  '$count selected',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                if (hasAppOnly)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: _handleSaveSelected,
                    icon: const Icon(Icons.backup_outlined, size: 16),
                    label: const Text('Save', style: TextStyle(fontSize: 12)),
                  ),
                if (hasAppOnly && hasBackupOnly) const SizedBox(width: 8),
                if (hasBackupOnly)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal[700],
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: _handleLoadSelected,
                    icon: const Icon(Icons.restore_rounded, size: 16),
                    label: const Text('Load', style: TextStyle(fontSize: 12)),
                  ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.redAccent,
                  ),
                  onPressed: _handleDeleteSelected,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsTab() {
    final bool isZipFileActive = _chosenBackupZipPath != null;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'BACKUP ZIP FILE',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: Colors.white38,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 14),

          // Active Backup ZIP File Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(
                alpha: isZipFileActive ? 0.04 : 0.02,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color:
                    isZipFileActive
                        ? AppColors.primary.withValues(alpha: 0.3)
                        : Colors.white.withValues(alpha: 0.06),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Active Backup ZIP',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (isZipFileActive)
                      GestureDetector(
                        onTap: _handleUnchooseBackupJson,
                        child: const Text(
                          'Use Default',
                          style: TextStyle(
                            color: Colors.redAccent,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.04),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.archive_rounded,
                        color:
                            isZipFileActive ? AppColors.accent : Colors.white54,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isZipFileActive
                                ? _chosenBackupZipPath!
                                : 'Default app backup (pokedex_backup.zip)',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _resolvedBackupFilePath,
                            style: TextStyle(
                              color: Colors.grey[500],
                              fontSize: 10,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _handleChooseBackupJson,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.3),
                            ),
                          ),
                          child: const Icon(
                            Icons.file_open_rounded,
                            color: AppColors.accent,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'ABOUT DATA SYNC',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: Colors.white38,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.02),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: const Text(
              'Synchronization works by comparing unique identifiers of your teams, rosters, regional dexes, custom Fakemon, custom moves, and custom abilities between the app database and your backup ZIP file (pokedex_backup.zip).\n\nItems that match in contents are marked "Up to Date". If they are only on your phone or in the file, you can copy them over individually or in bulk. If the same item has been modified in both locations, a "Compare" button lets you review details side-by-side and choose which version to keep.',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getTypeColor(String type) {
    switch (type.toLowerCase()) {
      case 'fire':
        return Colors.orangeAccent;
      case 'water':
        return Colors.blueAccent;
      case 'grass':
        return Colors.greenAccent;
      case 'electric':
        return Colors.amber;
      case 'ice':
        return Colors.cyanAccent;
      case 'fighting':
        return Colors.redAccent;
      case 'poison':
        return Colors.purpleAccent;
      case 'ground':
        return Colors.brown;
      case 'flying':
        return Colors.indigoAccent;
      case 'psychic':
        return Colors.pinkAccent;
      case 'bug':
        return Colors.lightGreenAccent;
      case 'rock':
        return Colors.grey;
      case 'ghost':
        return Colors.purple;
      case 'dragon':
        return Colors.deepPurpleAccent;
      case 'dark':
        return Colors.blueGrey;
      case 'steel':
        return Colors.blueGrey;
      case 'fairy':
        return Colors.pink;
      default:
        return Colors.white54;
    }
  }
}
