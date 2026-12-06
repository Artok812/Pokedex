import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../models/evolution_chain.dart';
import 'offline_image.dart';

/// An interactive, draggable, pinch-to-zoom evolutionary line graph.
///
/// ============================================================================
/// ARCHITECTURAL DECISIONS & DESIGN NOTES:
/// ----------------------------------------------------------------------------
/// 1. Interactive Canvas with Bounded Viewport:
///    - Bounded inside a fixed-height card (380px) with [ClipRRect] so that
///      large or branching evolution graphs never overflow the window or disrupt
///      the outer Pokémon info page scrolling.
///
/// 2. Unified Arena-Priority Gesture Handling Inside PageView + ScrollView:
///    - Uses a dedicated [_GraphInteractionRecognizer] that handles 1-finger node
///      taps, 1-finger node dragging, 1-finger canvas panning, 2-finger pinch
///      zooming + panning, and trackpad pan/zoom in one state machine.
///    - Claims gestures at 6px movement (or immediately on 2nd pointer down),
///      consistently beating outer `PageView` (HorizontalDrag, 18px) and
///      `SingleChildScrollView` (VerticalDrag, 18px) without `kScaleSlop`/`kPanSlop`
///      conflicts or node/canvas recognizer races.
///
/// 3. Unbounded Zoom & Center-Anchored Controls:
///    - Removes arbitrary min/max zoom restrictions so users can freely zoom in
///      and out via 2-finger pinch, mouse wheel, trackpad, or `+` / `-` buttons.
///
/// 4. Complete Recursive Tree & Radial Layout:
///    - Supports multi-branch stars (Eevee, Tyrogue, Applin) via radial hub
///      arrangement and all other chains (including stage-2/stage-3 branches and
///      dual Mega splits like Charmander -> Charmeleon -> Charizard -> X / Y) via
///      subtree-leaf-span left-to-right tree layout.
/// ============================================================================
class InteractiveEvolutionGraph extends StatefulWidget {
  final EvolutionNode rootNode;
  final int currentPokemonId;
  final String currentPokemonName;
  final Function(int id, String name) onSelectPokemon;
  final String Function(EvolutionNode node, List<EvolutionNode> siblings) getNodeDisplayName;
  final String Function(List<dynamic> details) getEvolutionMethod;
  final double height;

  const InteractiveEvolutionGraph({
    super.key,
    required this.rootNode,
    required this.currentPokemonId,
    required this.currentPokemonName,
    required this.onSelectPokemon,
    required this.getNodeDisplayName,
    required this.getEvolutionMethod,
    this.height = 380,
  });

  @override
  State<InteractiveEvolutionGraph> createState() => _InteractiveEvolutionGraphState();
}

class _InteractiveEvolutionGraphState extends State<InteractiveEvolutionGraph> {
  double _canvasWidth = 1200.0;
  double _canvasHeight = 900.0;
  double _viewportWidth = 350.0;
  bool _hasFittedInitialViewport = false;

  double _scale = 1.0;
  Offset _panOffset = Offset.zero;

  final List<_GraphNode> _nodes = [];
  final List<_GraphEdge> _edges = [];
  final Map<String, Offset> _initialPositions = {};

  String? _draggingNodeId;

  @override
  void initState() {
    super.initState();
    _buildGraphData();
    _computeInitialViewportTransform(_viewportWidth, applySetState: false);
  }

  @override
  void didUpdateWidget(covariant InteractiveEvolutionGraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rootNode != widget.rootNode ||
        oldWidget.currentPokemonId != widget.currentPokemonId ||
        oldWidget.currentPokemonName != widget.currentPokemonName) {
      _draggingNodeId = null;
      _hasFittedInitialViewport = false;
      _buildGraphData();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _computeInitialViewportTransform(_viewportWidth, applySetState: true);
        }
      });
    }
  }

  Offset _toScene(Offset viewportPoint) => (viewportPoint - _panOffset) / _scale;

  void _computeInitialViewportTransform(double viewportWidth, {required bool applySetState}) {
    if (!mounted || _nodes.isEmpty) return;

    final viewportHeight = widget.height;
    final bounds = _computeBounds(_nodes);

    final paddedWidth = bounds.width + 130.0;
    final paddedHeight = bounds.height + 140.0;

    final fitScaleX = (viewportWidth - 20.0) / paddedWidth;
    final fitScaleY = (viewportHeight - 32.0) / paddedHeight;
    final fitScale = math.min(fitScaleX, fitScaleY);

    double initialScale;
    Offset focusPoint;
    if (fitScale >= 0.52) {
      initialScale = fitScale.clamp(0.52, 1.0);
      focusPoint = bounds.center;
    } else {
      initialScale = 0.62;
      final target = _nodes.firstWhere(
        (n) => n.isCurrent,
        orElse: () => _nodes.first,
      );
      focusPoint = target.position;
    }

    final dx = (viewportWidth / 2) - (focusPoint.dx * initialScale);
    final dy = (viewportHeight / 2) - (focusPoint.dy * initialScale);

    if (applySetState) {
      setState(() {
        _scale = initialScale;
        _panOffset = Offset(dx, dy);
      });
    } else {
      _scale = initialScale;
      _panOffset = Offset(dx, dy);
    }
  }

  void _resetLayout() {
    setState(() {
      _draggingNodeId = null;
      for (var node in _nodes) {
        if (_initialPositions.containsKey(node.id)) {
          node.position = _initialPositions[node.id]!;
        }
      }
    });
    _computeInitialViewportTransform(_viewportWidth, applySetState: true);
  }

  void _zoomAround(Offset viewportFocal, double factor) {
    if (!factor.isFinite || factor <= 0) return;
    // Keep strictly positive scale to avoid matrix singularity / inversion
    final nextScale = math.max(0.01, _scale * factor);
    final sceneFocal = _toScene(viewportFocal);

    setState(() {
      _scale = nextScale;
      _panOffset = viewportFocal - (sceneFocal * _scale);
    });
  }

  void _zoomBy(double factor) {
    _zoomAround(Offset(_viewportWidth / 2, widget.height / 2), factor);
  }

  String? _hitTestNode(Offset localPoint) {
    final scenePoint = _toScene(localPoint);
    // Check in reverse paint order so topmost node wins
    for (int i = _nodes.length - 1; i >= 0; i--) {
      final n = _nodes[i];
      // Circle area (center n.position, radius 34) + label box below (96x42)
      final distFromCircle = (scenePoint - n.position).distance;
      final inLabel = scenePoint.dx >= n.position.dx - 48 &&
          scenePoint.dx <= n.position.dx + 48 &&
          scenePoint.dy >= n.position.dy - 32 &&
          scenePoint.dy <= n.position.dy + 68;
      if (distFromCircle <= 36 || inLabel) {
        return n.id;
      }
    }
    return null;
  }

  void _handleTapNode(String nodeId) {
    final node = _nodes.where((n) => n.id == nodeId).firstOrNull;
    if (node == null || node.isCurrent) return;
    widget.onSelectPokemon(
      node.rawNode.pokemon.id,
      node.rawNode.pokemon.name,
    );
  }

  void _handleDragNode(String nodeId, Offset viewportDelta) {
    final node = _nodes.where((n) => n.id == nodeId).firstOrNull;
    if (node == null) return;
    setState(() {
      _draggingNodeId = nodeId;
      final next = node.position + (viewportDelta / _scale);
      node.position = Offset(
        next.dx.clamp(60.0, _canvasWidth - 60.0),
        next.dy.clamp(50.0, _canvasHeight - 80.0),
      );
    });
  }

  void _handlePanCanvas(Offset viewportDelta) {
    setState(() {
      _panOffset += viewportDelta;
    });
  }

  void _handlePinchUpdate(Offset newFocal, Offset prevFocal, double scaleFactor) {
    if (!scaleFactor.isFinite || scaleFactor <= 0) return;
    final nextScale = math.max(0.01, _scale * scaleFactor);
    final sceneAtPrevFocal = _toScene(prevFocal);

    setState(() {
      _draggingNodeId = null;
      _scale = nextScale;
      _panOffset = newFocal - (sceneAtPrevFocal * _scale);
    });
  }

  void _handleGestureEnd() {
    if (_draggingNodeId != null) {
      setState(() {
        _draggingNodeId = null;
      });
    }
  }

  void _buildGraphData() {
    _nodes.clear();
    _edges.clear();
    _initialPositions.clear();

    int idCounter = 0;

    void collectNodes(EvolutionNode node, String? parentId, List<EvolutionNode> siblings) {
      final nodeId = 'node_${idCounter++}_${node.pokemon.id}';

      final isCurrent = node.pokemon.id == widget.currentPokemonId ||
          (widget.currentPokemonName.isNotEmpty &&
              node.pokemon.name.toLowerCase() == widget.currentPokemonName.toLowerCase());
      final displayName = widget.getNodeDisplayName(node, siblings);

      _nodes.add(_GraphNode(
        id: nodeId,
        rawNode: node,
        position: Offset.zero,
        displayName: displayName,
        isCurrent: isCurrent,
      ));

      if (parentId != null) {
        final methodText = widget.getEvolutionMethod(node.evolutionDetails);
        _edges.add(_GraphEdge(
          fromId: parentId,
          toId: nodeId,
          methodText: methodText,
        ));
      }

      for (var child in node.evolvesTo) {
        collectNodes(child, nodeId, node.evolvesTo);
      }
    }

    collectNodes(widget.rootNode, null, []);

    _computeInitialPositions();

    for (var node in _nodes) {
      _initialPositions[node.id] = node.position;
    }
  }

  Rect _computeBounds(List<_GraphNode> nodes) {
    if (nodes.isEmpty) return Rect.zero;
    double minX = double.infinity;
    double minY = double.infinity;
    double maxX = double.negativeInfinity;
    double maxY = double.negativeInfinity;

    for (final n in nodes) {
      if (n.position.dx < minX) minX = n.position.dx;
      if (n.position.dy < minY) minY = n.position.dy;
      if (n.position.dx > maxX) maxX = n.position.dx;
      if (n.position.dy > maxY) maxY = n.position.dy;
    }
    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }

  void _computeInitialPositions() {
    if (_nodes.isEmpty) return;

    final nodeMap = {for (final n in _nodes) n.id: n};
    final childrenMap = <String, List<String>>{
      for (final n in _nodes) n.id: [],
    };
    for (final edge in _edges) {
      childrenMap[edge.fromId]?.add(edge.toId);
    }

    final root = _nodes.first;
    final directChildren = childrenMap[root.id] ?? const [];

    if (directChildren.length > 2) {
      root.position = Offset.zero;
      final childCount = directChildren.length;
      final double baseRadius = childCount <= 4 ? 195.0 : (childCount <= 6 ? 220.0 : 250.0);

      for (int i = 0; i < childCount; i++) {
        final childNode = nodeMap[directChildren[i]]!;
        final double angle = (2 * math.pi / childCount) * i - (math.pi / 2);
        final pos = Offset(math.cos(angle) * baseRadius, math.sin(angle) * baseRadius);
        childNode.position = pos;

        _positionDescendantsRadial(
          childNode.id,
          pos,
          angle,
          185.0,
          nodeMap,
          childrenMap,
        );
      }
    } else {
      const double stepX = 210.0;
      const double stepY = 145.0;
      final leafCache = <String, int>{};

      int countLeaves(String id) {
        if (leafCache.containsKey(id)) return leafCache[id]!;
        final children = childrenMap[id] ?? const [];
        if (children.isEmpty) {
          leafCache[id] = 1;
          return 1;
        }
        int sum = 0;
        for (final childId in children) {
          sum += countLeaves(childId);
        }
        leafCache[id] = sum;
        return sum;
      }

      void placeSubtree(String id, int depth, double topY) {
        final children = childrenMap[id] ?? const [];
        if (children.isEmpty) {
          nodeMap[id]!.position = Offset(depth * stepX, topY + stepY / 2);
          return;
        }
        double cursorY = topY;
        for (final childId in children) {
          final leaves = countLeaves(childId);
          placeSubtree(childId, depth + 1, cursorY);
          cursorY += leaves * stepY;
        }
        final firstY = nodeMap[children.first]!.position.dy;
        final lastY = nodeMap[children.last]!.position.dy;
        nodeMap[id]!.position = Offset(depth * stepX, (firstY + lastY) / 2);
      }

      placeSubtree(root.id, 0, 0.0);
    }

    final rawBounds = _computeBounds(_nodes);
    _canvasWidth = math.max(1200.0, rawBounds.width + 600.0);
    _canvasHeight = math.max(900.0, rawBounds.height + 500.0);

    final canvasCenter = Offset(_canvasWidth / 2, _canvasHeight / 2);
    final shift = canvasCenter - rawBounds.center;
    for (final node in _nodes) {
      node.position += shift;
    }
  }

  void _positionDescendantsRadial(
    String parentId,
    Offset parentPos,
    double angle,
    double distance,
    Map<String, _GraphNode> nodeMap,
    Map<String, List<String>> childrenMap,
  ) {
    final children = childrenMap[parentId] ?? const [];
    if (children.isEmpty) return;

    for (int i = 0; i < children.length; i++) {
      final child = nodeMap[children[i]]!;
      final double subAngle = children.length == 1
          ? angle
          : angle + ((i - (children.length - 1) / 2.0) * 0.48);
      final nextPos = Offset(
        parentPos.dx + math.cos(subAngle) * distance,
        parentPos.dy + math.sin(subAngle) * distance,
      );
      child.position = nextPos;
      _positionDescendantsRadial(child.id, nextPos, subAngle, distance, nodeMap, childrenMap);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, Offset> nodePositionsMap = {
      for (var n in _nodes) n.id: n.position,
    };

    final transformMatrix = Matrix4.identity()
      ..translateByDouble(_panOffset.dx, _panOffset.dy, 0.0, 1.0)
      ..scaleByDouble(_scale, _scale, 1.0, 1.0);

    return Container(
      height: widget.height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF161626),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[850]!),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final measuredWidth = constraints.maxWidth.isFinite && constraints.maxWidth > 0
                ? constraints.maxWidth
                : _viewportWidth;
            if (!_hasFittedInitialViewport || (_viewportWidth - measuredWidth).abs() > 1.0) {
              _viewportWidth = measuredWidth;
              if (!_hasFittedInitialViewport) {
                _hasFittedInitialViewport = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) {
                    _computeInitialViewportTransform(_viewportWidth, applySetState: true);
                  }
                });
              }
            }

            return Stack(
              children: [
                // Background subtle grid
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _GridDotsPainter(),
                    ),
                  ),
                ),

                // Unified Canvas Interaction Layer (Touch Pinch, Pan, Node Drag/Tap, Mouse Wheel, Trackpad)
                Positioned.fill(
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerSignal: (event) {
                      if (event is PointerScrollEvent) {
                        GestureBinding.instance.pointerSignalResolver.register(event, (_) {
                          final factor = event.scrollDelta.dy < 0 ? 1.15 : (1.0 / 1.15);
                          _zoomAround(event.localPosition, factor);
                        });
                      } else if (event is PointerScaleEvent) {
                        GestureBinding.instance.pointerSignalResolver.register(event, (_) {
                          _zoomAround(event.localPosition, event.scale);
                        });
                      }
                    },
                    child: RawGestureDetector(
                      behavior: HitTestBehavior.opaque,
                      gestures: {
                        _GraphInteractionRecognizer:
                            GestureRecognizerFactoryWithHandlers<_GraphInteractionRecognizer>(
                          () => _GraphInteractionRecognizer(
                            onHitTestNode: _hitTestNode,
                            onTapNode: _handleTapNode,
                            onDragNode: _handleDragNode,
                            onPanCanvas: _handlePanCanvas,
                            onPinchUpdate: _handlePinchUpdate,
                            onGestureEnd: _handleGestureEnd,
                          ),
                          (instance) {
                            instance
                              ..onHitTestNode = _hitTestNode
                              ..onTapNode = _handleTapNode
                              ..onDragNode = _handleDragNode
                              ..onPanCanvas = _handlePanCanvas
                              ..onPinchUpdate = _handlePinchUpdate
                              ..onGestureEnd = _handleGestureEnd;
                          },
                        ),
                      },
                      child: ClipRect(
                        child: OverflowBox(
                          alignment: Alignment.topLeft,
                          minWidth: 0,
                          maxWidth: _canvasWidth,
                          minHeight: 0,
                          maxHeight: _canvasHeight,
                          child: Transform(
                            transform: transformMatrix,
                            alignment: Alignment.topLeft,
                            child: SizedBox(
                              width: _canvasWidth,
                              height: _canvasHeight,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  // Dynamic connecting arrows between nodes
                                  Positioned.fill(
                                    child: CustomPaint(
                                      painter: _EvolutionLinesPainter(
                                        edges: _edges,
                                        nodePositions: nodePositionsMap,
                                      ),
                                    ),
                                  ),

                                  // Evolution method badges positioned on edge midpoints
                                  ..._edges.map((edge) {
                                    final p1 = nodePositionsMap[edge.fromId];
                                    final p2 = nodePositionsMap[edge.toId];
                                    if (p1 == null || p2 == null || edge.methodText.isEmpty) {
                                      return const SizedBox.shrink();
                                    }

                                    final mid = Offset((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2);

                                    return Positioned(
                                      left: mid.dx - 70,
                                      top: mid.dy - 16,
                                      width: 140,
                                      child: Center(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF1A1A2E).withValues(alpha: 0.95),
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: Colors.white.withValues(alpha: 0.15),
                                              width: 0.8,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(alpha: 0.5),
                                                blurRadius: 4,
                                              ),
                                            ],
                                          ),
                                          child: Text(
                                            edge.methodText,
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.2,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                      ),
                                    );
                                  }),

                                  // Pokémon nodes
                                  ..._nodes.map((node) {
                                    final isBeingDragged = _draggingNodeId == node.id;
                                    return Positioned(
                                      left: node.position.dx - 50,
                                      top: node.position.dy - 31,
                                      width: 100,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 62,
                                            height: 62,
                                            decoration: BoxDecoration(
                                              color: node.isCurrent
                                                  ? const Color(0xFFFFD600).withValues(alpha: 0.2)
                                                  : const Color(0xFF1F1F32),
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: isBeingDragged
                                                    ? Colors.white
                                                    : (node.isCurrent
                                                        ? const Color(0xFFFFD600)
                                                        : Colors.grey[700]!),
                                                width: (node.isCurrent || isBeingDragged) ? 2.5 : 1.5,
                                              ),
                                              boxShadow: [
                                                if (node.isCurrent)
                                                  BoxShadow(
                                                    color: const Color(0xFFFFD600).withValues(alpha: 0.3),
                                                    blurRadius: 10,
                                                    spreadRadius: 2,
                                                  ),
                                                BoxShadow(
                                                  color: Colors.black.withValues(alpha: 0.4),
                                                  blurRadius: 6,
                                                  offset: const Offset(0, 3),
                                                ),
                                              ],
                                            ),
                                            child: ClipOval(
                                              child: Padding(
                                                padding: const EdgeInsets.all(4.0),
                                                child: OfflineImage(
                                                  pokemonId: node.rawNode.pokemon.id,
                                                  fit: BoxFit.contain,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 5),
                                          Container(
                                            constraints: const BoxConstraints(maxWidth: 96),
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(alpha: 0.75),
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(
                                                color: node.isCurrent
                                                    ? const Color(0xFFFFD600).withValues(alpha: 0.5)
                                                    : Colors.white10,
                                                width: 0.6,
                                              ),
                                            ),
                                            child: Text(
                                              node.displayName,
                                              style: TextStyle(
                                                color: node.isCurrent ? const Color(0xFFFFD600) : Colors.white,
                                                fontSize: 11,
                                                fontWeight: node.isCurrent ? FontWeight.bold : FontWeight.w500,
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.center,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Top-Left User Guidance Badge
                Positioned(
                  top: 12,
                  left: 12,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.touch_app_rounded, size: 13, color: Colors.white70),
                          SizedBox(width: 5),
                          Text(
                            'Drag nodes • Pinch to zoom',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Floating Controls: Zoom In, Zoom Out, Reset
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F1F32).withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.4),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
                          tooltip: 'Zoom in',
                          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                          padding: EdgeInsets.zero,
                          onPressed: () => _zoomBy(1.25),
                        ),
                        Container(height: 16, width: 1, color: Colors.white12),
                        IconButton(
                          icon: const Icon(Icons.remove_rounded, size: 18, color: Colors.white),
                          tooltip: 'Zoom out',
                          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                          padding: EdgeInsets.zero,
                          onPressed: () => _zoomBy(0.8),
                        ),
                        Container(height: 16, width: 1, color: Colors.white12),
                        IconButton(
                          icon: const Icon(Icons.refresh_rounded, size: 18, color: Color(0xFFFFD600)),
                          tooltip: 'Reset view and positions',
                          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                          padding: EdgeInsets.zero,
                          onPressed: _resetLayout,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Custom single-sequence recognizer that coordinates node taps, node drags,
/// canvas panning, and multi-touch pinch zooming without losing to outer
/// `PageView` or `SingleChildScrollView` recognizers.
class _GraphInteractionRecognizer extends OneSequenceGestureRecognizer {
  String? Function(Offset localPoint) onHitTestNode;
  void Function(String nodeId) onTapNode;
  void Function(String nodeId, Offset delta) onDragNode;
  void Function(Offset delta) onPanCanvas;
  void Function(Offset newFocal, Offset prevFocal, double scaleFactor) onPinchUpdate;
  void Function() onGestureEnd;

  _GraphInteractionRecognizer({
    required this.onHitTestNode,
    required this.onTapNode,
    required this.onDragNode,
    required this.onPanCanvas,
    required this.onPinchUpdate,
    required this.onGestureEnd,
  });

  final Map<int, Offset> _pointers = {};
  int? _primaryPointer;
  Offset? _downLocalPos;
  Offset _lastDragLocal = Offset.zero;
  String? _hitNodeId;
  bool _hasStartedDrag = false;
  bool _isPinching = false;
  Offset _lastPinchFocal = Offset.zero;
  double _lastPinchSpan = 0.0;
  double _lastTrackpadScale = 1.0;

  void _resetState() {
    _primaryPointer = null;
    _downLocalPos = null;
    _lastDragLocal = Offset.zero;
    _hitNodeId = null;
    _hasStartedDrag = false;
    _isPinching = false;
    _lastPinchFocal = Offset.zero;
    _lastPinchSpan = 0.0;
    _lastTrackpadScale = 1.0;
  }

  (Offset, double) _computeFocalAndSpan() {
    final pts = _pointers.values.take(2).toList();
    final focal = (pts[0] + pts[1]) / 2;
    final span = (pts[0] - pts[1]).distance;
    return (focal, span);
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _pointers[event.pointer] = event.localPosition;

    if (_pointers.length == 1) {
      _primaryPointer = event.pointer;
      _downLocalPos = event.localPosition;
      _lastDragLocal = event.localPosition;
      _hitNodeId = onHitTestNode(event.localPosition);
      _hasStartedDrag = false;
      _isPinching = false;
    } else if (_pointers.length >= 2) {
      // Immediately claim the arena as soon as a 2nd finger touches down so
      // outer PageView / SingleChildScrollView can never hijack pinch gestures.
      _isPinching = true;
      _hasStartedDrag = true;
      _hitNodeId = null;
      final (focal, span) = _computeFocalAndSpan();
      _lastPinchFocal = focal;
      _lastPinchSpan = span;
      resolve(GestureDisposition.accepted);
    }
  }

  @override
  void addAllowedPointerPanZoom(PointerPanZoomStartEvent event) {
    super.addAllowedPointerPanZoom(event);
    startTrackingPointer(event.pointer, event.transform);
    _lastTrackpadScale = 1.0;
    resolve(GestureDisposition.accepted);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerPanZoomStartEvent) {
      _lastTrackpadScale = 1.0;
      resolve(GestureDisposition.accepted);
      return;
    }
    if (event is PointerPanZoomUpdateEvent) {
      if (event.localPanDelta != Offset.zero) {
        onPanCanvas(event.localPanDelta);
      }
      if ((event.scale - _lastTrackpadScale).abs() > 0.0001 && _lastTrackpadScale > 0) {
        final factor = event.scale / _lastTrackpadScale;
        _lastTrackpadScale = event.scale;
        onPinchUpdate(event.localPosition, event.localPosition, factor);
      }
      return;
    }
    if (event is PointerPanZoomEndEvent) {
      stopTrackingPointer(event.pointer);
      onGestureEnd();
      return;
    }

    if (event is PointerMoveEvent) {
      if (!_pointers.containsKey(event.pointer)) return;
      _pointers[event.pointer] = event.localPosition;

      if (_pointers.length >= 2) {
        _isPinching = true;
        _hasStartedDrag = true;
        _hitNodeId = null;
        resolve(GestureDisposition.accepted);

        final (focal, span) = _computeFocalAndSpan();
        if (_lastPinchSpan > 1.0 && span > 1.0) {
          onPinchUpdate(focal, _lastPinchFocal, span / _lastPinchSpan);
        } else if (focal != _lastPinchFocal) {
          onPanCanvas(focal - _lastPinchFocal);
        }
        _lastPinchFocal = focal;
        _lastPinchSpan = span;
      } else if (_pointers.length == 1) {
        if (!_hasStartedDrag && _downLocalPos != null) {
          final moved = (event.localPosition - _downLocalPos!).distance;
          if (moved >= 6.0) {
            _hasStartedDrag = true;
            resolve(GestureDisposition.accepted);
          }
        }
        if (_hasStartedDrag) {
          final delta = event.localPosition - _lastDragLocal;
          _lastDragLocal = event.localPosition;
          if (delta != Offset.zero) {
            if (_hitNodeId != null) {
              onDragNode(_hitNodeId!, delta);
            } else {
              onPanCanvas(delta);
            }
          }
        }
      }
    } else if (event is PointerUpEvent) {
      final isTapOnNode =
          !_isPinching && !_hasStartedDrag && _hitNodeId != null && event.pointer == _primaryPointer;
      final tappedId = _hitNodeId;

      _pointers.remove(event.pointer);
      stopTrackingPointer(event.pointer);

      if (isTapOnNode && tappedId != null) {
        resolve(GestureDisposition.accepted);
        onTapNode(tappedId);
      }

      if (_pointers.length == 1) {
        // Transition smoothly from 2-finger pinch back to 1-finger canvas pan
        _isPinching = false;
        _hitNodeId = null;
        _primaryPointer = _pointers.keys.first;
        _lastDragLocal = _pointers.values.first;
        _downLocalPos = _lastDragLocal;
      } else if (_pointers.isEmpty) {
        if (!_hasStartedDrag && !isTapOnNode) {
          resolve(GestureDisposition.rejected);
        }
        _resetState();
        onGestureEnd();
      }
    } else if (event is PointerCancelEvent) {
      _pointers.remove(event.pointer);
      stopTrackingPointer(event.pointer);
      if (_pointers.isEmpty) {
        _resetState();
        onGestureEnd();
      } else if (_pointers.length == 1) {
        _isPinching = false;
        _hitNodeId = null;
        _primaryPointer = _pointers.keys.first;
        _lastDragLocal = _pointers.values.first;
      }
    }
  }

  @override
  void rejectGesture(int pointer) {
    _pointers.remove(pointer);
    stopTrackingPointer(pointer);
    if (_pointers.isEmpty) {
      _resetState();
      onGestureEnd();
    }
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _pointers.clear();
    _resetState();
  }

  @override
  String get debugDescription => 'graph_interaction';
}

class _GraphNode {
  final String id;
  final EvolutionNode rawNode;
  Offset position;
  final String displayName;
  final bool isCurrent;

  _GraphNode({
    required this.id,
    required this.rawNode,
    required this.position,
    required this.displayName,
    required this.isCurrent,
  });
}

class _GraphEdge {
  final String fromId;
  final String toId;
  final String methodText;

  _GraphEdge({
    required this.fromId,
    required this.toId,
    required this.methodText,
  });
}

class _EvolutionLinesPainter extends CustomPainter {
  final List<_GraphEdge> edges;
  final Map<String, Offset> nodePositions;

  _EvolutionLinesPainter({
    required this.edges,
    required this.nodePositions,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    final arrowPaint = Paint()
      ..color = const Color(0xFFFFD600).withValues(alpha: 0.8)
      ..style = PaintingStyle.fill;

    const double nodeRadius = 34.0;
    const double arrowSize = 6.0;

    for (var edge in edges) {
      final p1 = nodePositions[edge.fromId];
      final p2 = nodePositions[edge.toId];
      if (p1 == null || p2 == null) continue;

      final diff = p2 - p1;
      final dist = diff.distance;
      if (dist <= nodeRadius * 2) continue;

      final dir = diff / dist;
      final start = p1 + dir * nodeRadius;
      final end = p2 - dir * nodeRadius;

      canvas.drawLine(start, end, linePaint);

      final angle = math.atan2(dir.dy, dir.dx);
      final pArrow1 = end - Offset(math.cos(angle - 0.45) * arrowSize * 2, math.sin(angle - 0.45) * arrowSize * 2);
      final pArrow2 = end - Offset(math.cos(angle + 0.45) * arrowSize * 2, math.sin(angle + 0.45) * arrowSize * 2);

      final arrowPath = Path()
        ..moveTo(end.dx, end.dy)
        ..lineTo(pArrow1.dx, pArrow1.dy)
        ..lineTo(pArrow2.dx, pArrow2.dy)
        ..close();

      canvas.drawPath(arrowPath, arrowPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _EvolutionLinesPainter oldDelegate) => true;
}

class _GridDotsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final dotPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..style = PaintingStyle.fill;

    const double spacing = 28.0;
    for (double x = 0; x < size.width; x += spacing) {
      for (double y = 0; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), 1.0, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GridDotsPainter oldDelegate) => false;
}
