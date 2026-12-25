import 'package:flutter/material.dart';
import '../../models/pokemon.dart';
import '../../services/obtainability_service.dart';

class ObtainabilityDialog extends StatefulWidget {
  final Pokemon pokemon;
  final Color typeColor;

  const ObtainabilityDialog({
    super.key,
    required this.pokemon,
    required this.typeColor,
  });

  @override
  State<ObtainabilityDialog> createState() => _ObtainabilityDialogState();
}

class _ObtainabilityDialogState extends State<ObtainabilityDialog> {
  bool _isLoading = true;
  String? _error;
  Map<String, List<GameEncounter>>? _gamesMap;
  String? _selectedGame;

  @override
  void initState() {
    super.initState();
    _loadEncounters();
  }

  Future<void> _loadEncounters() async {
    if (widget.pokemon.isCustom) {
      setState(() {
        _isLoading = false;
        _gamesMap = {};
      });
      return;
    }

    try {
      final resolved = await ObtainabilityService.getObtainabilityDetails(
        widget.pokemon.id,
      );
      if (resolved == null) {
        setState(() {
          _isLoading = false;
          _error =
              'Could not load encounter details. Make sure you are connected to the internet.';
        });
        return;
      }

      setState(() {
        _isLoading = false;
        _gamesMap = resolved;
        if (resolved.isNotEmpty) {
          _selectedGame = resolved.keys.first;
        }
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _error = 'An error occurred while loading encounters.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget content;

    if (_isLoading) {
      content = Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: CircularProgressIndicator(color: widget.typeColor),
        ),
      );
    } else if (_error != null) {
      content = Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              color: Colors.redAccent,
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    } else if (widget.pokemon.isCustom) {
      content = const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            Icon(Icons.brush_outlined, color: Colors.orangeAccent, size: 40),
            SizedBox(height: 12),
            Text(
              'Custom Fakemon are unique to your local game and cannot be found in wild encounters of official games.',
              style: TextStyle(color: Colors.white70, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    } else if (_gamesMap == null || _gamesMap!.isEmpty) {
      content = const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            Icon(Icons.search_off_rounded, color: Colors.grey, size: 40),
            SizedBox(height: 12),
            Text(
              'This Pokémon has no registered wild encounters (gift, starter, event-only, or trade-only).',
              style: TextStyle(color: Colors.white70, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    } else {
      final encounters = _gamesMap![_selectedGame] ?? [];

      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _selectedGame,
            dropdownColor: const Color(0xFF2E2E3E),
            decoration: InputDecoration(
              labelText: 'Select Game Version',
              labelStyle: TextStyle(color: Colors.grey[400], fontSize: 12),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Colors.grey[850]!),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: widget.typeColor),
              ),
            ),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
            items:
                _gamesMap!.keys.map((game) {
                  return DropdownMenuItem<String>(
                    value: game,
                    child: Text(ObtainabilityService.formatGameName(game)),
                  );
                }).toList(),
            onChanged: (val) {
              setState(() {
                _selectedGame = val;
              });
            },
          ),
          const SizedBox(height: 16),

          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Capture Locations:',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: encounters.length,
                itemBuilder: (context, index) {
                  final enc = encounters[index];
                  Color phaseColor;
                  if (enc.phase == 'Early Game') {
                    phaseColor = const Color(0xFF00E676);
                  } else if (enc.phase == 'Mid Game') {
                    phaseColor = const Color(0xFFFFD600);
                  } else {
                    phaseColor = const Color(0xFFFF5252);
                  }

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.02),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.05),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                enc.locationName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Method: ${enc.method} | Level: ${enc.minLevel}${enc.minLevel == enc.maxLevel ? "" : " - ${enc.maxLevel}"}',
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: phaseColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: phaseColor.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            enc.phase,
                            style: TextStyle(
                              color: phaseColor,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      );
    }

    return Dialog(
      backgroundColor: const Color(0xFF1E1E2E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.all(24),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Obtainability - ${widget.pokemon.name[0].toUpperCase()}${widget.pokemon.name.substring(1)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  onPressed: () => Navigator.pop(context),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 16),
            content,
          ],
        ),
      ),
    );
  }
}
