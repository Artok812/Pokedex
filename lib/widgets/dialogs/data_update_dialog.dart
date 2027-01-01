import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/pokemon_provider.dart';
import '../../services/update_service.dart';
import '../../utils/app_colors.dart';

class DataUpdateDialog extends StatefulWidget {
  const DataUpdateDialog({super.key});

  @override
  State<DataUpdateDialog> createState() => _DataUpdateDialogState();
}

class _DataUpdateDialogState extends State<DataUpdateDialog> {
  bool _isChecking = true;
  RemoteDbVersionInfo? _info;
  String? _checkError;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    setState(() {
      _isChecking = true;
      _checkError = null;
      _info = null;
      _completed = false;
    });
    try {
      final service = context.read<UpdateService>();
      final info = await service.checkForDataUpdate();
      if (!mounted) return;
      setState(() {
        _info = info;
        _isChecking = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _checkError = e.toString().replaceFirst('Exception: ', '');
        _isChecking = false;
      });
    }
  }

  Future<void> _installUpdate() async {
    final info = _info;
    if (info == null) return;
    final updateService = context.read<UpdateService>();
    final pokemonProvider = context.read<PokemonProvider>();

    await updateService.downloadAndApplyDataUpdate(info);
    if (updateService.error == null && mounted) {
      await pokemonProvider.refresh();
      setState(() => _completed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final updateService = context.watch<UpdateService>();

    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Row(
        children: [
          Icon(Icons.cloud_download_rounded, color: AppColors.accent),
          SizedBox(width: 10),
          Text(
            'Data Update',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: _buildBody(updateService),
      ),
      actions: _buildActions(updateService),
    );
  }

  Widget _buildBody(UpdateService updateService) {
    if (updateService.isUpdating) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            updateService.status,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: updateService.progress > 0 ? updateService.progress : null,
              minHeight: 8,
              backgroundColor: AppColors.background,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.accent),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Your Fakemon, teams, rosters, and custom Pokédexes are safe and untouched.',
            style: TextStyle(color: Colors.grey[500], fontSize: 11),
          ),
        ],
      );
    }

    if (_completed) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.check_circle_rounded,
            color: Colors.greenAccent,
            size: 46,
          ),
          const SizedBox(height: 10),
          Text(
            updateService.status,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );
    }

    if (updateService.error != null) {
      return Text(
        updateService.error!.replaceFirst('Exception: ', ''),
        style: const TextStyle(color: Colors.redAccent, fontSize: 13),
      );
    }

    if (_isChecking) {
      return const Row(
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: AppColors.accent,
            ),
          ),
          SizedBox(width: 14),
          Text(
            'Checking GitHub Releases...',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
        ],
      );
    }

    if (_checkError != null) {
      return Text(
        _checkError!,
        style: const TextStyle(color: Colors.redAccent, fontSize: 13),
      );
    }

    final info = _info!;
    if (!info.hasUpdate) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.verified_rounded, color: Colors.greenAccent, size: 22),
              SizedBox(width: 8),
              Text(
                'Database is up to date!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Installed version: ${info.currentVersion}',
            style: TextStyle(color: Colors.grey[400], fontSize: 12),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'A newer official Pokédex snapshot is available!',
          style: TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Installed: ${info.currentVersion}\nLatest: ${info.remoteVersion}\nSize: ${info.formattedSize}',
          style: TextStyle(color: Colors.grey[300], fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 10),
        Text(
          'Only official Pokémon data boxes are replaced. All your Fakemon, teams, rosters, and custom Pokédexes stay untouched.',
          style: TextStyle(color: Colors.grey[500], fontSize: 11),
        ),
      ],
    );
  }

  List<Widget> _buildActions(UpdateService updateService) {
    if (updateService.isUpdating) {
      return const [];
    }

    if (_completed) {
      return [
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.black,
          ),
          onPressed: () {
            updateService.resetState();
            Navigator.pop(context);
          },
          child: const Text('Done', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ];
    }

    if (_checkError != null || updateService.error != null) {
      return [
        TextButton(
          onPressed: () {
            updateService.resetState();
            Navigator.pop(context);
          },
          child: const Text('Close'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.black,
          ),
          onPressed: () {
            updateService.resetState();
            _check();
          },
          child: const Text('Retry', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ];
    }

    if (_isChecking || (_info != null && !_info!.hasUpdate)) {
      return [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ];
    }

    return [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Later', style: TextStyle(color: Colors.grey)),
      ),
      ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.black,
        ),
        onPressed: _installUpdate,
        icon: const Icon(Icons.download_rounded, size: 18),
        label: const Text(
          'Update Now',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    ];
  }
}
