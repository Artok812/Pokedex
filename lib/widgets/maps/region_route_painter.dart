import 'package:flutter/material.dart';
import '../../models/region_map_models.dart';

/// Paints SVG-defined routes directly over the region map artwork.
/// Selected routes glow crisply in gold/accent; unselected routes remain subtle.
class RegionRoutePainter extends CustomPainter {
  final List<MapRoute> routes;
  final Size guideSize;
  final String? selectedRouteId;
  final bool showSubtleRoutes;

  const RegionRoutePainter({
    required this.routes,
    required this.guideSize,
    required this.selectedRouteId,
    required this.showSubtleRoutes,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (guideSize.width <= 0 || guideSize.height <= 0) return;
    final sx = size.width / guideSize.width;
    final sy = size.height / guideSize.height;

    for (final route in routes) {
      if (route.points.length < 2) continue;
      final isSelected = route.id == selectedRouteId;
      if (!isSelected && !showSubtleRoutes) continue;

      final path = Path()
        ..moveTo(route.points.first.dx * sx, route.points.first.dy * sy);
      for (int i = 1; i < route.points.length; i++) {
        path.lineTo(route.points[i].dx * sx, route.points[i].dy * sy);
      }

      if (isSelected) {
        final glow = Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 9.0
          ..color = const Color(0xFFFFC107).withValues(alpha: 0.45);
        final core = Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 3.5
          ..color = const Color(0xFFFFE082);
        canvas.drawPath(path, glow);
        canvas.drawPath(path, core);
      } else {
        final subtle = Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 1.6
          ..color = route.type == 'sea'
              ? Colors.lightBlueAccent.withValues(alpha: 0.25)
              : Colors.white.withValues(alpha: 0.16);
        canvas.drawPath(path, subtle);
      }
    }
  }

  @override
  bool shouldRepaint(covariant RegionRoutePainter oldDelegate) {
    return oldDelegate.selectedRouteId != selectedRouteId ||
        oldDelegate.showSubtleRoutes != showSubtleRoutes ||
        oldDelegate.routes != routes ||
        oldDelegate.guideSize != guideSize;
  }
}
