import 'package:flutter/material.dart';
import '../data/region_map_data.dart';
import '../services/region_map_service.dart';
import '../services/location_service.dart';
import '../utils/app_colors.dart';
import '../widgets/offline_image.dart';
import '../screens/pokemon_detail_screen.dart';

class RegionMapView extends StatefulWidget {
  final String regionId;
  final String? selectedGame;
  final String? initialSelectedLocation;
  final int? highlightPokemonId;
  final String? highlightPokemonName;
  final List<String>? highlightLocationNames;
  final Function(LocationPin pin)? onPinSelected;

  const RegionMapView({
    super.key,
    required this.regionId,
    this.selectedGame,
    this.initialSelectedLocation,
    this.highlightPokemonId,
    this.highlightPokemonName,
    this.highlightLocationNames,
    this.onPinSelected,
  });

  @override
  State<RegionMapView> createState() => _RegionMapViewState();
}

class _RegionMapViewState extends State<RegionMapView> with SingleTickerProviderStateMixin {
  late TransformationController _transformationController;
  late AnimationController _pulseController;

  LocationPin? _selectedPin;
  Set<String> _highlightedPinIds = {};
  final double _canvasWidth = 1200.0;
  final double _canvasHeight = 900.0;

  @override
  void initState() {
    super.initState();
    _transformationController = TransformationController();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _updateHighlights();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        if (widget.initialSelectedLocation != null) {
          _focusLocationName(widget.initialSelectedLocation!);
        } else {
          _fitMapToScreen();
        }
      }
    });
  }

  @override
  void didUpdateWidget(covariant RegionMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.regionId != widget.regionId ||
        oldWidget.highlightLocationNames != widget.highlightLocationNames ||
        oldWidget.highlightPokemonId != widget.highlightPokemonId) {
      _updateHighlights();
    }
    if (oldWidget.initialSelectedLocation != widget.initialSelectedLocation &&
        widget.initialSelectedLocation != null) {
      _focusLocationName(widget.initialSelectedLocation!);
    }
  }

  @override
  void dispose() {
    _transformationController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _fitMapToScreen() {
    final Size size = MediaQuery.of(context).size;
    final double scaleX = size.width / _canvasWidth;
    final double scaleY = (size.height * 0.75) / _canvasHeight;
    final double initialScale = (scaleX < scaleY ? scaleX : scaleY).clamp(0.6, 1.0);

    final double dx = (size.width - (_canvasWidth * initialScale)) / 2;
    final double dy = ((size.height * 0.75) - (_canvasHeight * initialScale)) / 2;

    final matrix = Matrix4.identity()
      // ignore: deprecated_member_use
      ..translate(dx > 0 ? dx : 0.0, dy > 0 ? dy : 0.0)
      // ignore: deprecated_member_use
      ..scale(initialScale, initialScale, 1.0);

    _transformationController.value = matrix;
  }

  void _focusLocationName(String locationName) {
    final pin = RegionMapService.findPinForLocation(widget.regionId, locationName);
    if (pin != null) {
      setState(() {
        _selectedPin = pin;
      });
      _centerOnPin(pin);
    }
  }

  void _centerOnPin(LocationPin pin) {
    final targetX = pin.position.x * _canvasWidth;
    final targetY = pin.position.y * _canvasHeight;
    const scale = 1.35;

    final Size size = MediaQuery.of(context).size;
    final dx = (size.width / 2) - (targetX * scale);
    final dy = ((size.height * 0.6) / 2) - (targetY * scale);

    final matrix = Matrix4.identity()
      // ignore: deprecated_member_use
      ..translate(dx, dy)
      // ignore: deprecated_member_use
      ..scale(scale, scale, 1.0);

    _transformationController.value = matrix;
  }

  void _updateHighlights() {
    if (widget.highlightLocationNames != null && widget.highlightLocationNames!.isNotEmpty) {
      final matches = RegionMapService.getMatchingPinIds(
        regionId: widget.regionId,
        locationNames: widget.highlightLocationNames!,
      );
      setState(() {
        _highlightedPinIds = matches;
      });
    } else {
      setState(() {
        _highlightedPinIds = {};
      });
    }
  }

  void _resetZoom() {
    _fitMapToScreen();
  }

  void _zoomIn() {
    final Matrix4 current = _transformationController.value.clone();
    // ignore: deprecated_member_use
    current.scale(1.25, 1.25, 1.0);
    _transformationController.value = current;
  }

  void _zoomOut() {
    final Matrix4 current = _transformationController.value.clone();
    // ignore: deprecated_member_use
    current.scale(0.8, 0.8, 1.0);
    _transformationController.value = current;
  }

  void _handlePinTap(LocationPin pin) {
    setState(() {
      _selectedPin = pin;
    });

    if (widget.onPinSelected != null) {
      widget.onPinSelected!(pin);
    }

    _showLocationBottomSheet(pin);
  }

  void _showLocationBottomSheet(LocationPin pin) {
    final game = widget.selectedGame ??
        (LocationService.regionToVersions[widget.regionId]?.first ?? 'red');

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => _LocationEncounterSheet(
        pin: pin,
        gameVersion: game,
        regionId: widget.regionId,
        highlightPokemonId: widget.highlightPokemonId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final regionData = RegionMapService.getRegionMap(widget.regionId) ??
        RegionMapData.allRegions['kanto']!;

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        color: regionData.canvasBackgroundColor,
        child: Stack(
          children: [
            // Interactive Map Canvas
            InteractiveViewer(
              transformationController: _transformationController,
              minScale: 0.3,
              maxScale: 4.0,
              boundaryMargin: const EdgeInsets.all(500),
              child: SizedBox(
                width: _canvasWidth,
                height: _canvasHeight,
                child: Stack(
                  children: [
                    // Canvas Custom Painter (Official Map Aesthetic Terrain, Water, Transit Lines)
                    CustomPaint(
                      size: Size(_canvasWidth, _canvasHeight),
                      painter: _OfficialRegionCanvasPainter(regionData: regionData),
                    ),

                    // Interactive Pins & Labels
                    ...regionData.pins.map((pin) {
                      final isHighlighted = _highlightedPinIds.contains(pin.id);
                      final isSelected = _selectedPin?.id == pin.id;

                      final pinLeft = pin.position.x * _canvasWidth;
                      final pinTop = pin.position.y * _canvasHeight;

                      return Positioned(
                        left: pinLeft - 60,
                        top: pinTop - 24,
                        child: GestureDetector(
                          onTap: () => _handlePinTap(pin),
                          child: SizedBox(
                            width: 120,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    // Habitat Pulse Ring
                                    if (isHighlighted)
                                      AnimatedBuilder(
                                        animation: _pulseController,
                                        builder: (context, child) {
                                          final pulseValue = _pulseController.value;
                                          return Container(
                                            width: 44 + (pulseValue * 14),
                                            height: 44 + (pulseValue * 14),
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: const Color(0xFFFFD700).withValues(alpha: 0.4 - (pulseValue * 0.2)),
                                              border: Border.all(
                                                color: const Color(0xFFFFD700),
                                                width: 2.0,
                                              ),
                                            ),
                                          );
                                        },
                                      ),

                                    // Official Map Transit Node Marker
                                    _buildOfficialNodeBadge(pin, isSelected, isHighlighted, regionData.themeColor),
                                  ],
                                ),
                                const SizedBox(height: 3),

                                // Text Label Box
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                                  decoration: BoxDecoration(
                                    color: pin.type == LocationPinType.route
                                        ? Colors.white
                                        : (isSelected
                                            ? AppColors.primary
                                            : const Color(0xFF1E1E2E)),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: isHighlighted
                                          ? const Color(0xFFFFD700)
                                          : (pin.type == LocationPinType.route ? Colors.black87 : Colors.white70),
                                      width: isHighlighted || isSelected ? 2.0 : 1.0,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.6),
                                        blurRadius: 4,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    pin.name,
                                    style: TextStyle(
                                      color: pin.type == LocationPinType.route ? Colors.black : Colors.white,
                                      fontSize: pin.type == LocationPinType.route ? 9.5 : 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),

            // Top Header Overlay Badge
            Positioned(
              top: 12,
              left: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF12121E).withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: regionData.themeColor.withValues(alpha: 0.7)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.map_rounded, color: regionData.themeColor, size: 20),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${regionData.name.toUpperCase()} REGION TRANSIT MAP',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                        if (widget.highlightPokemonName != null)
                          Text(
                            'Wild Spawns for ${widget.highlightPokemonName}',
                            style: const TextStyle(
                              color: Color(0xFFFFD700),
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          )
                        else
                          Text(
                            'Tap any location/route node to view encounters & items',
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 10,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Floating Map Controls
            Positioned(
              right: 12,
              bottom: 12,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FloatingActionButton.small(
                    heroTag: 'map_fit_reset',
                    onPressed: _resetZoom,
                    backgroundColor: const Color(0xFF1E1E2E),
                    foregroundColor: Colors.white,
                    tooltip: 'Fit Full Map',
                    child: const Icon(Icons.aspect_ratio_rounded),
                  ),
                  const SizedBox(height: 8),
                  FloatingActionButton.small(
                    heroTag: 'map_zoom_in',
                    onPressed: _zoomIn,
                    backgroundColor: const Color(0xFF1E1E2E),
                    foregroundColor: Colors.white,
                    tooltip: 'Zoom In',
                    child: const Icon(Icons.add_rounded),
                  ),
                  const SizedBox(height: 8),
                  FloatingActionButton.small(
                    heroTag: 'map_zoom_out',
                    onPressed: _zoomOut,
                    backgroundColor: const Color(0xFF1E1E2E),
                    foregroundColor: Colors.white,
                    tooltip: 'Zoom Out',
                    child: const Icon(Icons.remove_rounded),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOfficialNodeBadge(LocationPin pin, bool isSelected, bool isHighlighted, Color themeColor) {
    if (pin.type == LocationPinType.route) {
      // Official Route Capsule Node
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? AppColors.primary : Colors.black,
            width: 2.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.5),
              blurRadius: 4,
            ),
          ],
        ),
        child: const Icon(Icons.directions_bus_rounded, color: Colors.black87, size: 12),
      );
    }

    Color ringColor = themeColor;
    if (pin.type == LocationPinType.cave) ringColor = const Color(0xFF1976D2);
    if (pin.type == LocationPinType.landmark) ringColor = const Color(0xFF388E3C);
    if (pin.type == LocationPinType.league) ringColor = const Color(0xFFFFB300);

    return Container(
      width: isSelected ? 28 : 24,
      height: isSelected ? 28 : 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(
          color: isHighlighted ? const Color(0xFFFFD700) : ringColor,
          width: isSelected ? 4.5 : 3.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.6),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ringColor,
          ),
        ),
      ),
    );
  }
}

class _OfficialRegionCanvasPainter extends CustomPainter {
  final RegionMapData regionData;

  _OfficialRegionCanvasPainter({required this.regionData});

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // 1. Ocean Water Background Surface
    final seaRect = Rect.fromLTWH(0, 0, width, height);
    final seaGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        regionData.seaColor,
        regionData.seaColor.withValues(alpha: 0.85),
      ],
    );
    canvas.drawRect(seaRect, Paint()..shader = seaGradient.createShader(seaRect));

    // Subtle Wave Grid Lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 1.0;
    for (double x = 0; x < width; x += 50) {
      canvas.drawLine(Offset(x, 0), Offset(x, height), gridPaint);
    }
    for (double y = 0; y < height; y += 50) {
      canvas.drawLine(Offset(0, y), Offset(width, y), gridPaint);
    }

    // 2. Stylized Region Island Landmass
    final landRRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(width * 0.04, height * 0.05, width * 0.92, height * 0.90),
      const Radius.circular(32),
    );

    final landPaint = Paint()
      ..color = regionData.landColor
      ..style = PaintingStyle.fill;

    final landOutlinePaint = Paint()
      ..color = const Color(0xFF1E3A20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0;

    canvas.drawRRect(landRRect, landPaint);
    canvas.drawRRect(landRRect, landOutlinePaint);

    // Mountain Ridge Accents (Clay Brown overlay)
    final mountainPaint = Paint()
      ..color = const Color(0xFF8D5B2A).withValues(alpha: 0.3)
      ..style = PaintingStyle.fill;

    final mountainRRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(width * 0.40, height * 0.15, width * 0.45, height * 0.50),
      const Radius.circular(24),
    );
    canvas.drawRRect(mountainRRect, mountainPaint);

    // 3. Official High-Contrast Transit Lines
    for (final conn in regionData.connections) {
      final start = Offset(conn.start.x * width, conn.start.y * height);
      final end = Offset(conn.end.x * width, conn.end.y * height);

      if (conn.isWater) {
        // Water Dotted Connection Path
        final borderPaint = Paint()
          ..color = Colors.black87
          ..strokeWidth = 6.0
          ..strokeCap = StrokeCap.round;

        final innerPaint = Paint()
          ..color = Colors.white
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round;

        final double distance = (end - start).distance;
        const double dashWidth = 10.0;
        const double dashSpace = 8.0;
        double drawDistance = 0.0;
        final Offset direction = (end - start) / distance;

        while (drawDistance < distance) {
          final Offset p1 = start + direction * drawDistance;
          final double currentDash = (drawDistance + dashWidth > distance)
              ? (distance - drawDistance)
              : dashWidth;
          final Offset p2 = p1 + direction * currentDash;
          canvas.drawLine(p1, p2, borderPaint);
          canvas.drawLine(p1, p2, innerPaint);
          drawDistance += dashWidth + dashSpace;
        }
      } else {
        // High-Contrast Solid Transit Line (Outer Black Border + Inner White Core)
        final outerBorderPaint = Paint()
          ..color = const Color(0xFF1E1E2E)
          ..strokeWidth = 7.0
          ..strokeCap = StrokeCap.round;

        final innerCorePaint = Paint()
          ..color = Colors.white
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round;

        canvas.drawLine(start, end, outerBorderPaint);
        canvas.drawLine(start, end, innerCorePaint);
      }
    }

    // 4. Region Watermark Stamp
    final textPainter = TextPainter(
      text: TextSpan(
        text: regionData.name.toUpperCase(),
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.06),
          fontSize: 140,
          fontWeight: FontWeight.w900,
          letterSpacing: 16,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset((width - textPainter.width) / 2, (height - textPainter.height) / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _OfficialRegionCanvasPainter oldDelegate) {
    return oldDelegate.regionData.id != regionData.id;
  }
}

class _LocationEncounterSheet extends StatefulWidget {
  final LocationPin pin;
  final String gameVersion;
  final String regionId;
  final int? highlightPokemonId;

  const _LocationEncounterSheet({
    required this.pin,
    required this.gameVersion,
    required this.regionId,
    this.highlightPokemonId,
  });

  @override
  State<_LocationEncounterSheet> createState() => _LocationEncounterSheetState();
}

class _LocationEncounterSheetState extends State<_LocationEncounterSheet> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  String? _error;
  List<LocationEncounter> _encounters = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadEncounters();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadEncounters() async {
    try {
      List<LocationEncounter> list = [];
      for (final key in widget.pin.pokeApiKeys) {
        list = await LocationService.fetchEncountersForLocation(
          key,
          widget.gameVersion,
        );
        if (list.isNotEmpty) break;
      }

      setState(() {
        _encounters = list;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _error = 'Could not load wild encounters for this location.';
      });
    }
  }

  Color _getPhaseColor(String phase) {
    if (phase == 'Early Game') return const Color(0xFF00E676);
    if (phase == 'Mid Game') return const Color(0xFFFFD600);
    if (phase == 'Late Game') return const Color(0xFFFF5252);
    return Colors.blueAccent;
  }

  @override
  Widget build(BuildContext context) {
    final gameFormatted = LocationService.formatVersionName(widget.gameVersion);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.80,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF161625),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag Handle
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[700],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Location Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.place_rounded, color: AppColors.primary, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.pin.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${widget.regionId.toUpperCase()} REGION • Game: $gameFormatted',
                      style: TextStyle(color: Colors.grey[400], fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (widget.pin.description != null) ...[
            const SizedBox(height: 8),
            Text(
              widget.pin.description!,
              style: TextStyle(color: Colors.grey[300], fontSize: 12, fontStyle: FontStyle.italic),
            ),
          ],
          const SizedBox(height: 14),

          // Tab Bar (Encounters vs Items & Landmarks)
          TabBar(
            controller: _tabController,
            indicatorColor: AppColors.primary,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.grey[500],
            tabs: [
              Tab(text: 'Wild Encounters (${_encounters.length})'),
              const Tab(text: 'Items & Features'),
            ],
          ),
          const SizedBox(height: 12),

          // Tab Views
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // TAB 1: Wild Encounters
                _isLoading
                    ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                    : (_error != null
                        ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
                        : (_encounters.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 20),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.info_outline_rounded, color: Colors.amber, size: 40),
                                      const SizedBox(height: 12),
                                      Text(
                                        'No wild grass or surf encounters in $gameFormatted at this location.',
                                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'This location features story events, gift starters, key items, or NPC trades.',
                                        style: TextStyle(color: Colors.grey[400], fontSize: 11),
                                        textAlign: TextAlign.center,
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : ListView.separated(
                                itemCount: _encounters.length,
                                separatorBuilder: (context, index) => const SizedBox(height: 8),
                                itemBuilder: (context, index) {
                                  final enc = _encounters[index];
                                  final isTarget = widget.highlightPokemonId == enc.pokemonId;
                                  final phaseColor = _getPhaseColor(enc.phase);

                                  return Container(
                                    decoration: BoxDecoration(
                                      color: isTarget
                                          ? const Color(0xFF2C2412)
                                          : const Color(0xFF1E1E2E),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isTarget
                                            ? const Color(0xFFFFD700)
                                            : Colors.grey[850]!,
                                        width: isTarget ? 1.5 : 1.0,
                                      ),
                                    ),
                                    child: ListTile(
                                      onTap: () {
                                        Navigator.pop(context);
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => PokemonDetailScreen(initialPokemonId: enc.pokemonId),
                                          ),
                                        );
                                      },
                                      leading: SizedBox(
                                        width: 48,
                                        height: 48,
                                        child: OfflineImage(
                                          pokemonId: enc.pokemonId,
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                      title: Text(
                                        enc.pokemonName[0].toUpperCase() + enc.pokemonName.substring(1),
                                        style: TextStyle(
                                          color: isTarget ? const Color(0xFFFFD700) : Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      subtitle: Text(
                                        'Lvl ${enc.minLevel}${enc.minLevel == enc.maxLevel ? '' : '-${enc.maxLevel}'} • Method: ${enc.method}',
                                        style: TextStyle(color: Colors.grey[400], fontSize: 12),
                                      ),
                                      trailing: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: phaseColor.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: phaseColor.withValues(alpha: 0.5)),
                                        ),
                                        child: Text(
                                          enc.phase,
                                          style: TextStyle(
                                            color: phaseColor,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ))),

                // TAB 2: Notable Items & Features
                ListView(
                  children: [
                    if (widget.pin.notableItems != null && widget.pin.notableItems!.isNotEmpty) ...[
                      const Text(
                        '🎁 Notable Items & TMs Found Here:',
                        style: TextStyle(color: Color(0xFFFFD700), fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      ...widget.pin.notableItems!.map((item) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                const Icon(Icons.card_giftcard_rounded, color: Color(0xFFFFD700), size: 16),
                                const SizedBox(width: 8),
                                Text(item, style: const TextStyle(color: Colors.white, fontSize: 12.5)),
                              ],
                            ),
                          )),
                      const SizedBox(height: 16),
                    ],
                    if (widget.pin.features != null && widget.pin.features!.isNotEmpty) ...[
                      const Text(
                        '🏛 Location Landmarks & Facilities:',
                        style: TextStyle(color: Color(0xFF29B6F6), fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      ...widget.pin.features!.map((feat) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                const Icon(Icons.account_balance_rounded, color: Color(0xFF29B6F6), size: 16),
                                const SizedBox(width: 8),
                                Text(feat, style: const TextStyle(color: Colors.white, fontSize: 12.5)),
                              ],
                            ),
                          )),
                    ],
                    if ((widget.pin.notableItems == null || widget.pin.notableItems!.isEmpty) &&
                        (widget.pin.features == null || widget.pin.features!.isEmpty))
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text(
                            'Standard wild route location.',
                            style: TextStyle(color: Colors.grey[400], fontSize: 12),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
