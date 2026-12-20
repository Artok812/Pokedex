import 'dart:ui';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';
import '../services/backup_service.dart';
import '../providers/team_provider.dart';
import '../providers/roster_provider.dart';
import '../providers/regional_dex_provider.dart';
import '../providers/pokemon_provider.dart';
import '../models/pokemon.dart';
import '../utils/app_colors.dart';
import '../widgets/offline_image.dart';
import 'package:file_picker/file_picker.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> with SingleTickerProviderStateMixin {
  bool _isLoading = false;
  String? _lastBackupTime;
  String? _customBackupDirectory;
  String _resolvedBackupFilePath = '';
  List<SyncItem> _syncItems = [];
  final Set<String> _selectedItemIds = {};
  bool _isCustomDirectoryInaccessible = false;
  String? _chosenBackupJsonPath;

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
      final customDir = await BackupService.getCustomBackupDirectory();
      final chosenJsonPath = await BackupService.getChosenBackupJsonPath();
      bool isInaccessible = false;
      if (customDir != null) {
        isInaccessible = !await BackupService.isDirectoryAccessible(customDir);
      }

      final items = await BackupService.getSyncItems();
      final lastTime = await BackupService.getLastBackupTime();
      final path = await BackupService.getSyncFilePath();

      if (mounted) {
        setState(() {
          _syncItems = items;
          _lastBackupTime = lastTime;
          _customBackupDirectory = customDir;
          _chosenBackupJsonPath = chosenJsonPath;
          _resolvedBackupFilePath = path;
          _isCustomDirectoryInaccessible = isInaccessible;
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
    final toSync = _syncItems.where((i) => _selectedItemIds.contains(i.id) && i.state != SyncState.backupOnly).toList();
    if (toSync.isEmpty) return;

    setState(() => _isLoading = true);
    final success = await BackupService.saveToBackup(toSync);
    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${toSync.length} items saved to backup successfully!'),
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

    final toRestore = _syncItems.where((i) => _selectedItemIds.contains(i.id) && i.state != SyncState.appOnly).toList();
    if (toRestore.isEmpty) return;

    setState(() => _isLoading = true);
    final success = await BackupService.loadIntoApp(toRestore, payload);
    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${toRestore.length} items loaded into app successfully!'),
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
    final selectedItems = _syncItems.where((i) => _selectedItemIds.contains(i.id)).toList();
    if (selectedItems.isEmpty) return;

    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: const Text('Delete Selected Items', style: TextStyle(color: Colors.white)),
        content: Text(
          'Choose where to delete the ${selectedItems.length} selected items. This action is permanent.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'cancel'),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'app'),
            child: const Text('Delete from App', style: TextStyle(color: Colors.redAccent)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'backup'),
            child: const Text('Delete from Backup File', style: TextStyle(color: Colors.orangeAccent)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, 'both'),
            child: const Text('Delete from Both', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (choice == null || choice == 'cancel') return;

    setState(() => _isLoading = true);
    bool success = true;

    if (choice == 'app' || choice == 'both') {
      final localItems = selectedItems.where((i) => i.localVal != null).toList();
      if (localItems.isNotEmpty) {
        success = success && await BackupService.deleteFromApp(localItems);
      }
    }
    if (choice == 'backup' || choice == 'both') {
      final remoteItems = selectedItems.where((i) => i.remoteVal != null).toList();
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
        allowedExtensions: ['json'],
      );
      if (result == null || result.files.isEmpty) return;

      setState(() => _isLoading = true);

      final pickedFile = result.files.first;
      if (pickedFile.path == null) {
        throw 'The selected file path could not be resolved.';
      }

      final filename = pickedFile.name;
      if (filename.startsWith('.trashed') || pickedFile.path!.contains('.trashed')) {
        throw 'The selected file is a temporary Android OS system file ($filename). Please select your main "pokedex_backup.json" file instead.';
      }

      final file = File(pickedFile.path!);
      if (!await file.exists()) {
        throw 'The selected file does not exist.';
      }

      final content = await file.readAsString();
      if (content.isEmpty) {
        throw 'The selected file is empty.';
      }

      // Verify the signature and structure
      final payload = BackupService.verifyAndParseBackupContent(content);
      if (payload == null) {
        throw 'Invalid backup file or signature mismatch. The file may have been modified or tampered with.';
      }

      // Set the chosen JSON path
      await BackupService.setChosenBackupJsonPath(pickedFile.path!);
      
      await _loadSyncItems();
      _reloadProviders();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Successfully selected and active backup JSON!'),
            backgroundColor: Colors.greenAccent[700],
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: const Color(0xFF1E1E2E),
            title: const Text('Invalid Backup File', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
            content: Text(
              e.toString().replaceAll('Exception: ', ''),
              style: const TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK', style: TextStyle(color: AppColors.accent)),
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
        content: const Text('Reverted back to fallback backup folder.'),
        backgroundColor: Colors.greenAccent[700],
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleSaveAll() async {
    final toSync = _syncItems.where((i) => i.state == SyncState.appOnly || i.state == SyncState.mismatch).toList();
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
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: const Text('Save All to Backup', style: TextStyle(color: Colors.white)),
        content: Text(
          'This will save all ${toSync.length} items (either only in App or Out of Sync) to the backup file, overwriting the backup versions. Proceed?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save All', style: TextStyle(color: Colors.white)),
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
            content: const Text('All local changes saved to backup successfully!'),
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

    final toSync = _syncItems.where((i) => i.state == SyncState.backupOnly || i.state == SyncState.mismatch).toList();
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
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: const Text('Load All into App', style: TextStyle(color: Colors.white)),
        content: Text(
          'This will load all ${toSync.length} items (either only in Backup or Out of Sync) into the App, overwriting any current App data. Proceed?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Load All', style: TextStyle(color: Colors.white)),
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
            content: const Text('All backup changes loaded into app successfully!'),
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
            content: Text('Resolved: kept ${keepLocal ? 'App' : 'Backup'} version.'),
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

  Future<void> _handleChangeLocation() async {
    try {
      final path = await FilePicker.getDirectoryPath();
      if (!mounted) return;
      if (path != null) {
        final accessible = await BackupService.isDirectoryAccessible(path);
        if (!accessible) {
          if (!mounted) return;
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              backgroundColor: const Color(0xFF1E1E2E),
              title: const Text('Access Denied', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
              content: const Text(
                'The selected directory is not writeable. Due to Android\'s Scoped Storage security restrictions, direct file access is blocked for shared directories like Documents or Downloads.\n\nPlease select an app-specific directory or use the Default Folder.',
                style: TextStyle(color: Colors.white70, height: 1.4),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () async {
                    Navigator.pop(context);
                    await BackupService.setCustomBackupDirectory(null);
                    _loadSyncItems();
                  },
                  child: const Text('Use Default Folder', style: TextStyle(color: Colors.white)),
                ),
              ],
            ),
          );
          return;
        }

        await BackupService.setCustomBackupDirectory(path);
        if (!mounted) return;
        _loadSyncItems();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Backup folder set to: $path'),
            backgroundColor: Colors.amber[700],
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to select directory: $e'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleResetLocation() async {
    await BackupService.setCustomBackupDirectory(null);
    if (!mounted) return;
    _loadSyncItems();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Backup folder reset to default location.'),
        backgroundColor: Colors.greenAccent[700],
        behavior: SnackBarBehavior.floating,
      ),
    );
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
    final appOnlyItems = _syncItems.where((i) => i.state == SyncState.appOnly).toList();
    final backupOnlyItems = _syncItems.where((i) => i.state == SyncState.backupOnly).toList();
    final mismatchItems = _syncItems.where((i) => i.state == SyncState.mismatch).toList();
    final syncedItems = _syncItems.where((i) => i.state == SyncState.synced).toList();

    final teamsList = _syncItems.where((i) => i.category == 'teams').toList();
    final rostersList = _syncItems.where((i) => i.category == 'rosters').toList();
    final regionalDexesList = _syncItems.where((i) => i.category == 'regional_dexes').toList();
    final assetsList = _syncItems.where((i) => i.category == 'fakemon' || i.category == 'moves' || i.category == 'abilities').toList();

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Data Synchronization',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, letterSpacing: 0.5),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            onPressed: _loadSyncItems,
          )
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
                children: [
                  const Text('Teams'),
                  _buildTabBadge(teamsList),
                ],
              ),
            ),
            Tab(
              child: Row(
                children: [
                  const Text('Rosters'),
                  _buildTabBadge(rostersList),
                ],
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
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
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
                    _buildOverviewTab(appOnlyItems, backupOnlyItems, mismatchItems, syncedItems),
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
        style: const TextStyle(fontSize: 8, color: Colors.white, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildWarningBanner() {
    if (!_isCustomDirectoryInaccessible) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 24),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Backup Folder Access Denied',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'The custom folder "${_customBackupDirectory ?? ''}" is not writeable or readable. Android Scoped Storage restricts direct file access to shared folders like Documents.',
            style: TextStyle(
              color: Colors.grey[300],
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white70,
                  textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                onPressed: _handleChangeLocation,
                child: const Text('Choose Other Folder'),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent.withValues(alpha: 0.2),
                  foregroundColor: Colors.redAccent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                ),
                onPressed: _handleResetLocation,
                child: const Text('Use Default Folder', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ],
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
          _buildWarningBanner(),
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
                )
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
                          color: (allSynced ? Colors.green : AppColors.primary).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: (allSynced ? Colors.green : AppColors.primary).withValues(alpha: 0.25)),
                        ),
                        child: Icon(
                          allSynced ? Icons.cloud_done_rounded : Icons.sync_problem_rounded,
                          size: 32,
                          color: allSynced ? Colors.greenAccent : AppColors.accent,
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              allSynced ? 'All Data Up to Date!' : 'Data Sync Pending',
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
                      const Icon(Icons.history_toggle_off_rounded, size: 14, color: Colors.white38),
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
                () => _showStateDetailBottomSheet('Only in App', SyncState.appOnly, appOnlyItems),
              ),
              _buildOverviewCountCard(
                'Only in Backup',
                backupOnly,
                const Color(0xFFFF9100),
                Icons.drive_folder_upload_rounded,
                () => _showStateDetailBottomSheet('Only in Backup', SyncState.backupOnly, backupOnlyItems),
              ),
              _buildOverviewCountCard(
                'Out of Sync',
                mismatch,
                const Color(0xFFFF1744),
                Icons.difference_rounded,
                () => _showStateDetailBottomSheet('Out of Sync', SyncState.mismatch, mismatchItems),
              ),
              _buildOverviewCountCard(
                'Up to Date',
                synced,
                const Color(0xFF00E676),
                Icons.check_circle_outline_rounded,
                () => _showStateDetailBottomSheet('Up to Date', SyncState.synced, syncedItems),
              ),
            ],
          ),
          const SizedBox(height: 32),

          // All Action Buttons
          if (!allSynced && totalCount > 0) ...[
            const Text(
              'BULK SYNC OPTIONS',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white38, letterSpacing: 1.5),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: const LinearGradient(colors: [AppColors.primary, Color(0xFF673AB7)]),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.3),
                          blurRadius: 15,
                          offset: const Offset(0, 5),
                        )
                      ],
                    ),
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: _handleSaveAll,
                      icon: const Icon(Icons.backup_outlined, color: Colors.white, size: 18),
                      label: const Text(
                        'Save All to Backup',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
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
                      border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                      color: Colors.white.withValues(alpha: 0.02),
                    ),
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide.none,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: _handleLoadAll,
                      icon: const Icon(Icons.restore_rounded, color: Colors.white, size: 18),
                      label: const Text(
                        'Load All into App',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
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

  Widget _buildOverviewCountCard(String title, int count, Color color, IconData icon, VoidCallback onTap) {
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
                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$count',
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      title,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white38),
                    ),
                  ],
                )
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showStateDetailBottomSheet(String title, SyncState state, List<SyncItem> items) async {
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
                    child: items.isEmpty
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
                              if (item.category == 'teams') catIcon = Icons.group_rounded;
                              if (item.category == 'rosters') catIcon = Icons.grid_view_rounded;
                              if (item.category == 'regional_dexes') catIcon = Icons.auto_stories_rounded;
                              if (item.category == 'moves') catIcon = Icons.bolt_rounded;
                              if (item.category == 'abilities') catIcon = Icons.star_rounded;

                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(catIcon, color: _getStateColor(state), size: 22),
                                title: Text(
                                  item.name.replaceAll('-', ' ').toUpperCase(),
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                                subtitle: Text(
                                  item.category.toUpperCase(),
                                  style: TextStyle(color: Colors.grey[500], fontSize: 10),
                                ),
                                trailing: state == SyncState.mismatch
                                    ? ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.redAccent.withValues(alpha: 0.1),
                                          foregroundColor: Colors.redAccent,
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                        onPressed: () {
                                          Navigator.pop(ctx);
                                          _handleCompareAndResolve(item);
                                        },
                                        child: const Text('Compare', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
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
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          setState(() => _isLoading = true);
                          bool success = false;
                          
                          if (state == SyncState.appOnly) {
                            success = await BackupService.saveToBackup(items);
                          } else if (state == SyncState.backupOnly && payload != null) {
                            success = await BackupService.loadIntoApp(items, payload);
                          } else if (state == SyncState.mismatch) {
                            final choice = await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                backgroundColor: const Color(0xFF1E1E2E),
                                title: const Text('Bulk Resolve Mismatches', style: TextStyle(color: Colors.white)),
                                content: const Text('Do you want to overwrite the Backup file with all your Local App versions of these items?', style: TextStyle(color: Colors.white70)),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel', style: TextStyle(color: Colors.grey))),
                                  ElevatedButton(
                                    onPressed: () => Navigator.pop(context, true),
                                    style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                                    child: const Text('Resolve with App Version'),
                                  )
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
                            if (success) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text('Bulk synchronization completed successfully!'),
                                  backgroundColor: Colors.greenAccent[700],
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                              _loadSyncItems();
                              _reloadProviders();
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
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
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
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
    final isAllSelected = allCategoryIds.every((id) => _selectedItemIds.contains(id));
    final isAnySelected = allCategoryIds.any((id) => _selectedItemIds.contains(id)) && !isAllSelected;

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
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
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
                style: TextStyle(color: Colors.white54, fontSize: 13, fontWeight: FontWeight.bold),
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
    if (item.category == 'teams' || item.category == 'rosters' || item.category == 'regional_dexes') {
      if (item.pokemonIds.isNotEmpty) {
        itemContent = Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Row(
            children: item.pokemonIds.take(6).map((pId) {
              return Padding(
                padding: const EdgeInsets.only(right: 6.0),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: OfflineImage(pokemonId: pId, width: 32, height: 32),
                ),
              );
            }).toList(),
          ),
        );
      }
    } else if (item.category == 'moves' && item.extraData != null) {
      final moveType = item.extraData!['type']?.toString().toUpperCase() ?? 'NORMAL';
      final moveClass = item.extraData!['damage_class']?.toString() ?? 'special';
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
          child: OfflineImage(pokemonId: item.pokemonIds.first, width: 36, height: 36),
        ),
      );
    }

    Widget trailingButton;
    switch (item.state) {
      case SyncState.appOnly:
        trailingButton = TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: stateColor, textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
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
          style: TextButton.styleFrom(foregroundColor: stateColor, textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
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
          icon: const Icon(Icons.compare_arrows_rounded, size: 18, color: Colors.amber),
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
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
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
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: stateColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: stateColor.withValues(alpha: 0.2)),
                      ),
                      child: Text(
                        stateLabel,
                        style: TextStyle(color: stateColor, fontSize: 9, fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (showAssetBadge) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Text(
                          item.category.toUpperCase(),
                          style: const TextStyle(color: Colors.white54, fontSize: 9, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ]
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
                  icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.white30),
                  onPressed: () async {
                    final isLocal = item.localVal != null;
                    final isRemote = item.remoteVal != null;
                    
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        backgroundColor: const Color(0xFF1E1E2E),
                        title: const Text('Delete Item', style: TextStyle(color: Colors.white)),
                        content: Text(
                          'Delete "${item.name.replaceAll('-', ' ').toUpperCase()}" from ${isLocal && isRemote ? 'both App and Backup File' : isLocal ? 'App' : 'Backup File'}?',
                          style: const TextStyle(color: Colors.white70),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Delete', style: TextStyle(color: Colors.white)),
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
          )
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
        style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildMultiSelectBottomBar() {
    final count = _selectedItemIds.length;
    final selectedItems = _syncItems.where((i) => _selectedItemIds.contains(i.id)).toList();
    final hasAppOnly = selectedItems.any((i) => i.state == SyncState.appOnly || i.state == SyncState.mismatch);
    final hasBackupOnly = selectedItems.any((i) => i.state == SyncState.backupOnly || i.state == SyncState.mismatch);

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
            BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 20, offset: const Offset(0, 10))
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
                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                if (hasAppOnly)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, padding: const EdgeInsets.symmetric(horizontal: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                    onPressed: _handleSaveSelected,
                    icon: const Icon(Icons.backup_outlined, size: 16),
                    label: const Text('Save', style: TextStyle(fontSize: 12)),
                  ),
                if (hasAppOnly && hasBackupOnly) const SizedBox(width: 8),
                if (hasBackupOnly)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.teal[700], padding: const EdgeInsets.symmetric(horizontal: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                    onPressed: _handleLoadSelected,
                    icon: const Icon(Icons.restore_rounded, size: 16),
                    label: const Text('Load', style: TextStyle(fontSize: 12)),
                  ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                  onPressed: _handleDeleteSelected,
                )
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsTab() {
    final bool isJsonFileActive = _chosenBackupJsonPath != null;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildWarningBanner(),
          const Text(
            'PRIMARY BACKUP FILE PATH',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white38, letterSpacing: 1.5),
          ),
          const SizedBox(height: 14),

          // Primary: Active JSON File Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: isJsonFileActive ? 0.04 : 0.02),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isJsonFileActive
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
                      'Chosen Backup JSON File',
                      style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                    if (isJsonFileActive)
                      GestureDetector(
                        onTap: _handleUnchooseBackupJson,
                        child: const Text(
                          'Unchoose JSON',
                          style: TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.bold),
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
                        isJsonFileActive ? Icons.file_present_rounded : Icons.file_open_outlined,
                        color: isJsonFileActive ? AppColors.accent : Colors.white38,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (isJsonFileActive) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              margin: const EdgeInsets.only(bottom: 4),
                              decoration: BoxDecoration(
                                color: Colors.greenAccent[700]!.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'ACTIVE (PRECEDES FOLDER)',
                                style: TextStyle(color: Colors.greenAccent[400], fontSize: 8, fontWeight: FontWeight.w800),
                              ),
                            ),
                            Text(
                              _chosenBackupJsonPath!,
                              style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ] else ...[
                            const Text(
                              'No custom JSON file chosen',
                              style: TextStyle(color: Colors.white38, fontSize: 13, fontStyle: FontStyle.italic),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Reads & writes to the fallback folder below.',
                              style: TextStyle(color: Colors.grey[500], fontSize: 10),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (!isJsonFileActive) ...[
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
                              border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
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
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'FALLBACK BACKUP DIRECTORY',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white38, letterSpacing: 1.5),
          ),
          const SizedBox(height: 14),

          // Fallback settings card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: isJsonFileActive ? 0.005 : 0.02),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: isJsonFileActive ? 0.02 : 0.06)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isJsonFileActive) ...[
                  Row(
                    children: [
                      const Icon(Icons.info_outline_rounded, size: 12, color: Colors.orangeAccent),
                      const SizedBox(width: 6),
                      Text(
                        'BYPASSED (Syncing with JSON file above)',
                        style: TextStyle(color: Colors.orangeAccent[200], fontSize: 9, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Fallback Folder Destination',
                      style: TextStyle(
                        color: isJsonFileActive ? Colors.white30 : Colors.white70,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (_customBackupDirectory != null)
                      GestureDetector(
                        onTap: _handleResetLocation,
                        child: Text(
                          'Use Default Folder',
                          style: TextStyle(
                            color: isJsonFileActive ? Colors.white24 : AppColors.accent,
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
                        _customBackupDirectory != null ? Icons.folder_rounded : Icons.share_rounded,
                        color: isJsonFileActive ? Colors.white24 : Colors.white70,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _customBackupDirectory ?? 'Default System Documents Directory',
                            style: TextStyle(
                              color: isJsonFileActive ? Colors.white30 : Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _resolvedBackupFilePath,
                            style: TextStyle(color: isJsonFileActive ? Colors.white12 : Colors.grey[500], fontSize: 10),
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
                        onTap: _handleChangeLocation,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isJsonFileActive
                                ? Colors.white.withValues(alpha: 0.02)
                                : AppColors.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isJsonFileActive
                                  ? Colors.white12
                                  : AppColors.primary.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Icon(
                            Icons.folder_open_outlined,
                            color: isJsonFileActive ? Colors.white30 : AppColors.accent,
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
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white38, letterSpacing: 1.5),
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
              'Synchronization works by comparing unique identifiers of your teams, rosters, custom Fakemon, custom moves, and custom abilities between the application database and the backup JSON file.\n\nItems that match in contents are marked "Up to Date". If they are only on your phone or in the file, you can copy them over individually or in bulk. If the same item has been modified in both locations, a "Compare" button will let you review details side-by-side and choose which version to retain.',
              style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.5),
            ),
          )
        ],
      ),
    );
  }

  Color _getTypeColor(String type) {
    switch (type.toLowerCase()) {
      case 'fire': return Colors.orangeAccent;
      case 'water': return Colors.blueAccent;
      case 'grass': return Colors.greenAccent;
      case 'electric': return Colors.amber;
      case 'ice': return Colors.cyanAccent;
      case 'fighting': return Colors.redAccent;
      case 'poison': return Colors.purpleAccent;
      case 'ground': return Colors.brown;
      case 'flying': return Colors.indigoAccent;
      case 'psychic': return Colors.pinkAccent;
      case 'bug': return Colors.lightGreenAccent;
      case 'rock': return Colors.grey;
      case 'ghost': return Colors.purple;
      case 'dragon': return Colors.deepPurpleAccent;
      case 'dark': return Colors.blueGrey;
      case 'steel': return Colors.blueGrey;
      case 'fairy': return Colors.pink;
      default: return Colors.white54;
    }
  }
}

class CompareChooseDialog extends StatefulWidget {
  final SyncItem item;

  const CompareChooseDialog({
    super.key,
    required this.item,
  });

  @override
  State<CompareChooseDialog> createState() => _CompareChooseDialogState();
}

class _CompareChooseDialogState extends State<CompareChooseDialog> {
  Map<String, dynamic> _localData = {};
  Map<String, dynamic> _remoteData = {};
  String? _parseError;

  @override
  void initState() {
    super.initState();
    try {
      _localData = jsonDecode(widget.item.localVal ?? '{}') as Map<String, dynamic>;
      _remoteData = jsonDecode(widget.item.remoteVal ?? '{}') as Map<String, dynamic>;
    } catch (e) {
      _parseError = e.toString();
    }
  }

  bool _deepEquals(dynamic a, dynamic b) {
    if (identical(a, b)) return true;
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final key in a.keys) {
        if (!b.containsKey(key)) return false;
        if (!_deepEquals(a[key], b[key])) return false;
      }
      return true;
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (int i = 0; i < a.length; i++) {
        if (!_deepEquals(a[i], b[i])) return false;
      }
      return true;
    }
    return a == b;
  }

  List<Widget> _buildUnhandleJsonDiffs(Map<String, dynamic> target, Map<String, dynamic> compare, Set<String> handledKeys) {
    final List<Widget> list = [];
    final diffKeys = <String>[];
    
    final ignoredKeys = {
      'custom_image_base64',
      'custom_image_filename',
      'additional_images_backup',
    };
    
    for (final key in target.keys) {
      if (handledKeys.contains(key) || ignoredKeys.contains(key)) continue;
      final targetVal = target[key];
      final compareVal = compare[key];
      if (!_deepEquals(targetVal, compareVal)) {
        diffKeys.add(key);
      }
    }
    
    for (final key in compare.keys) {
      if (handledKeys.contains(key) || ignoredKeys.contains(key)) continue;
      if (!target.containsKey(key)) {
        diffKeys.add(key);
      }
    }
    
    diffKeys.sort();
    
    if (diffKeys.isNotEmpty) {
      list.add(const SizedBox(height: 12));
      list.add(const Text('Additional Changes:', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold)));
      list.add(const SizedBox(height: 6));
      
      for (final key in diffKeys) {
        final targetVal = target[key];
        
        final formattedKey = key.replaceAll('_', ' ').split(' ').map((word) {
          if (word.isEmpty) return '';
          return word[0].toUpperCase() + word.substring(1);
        }).join(' ');

        if (targetVal == null) {
          list.add(_buildDiffText(formattedKey, 'None (Deleted)', true));
        } else if (targetVal is String || targetVal is num || targetVal is bool) {
          list.add(_buildDiffText(formattedKey, targetVal.toString(), true));
        } else if (targetVal is List && targetVal.every((e) => e is String || e is num || e is bool)) {
          list.add(_buildDiffText(formattedKey, targetVal.join(', '), true));
        } else {
          final valStr = const JsonEncoder.withIndent('  ').convert(targetVal);
          list.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$formattedKey:', style: const TextStyle(color: Colors.amber, fontSize: 10, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Text(
                        valStr,
                        style: const TextStyle(color: Colors.white70, fontSize: 10, fontFamily: 'monospace'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
      }
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    if (_parseError != null) {
      return AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: const Text('Parse Error', style: TextStyle(color: Colors.white)),
        content: Text(
          'Failed to parse item values: $_parseError',
          style: const TextStyle(color: Colors.redAccent),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, null),
            child: const Text('Close', style: TextStyle(color: Colors.grey)),
          ),
        ],
      );
    }

    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isMobile = screenWidth < 600;

    Widget appColumn = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('APP VERSION', style: TextStyle(color: Color(0xFF2979FF), fontWeight: FontWeight.bold, fontSize: 11, letterSpacing: 0.5)),
          const SizedBox(height: 12),
          _buildDetailedDiff(_localData, _remoteData),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2979FF)),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Keep App', style: TextStyle(color: Colors.white)),
            ),
          )
        ],
      ),
    );

    Widget backupColumn = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('BACKUP VERSION', style: TextStyle(color: Color(0xFFFF9100), fontWeight: FontWeight.bold, fontSize: 11, letterSpacing: 0.5)),
          const SizedBox(height: 12),
          _buildDetailedDiff(_remoteData, _localData),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF9100)),
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep Backup', style: TextStyle(color: Colors.white)),
            ),
          )
        ],
      ),
    );

    Widget dialogBody;
    if (isMobile) {
      dialogBody = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          appColumn,
          const SizedBox(height: 16),
          backupColumn,
        ],
      );
    } else {
      dialogBody = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: appColumn),
          const SizedBox(width: 12),
          Expanded(child: backupColumn),
        ],
      );
    }

    return AlertDialog(
      backgroundColor: const Color(0xFF1E1E2E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Compare & Choose Version',
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            widget.item.name.replaceAll('-', ' ').toUpperCase(),
            style: const TextStyle(color: AppColors.accent, fontSize: 13, fontWeight: FontWeight.bold),
          ),
        ],
      ),
      content: SizedBox(
        width: screenWidth * 0.95,
        height: MediaQuery.of(context).size.height * (isMobile ? 0.75 : 0.6),
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: dialogBody,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, null),
          child: const Text('Close / Keep Both (No Change)', style: TextStyle(color: Colors.grey)),
        )
      ],
    );
  }

  Widget _buildFakemonImage(String path) {
    if (path.isEmpty) {
      return const Icon(Icons.image_not_supported_rounded, size: 40, color: Colors.white24);
    }
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return CachedNetworkImage(
        imageUrl: path,
        width: 70,
        height: 70,
        fit: BoxFit.contain,
        placeholder: (_, __) => const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        errorWidget: (_, __, ___) => const Icon(Icons.image_not_supported_rounded, size: 40, color: Colors.white24),
      );
    } else {
      final file = File(path);
      if (file.existsSync()) {
        return Image.file(
          file,
          width: 70,
          height: 70,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Icon(Icons.image_not_supported_rounded, size: 40, color: Colors.white24),
        );
      }
    }
    return const Icon(Icons.image_not_supported_rounded, size: 40, color: Colors.white24);
  }

  Widget _buildDetailedDiff(Map<String, dynamic> target, Map<String, dynamic> compare) {
    if (widget.item.category == 'teams') {
      final String name = target['name'] ?? 'Unnamed Team';
      final List members = target['members'] as List? ?? [];
      final List compareMembers = compare['members'] as List? ?? [];

      final List<Widget> memberDiffs = [];
      for (int idx = 0; idx < 6; idx++) {
        final targetMember = idx < members.length ? members[idx] : null;
        final compareMember = idx < compareMembers.length ? compareMembers[idx] : null;

        bool isSlotDifferent = false;
        bool isPIdDifferent = false;
        bool isAbilityDifferent = false;
        bool isItemDifferent = false;
        bool isNatureDifferent = false;
        bool isMovesDifferent = false;
        bool isEvsDifferent = false;
        bool isIvsDifferent = false;

        if (targetMember == null && compareMember == null) {
          isSlotDifferent = false;
        } else if (targetMember == null || compareMember == null) {
          isSlotDifferent = true;
        } else {
          final targetP = targetMember['pokemon'];
          final compareP = compareMember['pokemon'];
          final targetPId = targetP?['id'];
          final comparePId = compareP?['id'];
          final targetAbility = targetMember['selectedAbility'];
          final compareAbility = compareMember['selectedAbility'];
          final targetItem = targetMember['heldItem'];
          final compareItem = compareMember['heldItem'];
          final targetNature = targetMember['selectedNature'];
          final compareNature = compareMember['selectedNature'];

          isPIdDifferent = targetPId != comparePId;
          isAbilityDifferent = targetAbility != compareAbility;
          isItemDifferent = targetItem != compareItem;
          isNatureDifferent = targetNature != compareNature;

          // Moves check
          final List targetMoves = targetMember['selectedMoves'] as List? ?? [];
          final List compareMoves = compareMember['selectedMoves'] as List? ?? [];
          if (targetMoves.length != compareMoves.length) {
            isMovesDifferent = true;
          } else {
            for (int i = 0; i < targetMoves.length; i++) {
              if (targetMoves[i]?.toString() != compareMoves[i]?.toString()) {
                isMovesDifferent = true;
                break;
              }
            }
          }

          // EVs check
          final Map targetEvs = targetMember['evs'] as Map? ?? {};
          final Map compareEvs = compareMember['evs'] as Map? ?? {};
          for (final k in targetEvs.keys) {
            if (targetEvs[k] != compareEvs[k]) {
              isEvsDifferent = true;
              break;
            }
          }

          // IVs check
          final Map targetIvs = targetMember['ivs'] as Map? ?? {};
          final Map compareIvs = compareMember['ivs'] as Map? ?? {};
          for (final k in targetIvs.keys) {
            if (targetIvs[k] != compareIvs[k]) {
              isIvsDifferent = true;
              break;
            }
          }

          if (isPIdDifferent ||
              isAbilityDifferent ||
              isItemDifferent ||
              isNatureDifferent ||
              isMovesDifferent ||
              isEvsDifferent ||
              isIvsDifferent) {
            isSlotDifferent = true;
          }
        }

        if (isSlotDifferent) {
          if (targetMember == null) {
            memberDiffs.add(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text('Slot ${idx + 1}: Empty Slot (Removed)', style: const TextStyle(color: Colors.white24, fontSize: 12)),
              ),
            );
          } else if (compareMember == null) {
            final pName = targetMember['pokemon']?['name'] ?? 'Unknown';
            final pId = targetMember['pokemon']?['id'] as int?;
            final ability = targetMember['selectedAbility'] ?? 'None';
            final heldItem = targetMember['heldItem'] ?? 'None';
            final nature = targetMember['selectedNature'] ?? 'Hardy';
            final List targetMoves = targetMember['selectedMoves'] as List? ?? [];
            final List<String> activeMoves = targetMoves.whereType<String>().toList();

            memberDiffs.add(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    if (pId != null) OfflineImage(pokemonId: pId, width: 24, height: 24),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Slot ${idx + 1}: ${formatPokemonName(pName)} (Added)', style: const TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.bold)),
                          Text('Ability: $ability | Item: $heldItem | Nature: $nature', style: const TextStyle(color: Colors.white70, fontSize: 9)),
                          if (activeMoves.isNotEmpty)
                            Text('Moves: ${activeMoves.map((m) => m.replaceAll('-', ' ')).join(', ')}', style: const TextStyle(color: Colors.white30, fontSize: 9)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          } else {
            final pName = targetMember['pokemon']?['name'] ?? 'Unknown';
            final pId = targetMember['pokemon']?['id'] as int?;
            final ability = targetMember['selectedAbility'] ?? 'None';
            final heldItem = targetMember['heldItem'] ?? 'None';
            final nature = targetMember['selectedNature'] ?? 'Hardy';

            // Build Ability widget
            final abilityWidget = Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Ability: ', style: TextStyle(color: Colors.white30, fontSize: 9)),
                  TextSpan(
                    text: isAbilityDifferent ? '$ability (Modified)' : ability,
                    style: TextStyle(
                      color: isAbilityDifferent ? Colors.amber : Colors.white70,
                      fontWeight: isAbilityDifferent ? FontWeight.bold : FontWeight.normal,
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            );

            // Build Item widget
            final itemWidget = Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Item: ', style: TextStyle(color: Colors.white30, fontSize: 9)),
                  TextSpan(
                    text: isItemDifferent ? '$heldItem (Modified)' : heldItem,
                    style: TextStyle(
                      color: isItemDifferent ? Colors.amber : Colors.white70,
                      fontWeight: isItemDifferent ? FontWeight.bold : FontWeight.normal,
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            );

            // Build Nature widget
            final natureWidget = Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Nature: ', style: TextStyle(color: Colors.white30, fontSize: 9)),
                  TextSpan(
                    text: isNatureDifferent ? '$nature (Modified)' : nature,
                    style: TextStyle(
                      color: isNatureDifferent ? Colors.amber : Colors.white70,
                      fontWeight: isNatureDifferent ? FontWeight.bold : FontWeight.normal,
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            );

            // Build Moves widget
            final List targetMoves = targetMember['selectedMoves'] as List? ?? [];
            final List compareMoves = compareMember['selectedMoves'] as List? ?? [];
            List<InlineSpan> moveSpans = [];
            for (int mIdx = 0; mIdx < 4; mIdx++) {
              final tMove = mIdx < targetMoves.length ? targetMoves[mIdx]?.toString() : null;
              final cMove = mIdx < compareMoves.length ? compareMoves[mIdx]?.toString() : null;
              final tMoveClean = tMove != null ? tMove.replaceAll('-', ' ') : 'None';
              final bool isMoveDiff = tMove != cMove;
              if (tMove != null || isMoveDiff) {
                moveSpans.add(
                  TextSpan(
                    text: isMoveDiff ? '$tMoveClean (Modified)  ' : '$tMoveClean  ',
                    style: TextStyle(
                      color: isMoveDiff ? Colors.amber : Colors.white54,
                      fontWeight: isMoveDiff ? FontWeight.bold : FontWeight.normal,
                      fontSize: 9,
                    ),
                  ),
                );
              }
            }

            // Build EVs widget
            final Map targetEvs = targetMember['evs'] as Map? ?? {};
            final Map compareEvs = compareMember['evs'] as Map? ?? {};
            final statKeys = ['hp', 'attack', 'defense', 'special-attack', 'special-defense', 'speed'];
            final statLabels = {'hp': 'HP', 'attack': 'Atk', 'defense': 'Def', 'special-attack': 'SpA', 'special-defense': 'SpD', 'speed': 'Spe'};
            List<InlineSpan> evSpans = [];
            for (final k in statKeys) {
              final tVal = targetEvs[k] ?? 0;
              final cVal = compareEvs[k] ?? 0;
              final bool isEvDiff = tVal != cVal;
              evSpans.add(
                TextSpan(
                  text: isEvDiff ? '${statLabels[k]}: $tVal (Mod)  ' : '${statLabels[k]}: $tVal  ',
                  style: TextStyle(
                    color: isEvDiff ? Colors.amber : Colors.white30,
                    fontWeight: isEvDiff ? FontWeight.bold : FontWeight.normal,
                    fontSize: 9,
                  ),
                ),
              );
            }

            // Build IVs widget
            final Map targetIvs = targetMember['ivs'] as Map? ?? {};
            final Map compareIvs = compareMember['ivs'] as Map? ?? {};
            List<InlineSpan> ivSpans = [];
            for (final k in statKeys) {
              final tVal = targetIvs[k] ?? 31;
              final cVal = compareIvs[k] ?? 31;
              final bool isIvDiff = tVal != cVal;
              ivSpans.add(
                TextSpan(
                  text: isIvDiff ? '${statLabels[k]}: $tVal (Mod)  ' : '${statLabels[k]}: $tVal  ',
                  style: TextStyle(
                    color: isIvDiff ? Colors.amber : Colors.white30,
                    fontWeight: isIvDiff ? FontWeight.bold : FontWeight.normal,
                    fontSize: 9,
                  ),
                ),
              );
            }

            memberDiffs.add(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (pId != null) Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: OfflineImage(pokemonId: pId, width: 24, height: 24),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Slot ${idx + 1}: ${formatPokemonName(pName)}${isPIdDifferent ? " (Changed)" : ""}',
                            style: TextStyle(
                              color: isPIdDifferent ? Colors.amber : Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Wrap(
                            spacing: 12,
                            runSpacing: 2,
                            children: [
                              abilityWidget,
                              itemWidget,
                              natureWidget,
                            ],
                          ),
                          if (moveSpans.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text.rich(
                              TextSpan(
                                children: [
                                  const TextSpan(text: 'Moves: ', style: TextStyle(color: Colors.white30, fontSize: 9)),
                                  ...moveSpans,
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 2),
                          Text.rich(
                            TextSpan(
                              children: [
                                const TextSpan(text: 'EVs: ', style: TextStyle(color: Colors.white30, fontSize: 9)),
                                ...evSpans,
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text.rich(
                            TextSpan(
                              children: [
                                const TextSpan(text: 'IVs: ', style: TextStyle(color: Colors.white30, fontSize: 9)),
                                ...ivSpans,
                              ],
                            ),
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
      }

      final List<Widget> children = [];
      if (target['name'] != compare['name']) {
        children.add(_buildDiffText('Team Name', name, true));
      }
      if (memberDiffs.isNotEmpty) {
        children.add(const SizedBox(height: 12));
        children.add(const Text('Different Members:', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold)));
        children.add(const SizedBox(height: 6));
        children.addAll(memberDiffs);
      }
      children.addAll(_buildUnhandleJsonDiffs(target, compare, {'name', 'members'}));
      if (children.isEmpty) {
        children.add(const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text('No differences in this section.', style: TextStyle(color: Colors.white30, fontSize: 12)),
        ));
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
    }

    if (widget.item.category == 'rosters') {
      final String name = target['name'] ?? 'Unnamed Roster';
      final List members = target['members'] as List? ?? [];
      final List compareMembers = compare['members'] as List? ?? [];
      final List subTeams = target['teams'] as List? ?? [];
      final List compareSubTeams = compare['teams'] as List? ?? [];

      // Compare pool members
      final List<Widget> poolDiffs = [];
      for (final m in members) {
        final mId = m['id'];
        final pName = m['pokemon']?['name'] ?? 'Unknown';
        final pId = m['pokemon']?['id'] as int?;
        final ability = m['selectedAbility'] ?? 'None';
        
        final compM = compareMembers.firstWhere((cm) => cm['id'] == mId, orElse: () => null);
        if (compM == null) {
          poolDiffs.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  if (pId != null) OfflineImage(pokemonId: pId, width: 20, height: 20),
                  const SizedBox(width: 6),
                  Text('[ADDED] ${formatPokemonName(pName)}', style: const TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          );
        } else {
          final bool abilityDiff = m['selectedAbility'] != compM['selectedAbility'];
          
          final Map targetPok = m['pokemon'] as Map? ?? {};
          final Map comparePok = compM['pokemon'] as Map? ?? {};
          
          bool pokeDiff = false;
          List<String> pokeChanges = [];
          if (targetPok['name'] != comparePok['name']) {
            pokeDiff = true;
            pokeChanges.add('Name');
          }
          if (targetPok['height'] != comparePok['height']) {
            pokeDiff = true;
            pokeChanges.add('Height');
          }
          if (targetPok['weight'] != comparePok['weight']) {
            pokeDiff = true;
            pokeChanges.add('Weight');
          }
          
          // Stats check
          final targetStats = targetPok['stats'] as List? ?? [];
          final compareStats = comparePok['stats'] as List? ?? [];
          bool statsDiff = false;
          if (targetStats.length != compareStats.length) {
            statsDiff = true;
          } else {
            for (int i = 0; i < targetStats.length; i++) {
              if (targetStats[i]?['base_stat'] != compareStats[i]?['base_stat']) {
                statsDiff = true;
                break;
              }
            }
          }
          if (statsDiff) {
            pokeDiff = true;
            pokeChanges.add('Stats');
          }
          
          // Custom relation check
          if (targetPok['customRelationType'] != comparePok['customRelationType'] ||
              targetPok['customRelationTarget'] != comparePok['customRelationTarget'] ||
              targetPok['customRelationMethod'] != comparePok['customRelationMethod']) {
            pokeDiff = true;
            pokeChanges.add('Evolution/Relation');
          }
          if (targetPok['customDescription'] != comparePok['customDescription']) {
            pokeDiff = true;
            pokeChanges.add('Description');
          }

          if (abilityDiff || pokeDiff) {
            final List<String> changeDetails = [];
            if (abilityDiff) {
              changeDetails.add('Ability: $ability (Modified)');
            } else {
              changeDetails.add('Ability: $ability');
            }
            if (pokeChanges.isNotEmpty) {
              changeDetails.add('Pokemon changes: ${pokeChanges.join(", ")}');
            }
            poolDiffs.add(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    if (pId != null) OfflineImage(pokemonId: pId, width: 20, height: 20),
                    const SizedBox(width: 6),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('[CHANGED] ${formatPokemonName(pName)}', style: const TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.bold)),
                        Text(changeDetails.join(' | '), style: const TextStyle(color: Colors.white70, fontSize: 9)),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }
        }
      }

      // Compare sub-teams
      final List<Widget> subTeamDiffs = [];
      for (final t in subTeams) {
        final tId = t['id'];
        final tName = t['name'] ?? 'Unnamed Team';
        
        final compT = compareSubTeams.firstWhere((ct) => ct['id'] == tId, orElse: () => null);
        if (compT == null) {
          subTeamDiffs.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text('[ADDED] $tName', style: const TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.bold)),
            ),
          );
        } else {
          final bool nameDiff = t['name'] != compT['name'];
          final List tSlots = t['slots'] as List? ?? [];
          final List compSlots = compT['slots'] as List? ?? [];
          
          List<Widget> slotChangesWidgets = [];
          
          for (int i = 0; i < 6; i++) {
            final s1 = i < tSlots.length ? tSlots[i] : null;
            final s2 = i < compSlots.length ? compSlots[i] : null;
            
            final s1MemberId = s1?['rosterMemberId'];
            final s2MemberId = s2?['rosterMemberId'];
            final s1Item = s1?['heldItem'];
            final s2Item = s2?['heldItem'];
            
            if (s1MemberId != s2MemberId || s1Item != s2Item) {
              String s1Name = 'Empty';
              if (s1MemberId != null) {
                final m = members.firstWhere((m) => m['id'] == s1MemberId, orElse: () => null);
                if (m != null) {
                  s1Name = formatPokemonName(m['pokemon']?['name'] ?? 'Unknown');
                }
              }
              
              String details = '';
              if (s1MemberId != s2MemberId) {
                details += 'Member: $s1Name (Changed)';
              } else {
                details += 'Member: $s1Name';
              }
              
              if (s1Item != s2Item) {
                details += ' | Item: ${s1Item ?? "None"} (Changed)';
              } else if (s1Item != null) {
                details += ' | Item: $s1Item';
              }
              
              slotChangesWidgets.add(
                Padding(
                  padding: const EdgeInsets.only(left: 12, top: 2),
                  child: Text('Slot ${i + 1}: $details', style: const TextStyle(color: Colors.amber, fontSize: 9)),
                ),
              );
            }
          }
          
          if (nameDiff || slotChangesWidgets.isNotEmpty) {
            subTeamDiffs.add(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('[CHANGED] $tName', style: const TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.bold)),
                    ...slotChangesWidgets,
                  ],
                ),
              ),
            );
          }
        }
      }

      final List<Widget> children = [];
      if (target['name'] != compare['name']) {
        children.add(_buildDiffText('Roster Name', name, true));
      }
      if (poolDiffs.isNotEmpty) {
        children.add(const SizedBox(height: 12));
        children.add(const Text('Pool Changes:', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold)));
        children.add(const SizedBox(height: 6));
        children.addAll(poolDiffs);
      }
      if (subTeamDiffs.isNotEmpty) {
        children.add(const SizedBox(height: 12));
        children.add(const Text('Sub-Team Changes:', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold)));
        children.add(const SizedBox(height: 6));
        children.addAll(subTeamDiffs);
      }
      children.addAll(_buildUnhandleJsonDiffs(target, compare, {'name', 'members', 'teams'}));
      if (children.isEmpty) {
        children.add(const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text('No differences in this section.', style: TextStyle(color: Colors.white30, fontSize: 12)),
        ));
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
    }

    if (widget.item.category == 'regional_dexes') {
      final String name = target['name'] ?? 'Unnamed Regional Dex';
      final List ids = target['pokemonIds'] as List? ?? [];
      final List compareIds = compare['pokemonIds'] as List? ?? [];
      final List<Widget> children = [];

      if (target['name'] != compare['name']) {
        children.add(_buildDiffText('Dex Name', name, true));
      }
      if ((target['notes'] ?? '') != (compare['notes'] ?? '')) {
        final notesStr = (target['notes'] ?? '').toString();
        children.add(_buildDiffText('Notes', notesStr.isEmpty ? '(Empty)' : notesStr, true));
      }
      if ((target['tagOverrides']?.toString() ?? '') != (compare['tagOverrides']?.toString() ?? '')) {
        final overrides = target['tagOverrides'] as Map? ?? {};
        children.add(_buildDiffText('Tag Overrides', '${overrides.length} edited entries', true));
      }
      if (ids.length != compareIds.length || ids.toString() != compareIds.toString()) {
        children.add(Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Entries: ${ids.length} Pokémon',
            style: const TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ));
        children.add(const SizedBox(height: 6));
        children.add(Wrap(
          spacing: 6,
          runSpacing: 6,
          children: ids.take(12).map((rawId) {
            final pId = rawId is int ? rawId : int.tryParse(rawId.toString());
            if (pId == null) return const SizedBox.shrink();
            return OfflineImage(pokemonId: pId, width: 24, height: 24);
          }).toList(),
        ));
      }
      children.addAll(_buildUnhandleJsonDiffs(target, compare, {'name', 'pokemonIds', 'notes', 'tagOverrides'}));
      if (children.isEmpty) {
        children.add(const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text('No differences in this section.', style: TextStyle(color: Colors.white30, fontSize: 12)),
        ));
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
    }

    if (widget.item.category == 'fakemon') {
      final String name = target['name'] ?? 'Unnamed Fakemon';
      final int height = target['height'] as int? ?? 0;
      final int weight = target['weight'] as int? ?? 0;

      // Extract artwork
      final sprites = target['sprites'] as Map<String, dynamic>? ?? {};
      final otherSprites = sprites['other'] as Map<String, dynamic>? ?? {};
      final officialArtwork = otherSprites['official-artwork'] as Map<String, dynamic>? ?? {};
      final artworkUrl = officialArtwork['front_default'] as String? ?? '';

      final compareSprites = compare['sprites'] as Map<String, dynamic>? ?? {};
      final compareOtherSprites = compareSprites['other'] as Map<String, dynamic>? ?? {};
      final compareOfficialArtwork = compareOtherSprites['official-artwork'] as Map<String, dynamic>? ?? {};
      final compareArtworkUrl = compareOfficialArtwork['front_default'] as String? ?? '';

      final String targetFilename = artworkUrl.isEmpty ? '' : Uri.parse(artworkUrl).pathSegments.where((s) => s.isNotEmpty).last;
      final String compareFilename = compareArtworkUrl.isEmpty ? '' : Uri.parse(compareArtworkUrl).pathSegments.where((s) => s.isNotEmpty).last;
      final bool isImageDiff = targetFilename != compareFilename;

      // Extract types
      final List typesList = target['types'] as List? ?? [];
      final List<String> types = typesList.map((t) => (t['type']?['name']?.toString() ?? '').toLowerCase()).toList();

      final List compareTypesList = compare['types'] as List? ?? [];
      final List<String> compareTypes = compareTypesList.map((t) => (t['type']?['name']?.toString() ?? '').toLowerCase()).toList();
      final bool isTypesDiff = types.join(',') != compareTypes.join(',');

      // Extract abilities
      final List abilitiesList = target['abilities'] as List? ?? [];
      final List<String> abilities = abilitiesList.map((a) => (a['ability']?['name']?.toString() ?? '')).toList();

      final List compareAbilitiesList = compare['abilities'] as List? ?? [];
      final List<String> compareAbilities = compareAbilitiesList.map((a) => (a['ability']?['name']?.toString() ?? '')).toList();
      final bool isAbilitiesDiff = abilities.join(',') != compareAbilities.join(',');

      // Extract stats
      final Map<String, int> stats = {};
      final rawStats = target['stats'] as List? ?? [];
      for (final stat in rawStats) {
        final statName = stat['stat']?['name'] as String?;
        final baseStat = stat['base_stat'] as int?;
        if (statName != null && baseStat != null) {
          stats[statName] = baseStat;
        }
      }
      
      final Map<String, int> compareStats = {};
      final compareRawStats = compare['stats'] as List? ?? [];
      for (final stat in compareRawStats) {
        final statName = stat['stat']?['name'] as String?;
        final baseStat = stat['base_stat'] as int?;
        if (statName != null && baseStat != null) {
          compareStats[statName] = baseStat;
        }
      }

      // Extract moves
      final List movesList = target['moves'] as List? ?? [];
      final List<String> moves = movesList.map((m) => (m['move']?['name']?.toString() ?? '')).toList();

      final List compareMovesList = compare['moves'] as List? ?? [];
      final List<String> compareMoves = compareMovesList.map((m) => (m['move']?['name']?.toString() ?? '')).toList();
      final bool isMovesDiff = moves.toSet().difference(compareMoves.toSet()).isNotEmpty || compareMoves.toSet().difference(moves.toSet()).isNotEmpty;

      // Description
      final String desc = target['customDescription'] ?? '';
      final String compareDesc = compare['customDescription'] ?? '';
      final bool isDescDiff = desc != compareDesc;

      // Evolution relations
      final String? relType = target['customRelationType'];
      final String? compareRelType = compare['customRelationType'];
      final String? relTarget = target['customRelationTarget'];
      final String? compareRelTarget = compare['customRelationTarget'];
      final String? relMethod = target['customRelationMethod'];
      final String? compareRelMethod = compare['customRelationMethod'];
      final String? variantOf = target['customVariantOf'];
      final String? compareVariantOf = compare['customVariantOf'];
      final String? evolvesFrom = target['customEvolvesFrom'];
      final String? compareEvolvesFrom = compare['customEvolvesFrom'];
      final String? evolvesFromMethod = target['customEvolvesFromMethod'];
      final String? compareEvolvesFromMethod = compare['customEvolvesFromMethod'];

      // Additional Images comparison
      final List targetImagesRaw = target['customImages'] as List? ?? [];
      final List<String> targetImages = targetImagesRaw.map((item) {
        final str = item.toString();
        if (str.isEmpty) return str;
        final segments = Uri.parse(str).pathSegments.where((s) => s.isNotEmpty).toList();
        return segments.isNotEmpty ? segments.last : str;
      }).toList();

      final List compareImagesRaw = compare['customImages'] as List? ?? [];
      final List<String> compareImages = compareImagesRaw.map((item) {
        final str = item.toString();
        if (str.isEmpty) return str;
        final segments = Uri.parse(str).pathSegments.where((s) => s.isNotEmpty).toList();
        return segments.isNotEmpty ? segments.last : str;
      }).toList();

      final bool isCustomImagesDiff = targetImages.join(',') != compareImages.join(',');

      final List<Widget> children = [];

      if (isImageDiff) {
        children.add(
          Center(
            child: Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.amber, width: 2),
              ),
              alignment: Alignment.center,
              child: _buildFakemonImage(artworkUrl),
            ),
          ),
        );
        children.add(const SizedBox(height: 12));
      }

      if (target['name'] != compare['name']) {
        children.add(_buildDiffText('Name', name, true));
      }
      if (isTypesDiff) {
        children.add(_buildDiffText('Types', types.join(', ').toUpperCase(), true));
      }
      if (isAbilitiesDiff) {
        children.add(_buildDiffText('Abilities', abilities.map((a) => a.replaceAll('-', ' ')).join(', '), true));
      }
      if (target['height'] != compare['height']) {
        children.add(_buildDiffText('Height', '${(height / 10).toStringAsFixed(1)} m', true));
      }
      if (target['weight'] != compare['weight']) {
        children.add(_buildDiffText('Weight', '${(weight / 10).toStringAsFixed(1)} kg', true));
      }
      if (relType != compareRelType) {
        children.add(_buildDiffText('Relation Type', relType ?? 'None', true));
      }
      if (relTarget != compareRelTarget) {
        children.add(_buildDiffText('Relation Target', relTarget ?? 'None', true));
      }
      if (relMethod != compareRelMethod) {
        children.add(_buildDiffText('Relation Method', relMethod ?? 'None', true));
      }
      if (variantOf != compareVariantOf) {
        children.add(_buildDiffText('Regional Variant Of', variantOf ?? 'None', true));
      }
      if (evolvesFrom != compareEvolvesFrom) {
        children.add(_buildDiffText('Evolves From', evolvesFrom ?? 'None', true));
      }
      if (evolvesFromMethod != compareEvolvesFromMethod) {
        children.add(_buildDiffText('Evolution Method', evolvesFromMethod ?? 'None', true));
      }

      final String? evolvesTo = target['customEvolvesTo'];
      final String? compareEvolvesTo = compare['customEvolvesTo'];
      final String? evolvesToMethod = target['customEvolvesToMethod'];
      final String? compareEvolvesToMethod = compare['customEvolvesToMethod'];

      if (evolvesTo != compareEvolvesTo) {
        children.add(_buildDiffText('Evolves Into', evolvesTo ?? 'None', true));
      }
      if (evolvesToMethod != compareEvolvesToMethod) {
        children.add(_buildDiffText('Evolves Into Method', evolvesToMethod ?? 'None', true));
      }

      if (isCustomImagesDiff) {
        final targetText = targetImages.isEmpty ? '0 images' : '${targetImages.length} image(s) (${targetImages.join(", ")})';
        children.add(_buildDiffText('Additional Images', targetText, true));
      }

      // Stats diffs
      final List<Widget> statDiffs = [];
      for (final e in stats.entries) {
        final compareVal = compareStats[e.key];
        if (compareVal != e.value) {
          statDiffs.add(_buildDiffText(e.key.toUpperCase(), '${e.value}', true));
        }
      }
      if (statDiffs.isNotEmpty) {
        children.add(const SizedBox(height: 12));
        children.add(const Text('Base Stats:', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold)));
        children.add(const SizedBox(height: 6));
        children.addAll(statDiffs);
      }

      if (isDescDiff) {
        children.add(const SizedBox(height: 12));
        children.add(const Text('Description:', style: TextStyle(color: Colors.white54, fontSize: 11, fontStyle: FontStyle.italic)));
        children.add(const SizedBox(height: 4));
        children.add(Container(
          width: double.infinity,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.amber.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.amber.withValues(alpha: 0.2)),
          ),
          child: Text(
            desc.isNotEmpty ? desc : 'No description.',
            style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.4),
          ),
        ));
      }

      if (isMovesDiff) {
        final diffMoves = moves.where((m) => !compareMoves.contains(m)).toList();
        if (diffMoves.isNotEmpty) {
          children.add(const SizedBox(height: 12));
          children.add(Text('Unique Moves (${diffMoves.length}):', style: const TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold)));
          children.add(const SizedBox(height: 6));
          children.add(Wrap(
            spacing: 4,
            runSpacing: 4,
            children: diffMoves.map((m) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  m.replaceAll('-', ' '),
                  style: const TextStyle(
                    color: Colors.amber,
                    fontSize: 10,
                  ),
                ),
              );
            }).toList(),
          ));
        }
      }

      children.addAll(_buildUnhandleJsonDiffs(target, compare, {
        'name', 'types', 'abilities', 'height', 'weight', 
        'customRelationType', 'customRelationTarget', 'customRelationMethod', 
        'customVariantOf', 'customEvolvesFrom', 'customEvolvesFromMethod',
        'customEvolvesTo', 'customEvolvesToMethod',
        'stats', 'customDescription', 'moves', 'sprites', 'customImages',
        'custom_image_base64', 'custom_image_filename', 'additional_images_backup'
      }));
      if (children.isEmpty) {
        final targetStr = const JsonEncoder.withIndent('  ').convert(target);
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Raw JSON Differences:', style: TextStyle(color: Colors.amber, fontSize: 11, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Text(
                      targetStr,
                      style: const TextStyle(color: Colors.white70, fontSize: 10, fontFamily: 'monospace'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
    }

    if (widget.item.category == 'moves') {
      final type = target['type']?.toString().toUpperCase() ?? 'NORMAL';
      final dClass = target['damage_class']?.toString() ?? 'special';
      final power = target['power']?.toString() ?? '—';
      final acc = target['accuracy']?.toString() ?? '—';
      final pp = target['pp']?.toString() ?? '10';

      // Extract effect/description
      final List effectEntries = target['effect_entries'] as List? ?? [];
      final String effect = effectEntries.isNotEmpty ? (effectEntries.first['effect']?.toString() ?? '') : '';
      final List compareEffectEntries = compare['effect_entries'] as List? ?? [];
      final String compareEffect = compareEffectEntries.isNotEmpty ? (compareEffectEntries.first['effect']?.toString() ?? '') : '';

      final List<Widget> children = [];
      if (target['name'] != compare['name']) {
        children.add(_buildDiffText('Name', target['name'] ?? 'Unnamed', true));
      }
      if (target['type'] != compare['type']) {
        children.add(_buildDiffText('Type', type, true));
      }
      if (target['damage_class'] != compare['damage_class']) {
        children.add(_buildDiffText('Class', dClass, true));
      }
      if (target['power'] != compare['power']) {
        children.add(_buildDiffText('Power', power, true));
      }
      if (target['accuracy'] != compare['accuracy']) {
        children.add(_buildDiffText('Accuracy', acc, true));
      }
      if (target['pp'] != compare['pp']) {
        children.add(_buildDiffText('PP', pp, true));
      }
      if (effect != compareEffect) {
        children.add(const SizedBox(height: 12));
        children.add(const Text('Description / Effect:', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold)));
        children.add(const SizedBox(height: 4));
        children.add(Container(
          width: double.infinity,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.amber.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.amber.withValues(alpha: 0.2)),
          ),
          child: Text(
            effect.isNotEmpty ? effect : 'No description.',
            style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.4),
          ),
        ));
      }

      children.addAll(_buildUnhandleJsonDiffs(target, compare, {
        'name', 'type', 'damage_class', 'power', 'accuracy', 'pp', 'effect_entries'
      }));
      if (children.isEmpty) {
        children.add(const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text('No differences in this section.', style: TextStyle(color: Colors.white30, fontSize: 12)),
        ));
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
    }

    if (widget.item.category == 'abilities') {
      final String desc = target['description'] ?? target['flavor_text'] ?? 
          (target['effect_entries'] is List && (target['effect_entries'] as List).isNotEmpty 
              ? (target['effect_entries'] as List).first['effect']?.toString() ?? ''
              : '') ?? 'No description.';
      final String compDesc = compare['description'] ?? compare['flavor_text'] ?? 
          (compare['effect_entries'] is List && (compare['effect_entries'] as List).isNotEmpty 
              ? (compare['effect_entries'] as List).first['effect']?.toString() ?? ''
              : '') ?? 'No description.';

      final List<Widget> children = [];
      if (target['name'] != compare['name']) {
        children.add(_buildDiffText('Name', target['name'] ?? 'Unnamed', true));
      }
      if (desc != compDesc) {
        children.add(const SizedBox(height: 12));
        children.add(const Text('Description:', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold)));
        children.add(const SizedBox(height: 4));
        children.add(Container(
          width: double.infinity,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.amber.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.amber.withValues(alpha: 0.2)),
          ),
          child: Text(
            desc,
            style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.4),
          ),
        ));
      }

      children.addAll(_buildUnhandleJsonDiffs(target, compare, {
        'name', 'description', 'flavor_text', 'effect_entries'
      }));
      if (children.isEmpty) {
        children.add(const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text('No differences in this section.', style: TextStyle(color: Colors.white30, fontSize: 12)),
        ));
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
    }

    final List<Widget> fallbackChildren = _buildUnhandleJsonDiffs(target, compare, {});
    if (fallbackChildren.isNotEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: fallbackChildren);
    }
    return const SizedBox.shrink();
  }

  Widget _buildDiffText(String label, String value, bool isDifferent) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('$label: ', style: const TextStyle(color: Colors.white30, fontSize: 11)),
          const SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: isDifferent ? Colors.amber.withValues(alpha: 0.1) : Colors.transparent,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                value,
                textAlign: TextAlign.end,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isDifferent ? Colors.amber : Colors.white70,
                  fontSize: 11,
                  fontWeight: isDifferent ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
