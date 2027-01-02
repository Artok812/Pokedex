import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/region_specs.dart';
import '../models/pokemon.dart';
import '../models/region_map_models.dart';
import '../services/location_service.dart';
import '../services/map_guide_parser.dart';
import '../utils/app_colors.dart';
import '../widgets/maps/region_route_painter.dart';
import 'pokemon_detail_screen.dart';

/// Clean, SVG-guide-driven interactive Region Maps screen.
///
/// Each region pairs a high-resolution, text-free base image with a matching
/// `<region>_guides.svg` file containing pixel-exact `<circle>` pins and
/// `<path>` routes parsed at runtime via [MapGuideParser].
class MapsScreen extends StatefulWidget {
  final String? initialRegionId;

  const MapsScreen({super.key, this.initialRegionId});

  @override
  State<MapsScreen> createState() => _MapsScreenState();
}

class _MapsScreenState extends State<MapsScreen>
    with SingleTickerProviderStateMixin {
  late int _regionIndex;
  late final TransformationController _transformCtrl;
  late final AnimationController _animCtrl;
  Animation<Matrix4>? _matrixAnim;
  TapDownDetails? _doubleTapDetails;

  final GlobalKey _viewportKey = GlobalKey();
  ParsedRegionGuide? _guide;
  bool _isLoadingGuide = true;
  String? _guideError;

  String? _selectedId; // Pin or route ID
  bool _selectedIsRoute = false;
  int _labelMode = 0; // 0 = All, 1 = Towns & Cities, 2 = Clean
  bool _isFullscreen = false;
  double _zoomScale = 1.0;

  RegionMapSpec get _spec => kRegionSpecs[_regionIndex];

  @override
  void initState() {
    super.initState();
    _transformCtrl =
        TransformationController()..addListener(_onTransformChanged);
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    )..addListener(() {
      if (_matrixAnim != null) {
        _transformCtrl.value = _matrixAnim!.value;
      }
    });

    _regionIndex = 0;
    if (widget.initialRegionId != null) {
      final idx = kRegionSpecs.indexWhere(
        (r) => r.id.toLowerCase() == widget.initialRegionId!.toLowerCase(),
      );
      if (idx != -1) _regionIndex = idx;
    }
    _loadCurrentGuide();
  }

  void _onTransformChanged() {
    final next = _transformCtrl.value.getMaxScaleOnAxis();
    if ((next - _zoomScale).abs() > 0.12 && mounted) {
      setState(() => _zoomScale = next);
    }
  }

  @override
  void dispose() {
    _transformCtrl.removeListener(_onTransformChanged);
    _animCtrl.dispose();
    _transformCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentGuide() async {
    setState(() {
      _isLoadingGuide = true;
      _guideError = null;
      _selectedId = null;
      _selectedIsRoute = false;
    });
    try {
      final parsed = await MapGuideParser.loadFromAsset(
        _spec.guideAsset,
        fallbackWidth: _spec.defaultWidth,
        fallbackHeight: _spec.defaultHeight,
      );
      if (!mounted) return;
      setState(() {
        _guide = parsed;
        _isLoadingGuide = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _guide = null;
        _guideError = 'Could not load map guide: $e';
        _isLoadingGuide = false;
      });
    }
  }

  void _selectRegion(int idx) {
    if (idx == _regionIndex) return;
    _regionIndex = idx;
    _transformCtrl.value = Matrix4.identity();
    _loadCurrentGuide();
  }

  void _animateTo(Matrix4 target) {
    _matrixAnim = Matrix4Tween(
      begin: _transformCtrl.value,
      end: target,
    ).animate(CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutCubic));
    _animCtrl.forward(from: 0);
  }

  void _resetZoom() => _animateTo(Matrix4.identity());

  void _zoomBy(double factor) {
    final current = _transformCtrl.value;
    final currentScale = current.getMaxScaleOnAxis();
    final nextScale = (currentScale * factor).clamp(0.8, 6.0);
    if ((nextScale - currentScale).abs() < 0.001) return;

    final box = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    final size = (box != null && box.hasSize) ? box.size : const Size(360, 520);
    final center = Offset(size.width / 2, size.height / 2);
    final sceneCenter = _transformCtrl.toScene(center);
    final dx = center.dx - sceneCenter.dx * nextScale;
    final dy = center.dy - sceneCenter.dy * nextScale;

    _animateTo(
      Matrix4.identity()
        ..translateByDouble(dx, dy, 0, 1)
        ..scaleByDouble(nextScale, nextScale, 1, 1),
    );
  }

  void _focusMapPoint(double guideX, double guideY, {double scale = 2.6}) {
    final guide = _guide;
    if (guide == null) return;
    final box = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final viewport = box.size;
    final mapSize = _computeFittedMapSize(viewport, guide.width / guide.height);
    final mapLeft = (viewport.width - mapSize.width) / 2;
    final mapTop = (viewport.height - mapSize.height) / 2;
    final targetX = mapLeft + (guideX / guide.width) * mapSize.width;
    final targetY = mapTop + (guideY / guide.height) * mapSize.height;

    final dx = viewport.width / 2 - targetX * scale;
    final dy = viewport.height * 0.44 - targetY * scale;

    _animateTo(
      Matrix4.identity()
        ..translateByDouble(dx, dy, 0, 1)
        ..scaleByDouble(scale, scale, 1, 1),
    );
  }

  void _handleDoubleTap(Size viewport, Size mapSize) {
    final scale = _transformCtrl.value.getMaxScaleOnAxis();
    if (scale > 1.35) {
      _resetZoom();
      return;
    }
    final local =
        _doubleTapDetails?.localPosition ??
        Offset(mapSize.width / 2, mapSize.height / 2);
    final mapLeft = (viewport.width - mapSize.width) / 2;
    final mapTop = (viewport.height - mapSize.height) / 2;
    final scenePt = Offset(mapLeft + local.dx, mapTop + local.dy);
    const targetScale = 2.6;
    final dx = viewport.width / 2 - scenePt.dx * targetScale;
    final dy = viewport.height / 2 - scenePt.dy * targetScale;
    _animateTo(
      Matrix4.identity()
        ..translateByDouble(dx, dy, 0, 1)
        ..scaleByDouble(targetScale, targetScale, 1, 1),
    );
  }

  Size _computeFittedMapSize(Size viewport, double aspect) {
    if (viewport.width <= 0 || viewport.height <= 0) return Size.zero;
    double w = viewport.width;
    double h = w / aspect;
    if (h > viewport.height) {
      h = viewport.height;
      w = h * aspect;
    }
    return Size(w, h);
  }

  void _openLocationsSheet() {
    final guide = _guide;
    if (guide == null) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (_) => _LocationsSearchSheet(
            spec: _spec,
            guide: guide,
            onSelectPin: (pin) {
              Navigator.pop(context);
              setState(() {
                _selectedId = pin.id;
                _selectedIsRoute = false;
              });
              _focusMapPoint(pin.x, pin.y);
            },
            onSelectRoute: (route) {
              Navigator.pop(context);
              setState(() {
                _selectedId = route.id;
                _selectedIsRoute = true;
              });
              final mid = route.midpoint;
              _focusMapPoint(mid.dx, mid.dy, scale: 2.2);
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final guide = _guide;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar:
          _isFullscreen
              ? null
              : AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                title: const Text('Region Maps'),
                actions: [
                  IconButton(
                    tooltip: 'Search Locations',
                    icon: const Icon(Icons.search_rounded),
                    onPressed: guide != null ? _openLocationsSheet : null,
                  ),
                  IconButton(
                    tooltip: _isFullscreen ? 'Exit Fullscreen' : 'Fullscreen',
                    icon: const Icon(Icons.fullscreen_rounded),
                    onPressed: () => setState(() => _isFullscreen = true),
                  ),
                ],
              ),
      body: SafeArea(
        top: _isFullscreen,
        child: Column(
          children: [
            if (!_isFullscreen) _buildRegionSelector(),
            Expanded(
              child:
                  _isLoadingGuide
                      ? const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      )
                      : _guideError != null || guide == null
                      ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            _guideError ?? 'No map guide found.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.redAccent),
                          ),
                        ),
                      )
                      : _buildInteractiveMap(guide),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRegionSelector() {
    return SizedBox(
      height: 66,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        itemCount: kRegionSpecs.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final spec = kRegionSpecs[i];
          final selected = i == _regionIndex;
          return GestureDetector(
            onTap: () => _selectRegion(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color:
                    selected
                        ? spec.themeColor.withValues(alpha: 0.2)
                        : AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected ? spec.themeColor : Colors.grey[800]!,
                  width: 1.4,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    spec.name,
                    style: TextStyle(
                      color: selected ? Colors.white : Colors.grey[400],
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    spec.generation,
                    style: TextStyle(
                      color: selected ? spec.themeColor : Colors.grey[600],
                      fontSize: 9.5,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInteractiveMap(ParsedRegionGuide guide) {
    final aspect = guide.width / guide.height;

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(constraints.maxWidth, constraints.maxHeight);
        final mapSize = _computeFittedMapSize(viewport, aspect);

        return Stack(
          key: _viewportKey,
          children: [
            GestureDetector(
              onDoubleTapDown: (d) => _doubleTapDetails = d,
              onDoubleTap: () => _handleDoubleTap(viewport, mapSize),
              onTap: () {
                if (_selectedId != null) {
                  setState(() {
                    _selectedId = null;
                    _selectedIsRoute = false;
                  });
                }
              },
              child: InteractiveViewer(
                transformationController: _transformCtrl,
                minScale: 0.8,
                maxScale: 6.0,
                boundaryMargin: const EdgeInsets.all(140),
                child: SizedBox(
                  width: viewport.width,
                  height: viewport.height,
                  child: Center(
                    child: SizedBox(
                      width: mapSize.width,
                      height: mapSize.height,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned.fill(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(
                                _isFullscreen ? 0 : 12,
                              ),
                              child: Image.asset(
                                _spec.imageAsset,
                                fit: BoxFit.fill,
                                filterQuality: FilterQuality.medium,
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: RegionRoutePainter(
                                  routes: guide.routes,
                                  guideSize: Size(guide.width, guide.height),
                                  selectedRouteId:
                                      _selectedIsRoute ? _selectedId : null,
                                  showSubtleRoutes: _labelMode == 0,
                                ),
                              ),
                            ),
                          ),
                          if (_labelMode != 2)
                            ..._buildSmartOverlays(guide, mapSize),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Floating label mode pill
            Positioned(top: 10, left: 12, child: _buildLabelModeToggle()),

            // Floating zoom controls
            Positioned(
              top: 10,
              right: 12,
              child: Column(
                children: [
                  if (_isFullscreen)
                    _circleButton(
                      icon: Icons.fullscreen_exit_rounded,
                      onTap: () => setState(() => _isFullscreen = false),
                    ),
                  if (_isFullscreen) const SizedBox(height: 6),
                  _circleButton(
                    icon: Icons.add_rounded,
                    onTap: () => _zoomBy(1.4),
                  ),
                  const SizedBox(height: 6),
                  _circleButton(
                    icon: Icons.remove_rounded,
                    onTap: () => _zoomBy(1 / 1.4),
                  ),
                  const SizedBox(height: 6),
                  _circleButton(
                    icon: Icons.fit_screen_rounded,
                    onTap: _resetZoom,
                  ),
                ],
              ),
            ),

            // Selected location card
            if (_selectedId != null)
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: _buildSelectedCard(guide),
              ),
          ],
        );
      },
    );
  }

  int _pinPriority(MapPin pin) {
    if (!_selectedIsRoute && pin.id == _selectedId) return 0;
    if (pin.type == 'league') return 1;
    if (pin.type == 'city') return 2;
    if (pin.type == 'town') return 3;
    if (pin.type == 'island') return 4;
    if (pin.type == 'lake') return 5;
    return 6;
  }

  /// Renders pins & route badges with priority-based screen-space collision
  /// avoidance so labels never pile up when zoomed out, and smoothly appear
  /// as the user zooms in.
  List<Widget> _buildSmartOverlays(ParsedRegionGuide guide, Size mapSize) {
    final sx = mapSize.width / guide.width;
    final sy = mapSize.height / guide.height;
    final placed = <Rect>[];
    final invZoom = 1.0 / _zoomScale.clamp(0.8, 6.0);

    bool tryReserve(Rect rect) {
      for (final other in placed) {
        if (rect.overlaps(other)) return false;
      }
      placed.add(rect);
      return true;
    }

    final eligiblePins =
        guide.pins.where((pin) {
            if (_labelMode == 1 && !pin.isSettlement && pin.type != 'league') {
              return false;
            }
            return true;
          }).toList()
          ..sort((a, b) => _pinPriority(a).compareTo(_pinPriority(b)));

    final visiblePinLabelIds = <String>{};
    for (final pin in eligiblePins) {
      final isSelected = !_selectedIsRoute && pin.id == _selectedId;
      final px = pin.x * sx;
      final py = pin.y * sy;
      final halfW =
          (pin.name.length * 2.1 + 6.0).clamp(16.0, 44.0) *
          invZoom.clamp(0.32, 1.0);
      final h = 10.5 * invZoom.clamp(0.35, 1.0);
      final rect = Rect.fromLTRB(px - halfW, py - h - 4, px + halfW, py + 4);
      if (isSelected || tryReserve(rect)) {
        visiblePinLabelIds.add(pin.id);
        if (isSelected) placed.add(rect);
      }
    }

    final routeWidgets = <Widget>[];
    if (_labelMode == 0) {
      final sortedRoutes = List<MapRoute>.from(guide.routes)..sort((a, b) {
        final as = _selectedIsRoute && a.id == _selectedId ? 0 : 1;
        final bs = _selectedIsRoute && b.id == _selectedId ? 0 : 1;
        return as.compareTo(bs);
      });

      for (final route in sortedRoutes) {
        final mid = route.midpoint;
        final isSelected = _selectedIsRoute && _selectedId == route.id;
        final shortText = route.name
            .replaceAll('Cycling Road ', '')
            .replaceAll('Victory Road ', '')
            .replaceAll('(', '')
            .replaceAll(')', '')
            .replaceAll('Route ', 'R');
        final rx = mid.dx * sx;
        final ry = mid.dy * sy;
        final halfW =
            (shortText.length * 2.1 + 5.0).clamp(11.0, 34.0) *
            invZoom.clamp(0.32, 1.0);
        final h = 8.5 * invZoom.clamp(0.35, 1.0);
        final rect = Rect.fromLTRB(
          rx - halfW,
          ry - h / 2,
          rx + halfW,
          ry + h / 2,
        );
        if (!isSelected && !tryReserve(rect)) continue;
        if (isSelected) placed.add(rect);

        routeWidgets.add(
          Positioned(
            left: rx - 18,
            top: ry - 7,
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedId = route.id;
                  _selectedIsRoute = true;
                });
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 3.5,
                  vertical: 1,
                ),
                decoration: BoxDecoration(
                  color:
                      isSelected
                          ? const Color(0xFFFFC107)
                          : const Color(0xCC111827),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color:
                        isSelected
                            ? Colors.white
                            : (route.type == 'sea'
                                ? Colors.lightBlueAccent.withValues(alpha: 0.65)
                                : Colors.amber.withValues(alpha: 0.55)),
                    width: 0.7,
                  ),
                ),
                child: Text(
                  shortText,
                  style: TextStyle(
                    color: isSelected ? Colors.black : Colors.white,
                    fontSize: 5.5,
                    fontWeight: FontWeight.w700,
                    height: 1.05,
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }

    final pinWidgets =
        eligiblePins.map((pin) {
          final isSelected = !_selectedIsRoute && _selectedId == pin.id;
          final showLabel = visiblePinLabelIds.contains(pin.id);
          final dotSize =
              isSelected
                  ? 12.0
                  : (pin.type == 'city' || pin.type == 'league' ? 8.0 : 6.0);
          final dotColor = _pinColor(pin.type);

          return Positioned(
            left: pin.x * sx - 42,
            top: pin.y * sy - (showLabel ? 16 : dotSize / 2),
            width: 84,
            child: Center(
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedId = pin.id;
                    _selectedIsRoute = false;
                  });
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showLabel) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color:
                              isSelected
                                  ? _spec.themeColor
                                  : const Color(0xD90D111A),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color:
                                isSelected
                                    ? Colors.white
                                    : dotColor.withValues(alpha: 0.75),
                            width: isSelected ? 1.1 : 0.7,
                          ),
                        ),
                        child: Text(
                          pin.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: isSelected ? 7.0 : 5.6,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                          ),
                        ),
                      ),
                      const SizedBox(height: 1.5),
                    ],
                    Container(
                      width: dotSize,
                      height: dotSize,
                      decoration: BoxDecoration(
                        color: isSelected ? Colors.white : dotColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected ? _spec.themeColor : Colors.white,
                          width: isSelected ? 2 : 1.0,
                        ),
                        boxShadow:
                            isSelected
                                ? [
                                  BoxShadow(
                                    color: _spec.themeColor.withValues(
                                      alpha: 0.8,
                                    ),
                                    blurRadius: 8,
                                    spreadRadius: 1,
                                  ),
                                ]
                                : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList();

    return [...routeWidgets, ...pinWidgets];
  }

  Widget _buildLabelModeToggle() {
    const labels = ['All', 'Towns', 'Clean'];
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xCC121622),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.grey[800]!),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < labels.length; i++)
            GestureDetector(
              onTap: () => setState(() => _labelMode = i),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color:
                      i == _labelMode ? _spec.themeColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  labels[i],
                  style: TextStyle(
                    color: i == _labelMode ? Colors.black : Colors.grey[300],
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _circleButton({required IconData icon, required VoidCallback onTap}) {
    return Material(
      color: const Color(0xCC121622),
      shape: CircleBorder(side: BorderSide(color: Colors.grey[800]!)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 18, color: Colors.white),
        ),
      ),
    );
  }

  Widget _buildSelectedCard(ParsedRegionGuide guide) {
    String name = '';
    String typeLabel = '';
    Color accent = _spec.themeColor;

    if (_selectedIsRoute) {
      final r = guide.routes.where((x) => x.id == _selectedId).firstOrNull;
      if (r == null) return const SizedBox.shrink();
      name = r.name;
      typeLabel = '${r.type.toUpperCase()} ROUTE';
      accent = const Color(0xFFFFC107);
    } else {
      final p = guide.pins.where((x) => x.id == _selectedId).firstOrNull;
      if (p == null) return const SizedBox.shrink();
      name = p.name;
      typeLabel = p.type.toUpperCase();
      accent = _pinColor(p.type);
    }

    return _SelectedLocationCard(
      key: ValueKey('${_spec.id}:$_selectedId'),
      regionId: _spec.id,
      locationName: name,
      typeLabel: typeLabel,
      accent: accent,
      onClose: () => setState(() {
        _selectedId = null;
        _selectedIsRoute = false;
      }),
    );
  }

  Color _pinColor(String type) {
    switch (type) {
      case 'city':
        return const Color(0xFF38BDF8);
      case 'town':
        return const Color(0xFF34D399);
      case 'island':
        return const Color(0xFFA78BFA);
      case 'lake':
        return const Color(0xFF60A5FA);
      case 'league':
        return const Color(0xFFFBBF24);
      default:
        return const Color(0xFFFB923C);
    }
  }
}

class _SelectedLocationCard extends StatefulWidget {
  final String regionId;
  final String locationName;
  final String typeLabel;
  final Color accent;
  final VoidCallback onClose;

  const _SelectedLocationCard({
    super.key,
    required this.regionId,
    required this.locationName,
    required this.typeLabel,
    required this.accent,
    required this.onClose,
  });

  @override
  State<_SelectedLocationCard> createState() => _SelectedLocationCardState();
}

class _SelectedLocationCardState extends State<_SelectedLocationCard> {
  bool _loading = true;
  List<({int id, String name})> _encounters = const [];

  @override
  void initState() {
    super.initState();
    _loadEncounters();
  }

  Future<void> _loadEncounters() async {
    final lookupRegion =
        widget.regionId == 'lumiose' ? 'kalos' : widget.regionId;
    final versions = LocationService.regionToVersions[lookupRegion] ?? const [];
    final cleanedName = widget.locationName
        .replaceAll(RegExp(r'\s*\([^)]*\)'), '')
        .trim();

    final seen = <int, String>{};
    for (final v in versions) {
      final list = await LocationService.fetchEncountersForLocation(
        cleanedName,
        v,
      );
      for (final enc in list) {
        seen.putIfAbsent(enc.pokemonId, () => enc.pokemonName);
      }
    }

    if (!mounted) return;
    final sorted = seen.entries
        .map((e) => (id: e.key, name: e.value))
        .toList()
      ..sort((a, b) => a.id.compareTo(b.id));

    setState(() {
      _encounters = sorted;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xEE141824),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: widget.accent.withValues(alpha: 0.65),
          width: 1.4,
        ),
        boxShadow: const [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 14,
            offset: Offset(0, 6),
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
                  color: widget.accent.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  widget.typeLabel,
                  style: TextStyle(
                    color: widget.accent,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.locationName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: Colors.grey,
                ),
                onPressed: widget.onClose,
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: LinearProgressIndicator(minHeight: 2),
            )
          else if (_encounters.isEmpty)
            Text(
              'No wild encounters recorded in PokeAPI data.',
              style: TextStyle(color: Colors.grey[500], fontSize: 11.5),
            )
          else ...[
            Text(
              '${_encounters.length} Pokémon found (PokeAPI):',
              style: TextStyle(color: Colors.grey[400], fontSize: 11),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 30,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _encounters.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (_, i) {
                  final e = _encounters[i];
                  return ActionChip(
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    backgroundColor: AppColors.background,
                    label: Text(
                      formatPokemonName(e.name),
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              PokemonDetailScreen(initialPokemonId: e.id),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LocationsSearchSheet extends StatefulWidget {
  final RegionMapSpec spec;
  final ParsedRegionGuide guide;
  final ValueChanged<MapPin> onSelectPin;
  final ValueChanged<MapRoute> onSelectRoute;

  const _LocationsSearchSheet({
    required this.spec,
    required this.guide,
    required this.onSelectPin,
    required this.onSelectRoute,
  });

  @override
  State<_LocationsSearchSheet> createState() => _LocationsSearchSheetState();
}

class _LocationsSearchSheetState extends State<_LocationsSearchSheet> {
  String _query = '';
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final items =
        <({String name, String type, String subtitle, VoidCallback onTap})>[];

    if (_filter == 'all' || _filter != 'routes') {
      for (final p in widget.guide.pins) {
        if (_filter != 'all' && _filter != p.type) {
          if (!(_filter == 'landmarks' &&
              (p.type == 'landmark' ||
                  p.type == 'lake' ||
                  p.type == 'league'))) {
            continue;
          }
        }
        if (q.isNotEmpty && !p.name.toLowerCase().contains(q)) continue;
        items.add((
          name: p.name,
          type: p.type,
          subtitle: p.type.toUpperCase(),
          onTap: () => widget.onSelectPin(p),
        ));
      }
    }

    if (_filter == 'all' || _filter == 'routes') {
      for (final r in widget.guide.routes) {
        if (q.isNotEmpty && !r.name.toLowerCase().contains(q)) continue;
        items.add((
          name: r.name,
          type: 'route',
          subtitle: '${r.type.toUpperCase()} ROUTE',
          onTap: () => widget.onSelectRoute(r),
        ));
      }
    }

    final maxHeight = math.min(
      MediaQuery.of(context).size.height * 0.78,
      600.0,
    );

    return SizedBox(
      height: maxHeight,
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[700],
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              autofocus: false,
              onChanged: (v) => setState(() => _query = v),
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText:
                    'Search ${widget.spec.name} towns, routes, landmarks...',
                hintStyle: TextStyle(color: Colors.grey[500], fontSize: 13),
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                filled: true,
                fillColor: AppColors.background,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final chip in [
                  ('all', 'All'),
                  ('city', 'Cities'),
                  ('town', 'Towns'),
                  ('routes', 'Routes'),
                  ('landmarks', 'Landmarks'),
                  ('island', 'Islands'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(
                        chip.$2,
                        style: const TextStyle(fontSize: 12),
                      ),
                      selected: _filter == chip.$1,
                      selectedColor: widget.spec.themeColor.withValues(
                        alpha: 0.25,
                      ),
                      onSelected: (_) => setState(() => _filter = chip.$1),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child:
                items.isEmpty
                    ? Center(
                      child: Text(
                        'No matching locations.',
                        style: TextStyle(color: Colors.grey[500]),
                      ),
                    )
                    : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                      itemCount: items.length,
                      itemBuilder: (_, i) {
                        final it = items[i];
                        return ListTile(
                          dense: true,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          leading: Icon(
                            it.type == 'route'
                                ? Icons.route_rounded
                                : Icons.location_on_rounded,
                            color:
                                it.type == 'route'
                                    ? const Color(0xFFFFC107)
                                    : widget.spec.themeColor,
                            size: 20,
                          ),
                          title: Text(
                            it.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                            ),
                          ),
                          subtitle: Text(
                            it.subtitle,
                            style: TextStyle(
                              color: Colors.grey[500],
                              fontSize: 11,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            color: Colors.grey,
                            size: 18,
                          ),
                          onTap: it.onTap,
                        );
                      },
                    ),
          ),
        ],
      ),
    );
  }
}
