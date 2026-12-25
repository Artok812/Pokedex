import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../data/regions_catalog_data.dart';
import '../widgets/maps/landmarks_sheet.dart';

export '../data/regions_catalog_data.dart';

/// A dedicated screen for viewing super high-resolution, labeled Pokémon region maps.
///
/// Features:
/// 1. Comprehensive, authentic labeled maps for all 10 major Pokémon regions (Kanto through Paldea + Hisui).
/// 2. Clear route numbers and specific landmark identifiers (Fullmoon Island, Fuego Ironworks, etc.).
/// 3. Offline-first: loads local bundled high-res assets with automatic CDN fallback.
/// 4. Smooth pinch-to-zoom (0.7x to 8.0x), double-tap zoom, and panning.
/// 5. Interactive Location & Landmark Explorer with search bar, category filters, access guides, and encounters.
/// 6. Fullscreen viewing mode with floating zoom controls.
class MapsScreen extends StatefulWidget {
  final String? initialRegionId;

  const MapsScreen({super.key, this.initialRegionId});

  @override
  State<MapsScreen> createState() => _MapsScreenState();
}

class _MapsScreenState extends State<MapsScreen> {
  late int _selectedRegionIndex;
  late final TransformationController _transformationController;
  TapDownDetails? _doubleTapDetails;
  bool _isFullscreen = false;
  int _labelMode = 0; // 0 = All Labels, 1 = Towns & Landmarks, 2 = Clean Map
  RegionLandmark? _selectedLandmark;
  final GlobalKey _viewportKey = GlobalKey();
  Size _renderedMapSize = Size.zero;

  static const Map<String, String> _fandomHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
    'Referer': 'https://pokemon.fandom.com/',
  };
  static const List<RegionMapEntry> _regions = kRegionMaps;

  @override
  void initState() {
    super.initState();
    _transformationController = TransformationController();
    _selectedRegionIndex = 0;
    if (widget.initialRegionId != null) {
      final found = _regions.indexWhere(
          (r) => r.id.toLowerCase() == widget.initialRegionId!.toLowerCase());
      if (found != -1) {
        _selectedRegionIndex = found;
      }
    }
  }

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  void _onSelectRegion(int index) {
    if (_selectedRegionIndex == index) return;
    setState(() {
      _selectedRegionIndex = index;
      _selectedLandmark = null;
    });
    _resetZoom();
  }

  void _resetZoom() {
    _transformationController.value = Matrix4.identity();
  }

  void _zoomBy(double factor) {
    final matrix = _transformationController.value;
    final currentScale = matrix.getMaxScaleOnAxis();
    final newScale = (currentScale * factor).clamp(0.7, 8.0);
    if ((newScale - currentScale).abs() < 0.0001) return;

    final RenderBox? box = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    final viewportWidth = (box != null && box.hasSize) ? box.size.width : 360.0;
    final viewportHeight = (box != null && box.hasSize) ? box.size.height : 560.0;
    final center = Offset(viewportWidth / 2, viewportHeight / 2);
    final sceneCenter = _transformationController.toScene(center);

    final newDx = center.dx - (sceneCenter.dx * newScale);
    final newDy = center.dy - (sceneCenter.dy * newScale);

    _transformationController.value = Matrix4.identity()
      ..translateByDouble(newDx, newDy, 0.0, 1.0)
      ..scaleByDouble(newScale, newScale, 1.0, 1.0);
  }

  void _handleDoubleTap(Size mapSize) {
    final currentScale = _transformationController.value.getMaxScaleOnAxis();
    if (currentScale > 1.25) {
      _resetZoom();
    } else {
      final RenderBox? box = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
      final viewportSize = (box != null && box.hasSize) ? box.size : const Size(360, 560);
      final mapLeft = (viewportSize.width - mapSize.width) / 2;
      final mapTop = (viewportSize.height - mapSize.height) / 2;

      final localOnMap = _doubleTapDetails?.localPosition ?? Offset(mapSize.width / 2, mapSize.height / 2);
      final sceneFocal = Offset(mapLeft + localOnMap.dx, mapTop + localOnMap.dy);
      final tapScreenPos = MatrixUtils.transformPoint(_transformationController.value, sceneFocal);

      const targetScale = 2.6;
      final newDx = tapScreenPos.dx - (sceneFocal.dx * targetScale);
      final newDy = tapScreenPos.dy - (sceneFocal.dy * targetScale);
      _transformationController.value = Matrix4.identity()
        ..translateByDouble(newDx, newDy, 0.0, 1.0)
        ..scaleByDouble(targetScale, targetScale, 1.0, 1.0);
    }
  }

  void _focusOnLandmark(RegionLandmark landmark) {
    setState(() {
      _selectedLandmark = landmark;
      if (_labelMode == 2) _labelMode = 0;
    });
    if (landmark.mapX == null || landmark.mapY == null || _renderedMapSize.isEmpty) {
      return;
    }

    final RenderBox? box = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    final viewportSize = (box != null && box.hasSize) ? box.size : const Size(360, 560);

    // Map widget is centered inside the viewport (initial scale 1.0 fits inside viewportSize)
    final double mapLeft = (viewportSize.width - _renderedMapSize.width) / 2;
    final double mapTop = (viewportSize.height - _renderedMapSize.height) / 2;

    final double sceneX = mapLeft + (landmark.mapX! * _renderedMapSize.width);
    final double sceneY = mapTop + (landmark.mapY! * _renderedMapSize.height);

    const double targetScale = 2.4;
    final double dx = (viewportSize.width / 2) - (sceneX * targetScale);
    final double dy = (viewportSize.height / 2) - (sceneY * targetScale);

    _transformationController.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0.0, 1.0)
      ..scaleByDouble(targetScale, targetScale, 1.0, 1.0);
  }

  /// Opens the interactive Landmark & Location Guide with search, category filtering, and directions.
  void _showLandmarksSheet(RegionMapEntry region) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF141422),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return LandmarksSheetWidget(
          region: region,
          onLocateOnMap: (landmark) {
            Navigator.pop(ctx);
            _focusOnLandmark(landmark);
          },
        );
      },
    );
  }

  Widget _buildMapImage(RegionMapEntry region) {
    return Image.asset(
      region.assetPath,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      errorBuilder: (context, error, stackTrace) {
        // Fallback to fast CDN if local asset is somehow missing
        return CachedNetworkImage(
          imageUrl: region.fallbackUrl,
          httpHeaders: kIsWeb ? null : _fandomHeaders,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          placeholder: (ctx, url) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 44,
                  height: 44,
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(region.themeColor),
                    strokeWidth: 3,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Loading high-res ${region.name} labeled map...',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
          errorWidget: (ctx, url, err) => Center(
            child: Container(
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E2E),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white12),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.broken_image_rounded,
                      color: Colors.orangeAccent, size: 36),
                  const SizedBox(height: 12),
                  Text(
                    'Could not load ${region.name} map',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => setState(() {}),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: region.themeColor,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final region = _regions[_selectedRegionIndex];

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      appBar: _isFullscreen
          ? null
          : AppBar(
              backgroundColor: const Color(0xFF131320),
              elevation: 0,
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: region.themeColor.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.map_rounded,
                        color: region.themeColor, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${region.name} Map',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              actions: [
                // Quick info button to open location guide
                TextButton.icon(
                  onPressed: () => _showLandmarksSheet(region),
                  icon: Icon(Icons.explore_rounded,
                      color: region.themeColor, size: 18),
                  label: Text(
                    'Landmark Guide',
                    style: TextStyle(
                        color: region.themeColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ),
      body: SafeArea(
        top: _isFullscreen,
        bottom: true,
        child: Stack(
        children: [
          Column(
            children: [
              // 1. Region Selector Ribbon (hidden in fullscreen)
              if (!_isFullscreen) ...[
                Container(
                  color: const Color(0xFF131320),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: _regions.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final r = entry.value;
                        final isSelected = idx == _selectedRegionIndex;

                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: InkWell(
                            onTap: () => _onSelectRegion(idx),
                            borderRadius: BorderRadius.circular(20),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 6),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? r.themeColor.withValues(alpha: 0.25)
                                    : const Color(0xFF1E1E2E),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isSelected ? r.themeColor : Colors.white10,
                                  width: isSelected ? 1.6 : 0.8,
                                ),
                                boxShadow: isSelected
                                    ? [
                                        BoxShadow(
                                          color: r.themeColor
                                              .withValues(alpha: 0.35),
                                          blurRadius: 8,
                                          spreadRadius: 1,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isSelected) ...[
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: r.themeColor,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Text(
                                    r.name,
                                    style: TextStyle(
                                      color: isSelected
                                          ? Colors.white
                                          : Colors.white60,
                                      fontSize: 13,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],

              // 2. High-Resolution Labeled Map View with InteractiveViewer + Crisp Overlays
              Expanded(
                child: LayoutBuilder(
                  key: _viewportKey,
                  builder: (context, viewportConstraints) {
                    return InteractiveViewer(
                      transformationController: _transformationController,
                      minScale: 0.7,
                      maxScale: 8.0,
                      boundaryMargin: const EdgeInsets.all(500),
                      clipBehavior: Clip.hardEdge,
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: region.imageAspectRatio,
                          child: LayoutBuilder(
                            builder: (context, mapConstraints) {
                              final mapSize = Size(
                                mapConstraints.maxWidth,
                                mapConstraints.maxHeight,
                              );
                              _renderedMapSize = mapSize;
                              final pinnedLandmarks = region.landmarks
                                  .where((l) => l.mapX != null && l.mapY != null)
                                  .toList();

                              return Container(
                                decoration: BoxDecoration(
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.7),
                                      blurRadius: 24,
                                      spreadRadius: 6,
                                    ),
                                  ],
                                ),
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Positioned.fill(
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          if (_selectedLandmark != null) {
                                            setState(() => _selectedLandmark = null);
                                          }
                                        },
                                        onDoubleTapDown: (details) =>
                                            _doubleTapDetails = details,
                                        onDoubleTap: () => _handleDoubleTap(mapSize),
                                        child: _buildMapImage(region),
                                      ),
                                    ),
                                      if (!region.hasBakedLabels &&
                                          _labelMode != 2 &&
                                          pinnedLandmarks.isNotEmpty)
                                        Positioned.fill(
                                          child: ValueListenableBuilder<Matrix4>(
                                            valueListenable: _transformationController,
                                            builder: (context, matrix, _) {
                                              final currentZoom = matrix.getMaxScaleOnAxis();
                                              final badgeScale =
                                                  (1.0 / math.pow(currentZoom, 0.65))
                                                      .clamp(0.24, 1.05);

                                              return Stack(
                                                clipBehavior: Clip.none,
                                                children: pinnedLandmarks.where((l) {
                                                  if (_labelMode == 1 && l.type == 'Route') {
                                                    return false;
                                                  }
                                                  return true;
                                                }).map((landmark) {
                                                  final isRoute = landmark.type == 'Route';
                                                  final isLeague = landmark.type == 'League';
                                                  final isTownOrCity =
                                                      landmark.type == 'City' ||
                                                      landmark.type == 'Town';
                                                  final isSelected =
                                                      _selectedLandmark == landmark;

                                                  final Color accentColor = isLeague
                                                      ? const Color(0xFFFFD600)
                                                      : isRoute
                                                          ? const Color(0xFF81D4FA)
                                                          : isTownOrCity
                                                              ? region.themeColor
                                                              : const Color(0xFFCE93D8);

                                                  final px = landmark.mapX! * mapSize.width;
                                                  final py = landmark.mapY! * mapSize.height;
                                                  final label =
                                                      landmark.shortLabel ?? landmark.name;

                                                  return Positioned(
                                                    left: px,
                                                    top: py,
                                                    child: FractionalTranslation(
                                                      translation: const Offset(-0.5, -0.5),
                                                      child: Transform.scale(
                                                        scale: badgeScale,
                                                        alignment: Alignment.center,
                                                        child: GestureDetector(
                                                          onTap: () {
                                                            setState(() {
                                                              _selectedLandmark = landmark;
                                                            });
                                                          },
                                                          child: Container(
                                                            padding: EdgeInsets.symmetric(
                                                              horizontal: isRoute ? 4.5 : 6,
                                                              vertical: isRoute ? 1.5 : 2.5,
                                                            ),
                                                            decoration: BoxDecoration(
                                                              color: isSelected
                                                                  ? accentColor
                                                                  : const Color(0xFF0E101C)
                                                                      .withValues(alpha: 0.88),
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                      isRoute ? 4 : 7),
                                                              border: Border.all(
                                                                color: isSelected
                                                                    ? Colors.white
                                                                    : accentColor.withValues(
                                                                        alpha: 0.85),
                                                                width: isSelected ? 1.5 : 0.9,
                                                              ),
                                                              boxShadow: [
                                                                BoxShadow(
                                                                  color: Colors.black
                                                                      .withValues(alpha: 0.65),
                                                                  blurRadius: 3,
                                                                  offset: const Offset(0, 1),
                                                                ),
                                                              ],
                                                            ),
                                                            child: Row(
                                                              mainAxisSize: MainAxisSize.min,
                                                              children: [
                                                                if (!isRoute) ...[
                                                                  Container(
                                                                    width: 5,
                                                                    height: 5,
                                                                    decoration: BoxDecoration(
                                                                      color: isSelected
                                                                          ? Colors.black
                                                                          : accentColor,
                                                                      shape: BoxShape.circle,
                                                                    ),
                                                                  ),
                                                                  const SizedBox(width: 4),
                                                                ],
                                                                Text(
                                                                  label,
                                                                  style: TextStyle(
                                                                    color: isSelected
                                                                        ? Colors.black
                                                                        : (isRoute
                                                                            ? const Color(
                                                                                0xFFE1F5FE)
                                                                            : Colors.white),
                                                                    fontSize:
                                                                        isRoute ? 8.5 : 9.5,
                                                                    fontWeight: isRoute
                                                                        ? FontWeight.w600
                                                                        : FontWeight.w700,
                                                                    letterSpacing: 0.1,
                                                                    height: 1.1,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                                }).toList(),
                                              );
                                            },
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                    );
                  },
                ),
              ),
            ],
          ),

          // 3. Floating Region & Games Badge (Top Left, hidden in fullscreen)
          if (!_isFullscreen)
            Positioned(
              top: 56,
              left: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF161626).withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white12),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.4),
                        blurRadius: 6),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: region.themeColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${region.name} • ${region.generation}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // 3b. Floating Label Visibility Toggle (Top Right, for overlay-labeled regions)
          if (!region.hasBakedLabels)
            Positioned(
              top: _isFullscreen ? 12 : 56,
              right: 14,
              child: InkWell(
                onTap: () {
                  setState(() {
                    _labelMode = (_labelMode + 1) % 3;
                    if (_labelMode == 2) _selectedLandmark = null;
                  });
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF161626).withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _labelMode == 2
                          ? Colors.white12
                          : region.themeColor.withValues(alpha: 0.6),
                    ),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.4),
                          blurRadius: 6),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _labelMode == 2
                            ? Icons.label_off_outlined
                            : Icons.label_rounded,
                        size: 14,
                        color: _labelMode == 2 ? Colors.white60 : region.themeColor,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _labelMode == 0
                            ? 'Towns & Routes'
                            : (_labelMode == 1 ? 'Towns Only' : 'Labels Off'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // 3c. Selected Landmark Quick Info Card
          if (_selectedLandmark != null)
            Positioned(
              bottom: 72,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF181828).withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: region.themeColor.withValues(alpha: 0.65)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.55),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: region.themeColor.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: region.themeColor.withValues(alpha: 0.6)),
                          ),
                          child: Text(
                            _selectedLandmark!.type,
                            style: TextStyle(
                              color: region.themeColor,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _selectedLandmark!.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18, color: Colors.white60),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                          onPressed: () => setState(() => _selectedLandmark = null),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _selectedLandmark!.description,
                      style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.3),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (_selectedLandmark!.gymBadge != null) ...[
                      const SizedBox(height: 5),
                      Text(
                        '★ ${_selectedLandmark!.gymBadge!}',
                        style: const TextStyle(
                          color: Color(0xFFFFD600),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

          // 4. Floating Zoom & Fullscreen Controls (Bottom Right)
          Positioned(
            bottom: 20,
            right: 16,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E2E).withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.4),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.add_rounded,
                        size: 19, color: Colors.white),
                    tooltip: 'Zoom in',
                    constraints:
                        const BoxConstraints(minWidth: 38, minHeight: 38),
                    padding: EdgeInsets.zero,
                    onPressed: () => _zoomBy(1.35),
                  ),
                  Container(height: 18, width: 1, color: Colors.white12),
                  IconButton(
                    icon: const Icon(Icons.remove_rounded,
                        size: 19, color: Colors.white),
                    tooltip: 'Zoom out',
                    constraints:
                        const BoxConstraints(minWidth: 38, minHeight: 38),
                    padding: EdgeInsets.zero,
                    onPressed: () => _zoomBy(0.74),
                  ),
                  Container(height: 18, width: 1, color: Colors.white12),
                  IconButton(
                    icon: Icon(Icons.fit_screen_rounded,
                        size: 19, color: region.themeColor),
                    tooltip: 'Reset view',
                    constraints:
                        const BoxConstraints(minWidth: 38, minHeight: 38),
                    padding: EdgeInsets.zero,
                    onPressed: _resetZoom,
                  ),
                  Container(height: 18, width: 1, color: Colors.white12),
                  IconButton(
                    icon: Icon(
                      _isFullscreen
                          ? Icons.fullscreen_exit_rounded
                          : Icons.fullscreen_rounded,
                      size: 19,
                      color: Colors.white70,
                    ),
                    tooltip: _isFullscreen ? 'Exit fullscreen' : 'Fullscreen',
                    constraints:
                        const BoxConstraints(minWidth: 38, minHeight: 38),
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      setState(() {
                        _isFullscreen = !_isFullscreen;
                      });
                    },
                  ),
                ],
              ),
            ),
          ),

          // 5. Floating Landmark & Route Navigator Button (Bottom Left)
          Positioned(
            bottom: 20,
            left: 16,
            child: InkWell(
              onTap: () => _showLandmarksSheet(region),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E2E).withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: region.themeColor.withValues(alpha: 0.6)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.4),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.explore_outlined,
                        color: region.themeColor, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      '${region.landmarks.length} Routes & Places',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }
}

