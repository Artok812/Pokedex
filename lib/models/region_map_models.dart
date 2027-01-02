import 'package:flutter/material.dart';

/// A single interactive point location parsed from `<region>_guides.svg`.
class MapPin {
  final String id;
  final String name;
  final String type; // city, town, island, landmark, lake, league
  final double x; // Pixel coordinate in SVG viewBox space
  final double y;

  const MapPin({
    required this.id,
    required this.name,
    required this.type,
    required this.x,
    required this.y,
  });

  bool get isSettlement => type == 'city' || type == 'town' || type == 'island';
}

/// A vector route path parsed from `<region>_guides.svg`.
class MapRoute {
  final String id;
  final String name;
  final String type; // land, sea, bridge
  final List<Offset> points; // Polyline vertices in SVG viewBox space

  const MapRoute({
    required this.id,
    required this.name,
    required this.type,
    required this.points,
  });

  /// Approximate center along the route's total arc length for label placement.
  Offset get midpoint {
    if (points.isEmpty) return Offset.zero;
    if (points.length == 1) return points.first;
    double totalLen = 0;
    for (int i = 0; i < points.length - 1; i++) {
      totalLen += (points[i + 1] - points[i]).distance;
    }
    if (totalLen <= 0.001) return points.first;
    double half = totalLen / 2;
    for (int i = 0; i < points.length - 1; i++) {
      final seg = (points[i + 1] - points[i]).distance;
      if (half <= seg && seg > 0) {
        final t = half / seg;
        return Offset.lerp(points[i], points[i + 1], t)!;
      }
      half -= seg;
    }
    return points.last;
  }

  Rect get bounds {
    if (points.isEmpty) return Rect.zero;
    double minX = double.infinity;
    double minY = double.infinity;
    double maxX = double.negativeInfinity;
    double maxY = double.negativeInfinity;
    for (final p in points) {
      if (p.dx < minX) minX = p.dx;
      if (p.dy < minY) minY = p.dy;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy > maxY) maxY = p.dy;
    }
    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }
}

/// Parsed output of a `<region>_guides.svg` file.
class ParsedRegionGuide {
  final double width;
  final double height;
  final List<MapPin> pins;
  final List<MapRoute> routes;

  const ParsedRegionGuide({
    required this.width,
    required this.height,
    required this.pins,
    required this.routes,
  });
}

/// Static asset config for one supported region map.
/// Encounter data is fetched dynamically from PokeAPI's offline DB via `LocationService`.
class RegionMapSpec {
  final String id;
  final String name;
  final String generation;
  final String games;
  final Color themeColor;
  final String imageAsset;
  final String guideAsset;
  final double defaultWidth;
  final double defaultHeight;

  const RegionMapSpec({
    required this.id,
    required this.name,
    required this.generation,
    required this.games,
    required this.themeColor,
    required this.imageAsset,
    required this.guideAsset,
    this.defaultWidth = 2304,
    this.defaultHeight = 1728,
  });
}
