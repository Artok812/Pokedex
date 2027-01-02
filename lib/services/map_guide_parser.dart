import 'package:flutter/services.dart';
import '../models/region_map_models.dart';

/// Parses `<region>_guides.svg` files into strongly-typed [MapPin] and [MapRoute] lists.
///
/// Expected SVG schema:
/// - `<svg width="2000" height="1500" viewBox="0 0 2000 1500">`
/// - `<circle id="..." data-name="..." data-type="..." cx="..." cy="..." />`
/// - `<path id="..." data-name="..." data-type="..." d="M x y L x y ..." />`
class MapGuideParser {
  static final Map<String, ParsedRegionGuide> _cache = {};

  static Future<ParsedRegionGuide> loadFromAsset(
    String assetPath, {
    double fallbackWidth = 2000,
    double fallbackHeight = 1500,
  }) async {
    final cached = _cache[assetPath];
    if (cached != null) return cached;

    final raw = await rootBundle.loadString(assetPath);
    final parsed = parse(
      raw,
      fallbackWidth: fallbackWidth,
      fallbackHeight: fallbackHeight,
    );
    _cache[assetPath] = parsed;
    return parsed;
  }

  static void clearCache() => _cache.clear();

  static ParsedRegionGuide parse(
    String svgContent, {
    double fallbackWidth = 2000,
    double fallbackHeight = 1500,
  }) {
    double width = fallbackWidth;
    double height = fallbackHeight;

    final viewBoxMatch = RegExp(
      r'viewBox="[\d.\-]+\s+[\d.\-]+\s+([\d.]+)\s+([\d.]+)"',
    ).firstMatch(svgContent);
    if (viewBoxMatch != null) {
      width = double.tryParse(viewBoxMatch.group(1)!) ?? width;
      height = double.tryParse(viewBoxMatch.group(2)!) ?? height;
    } else {
      final wMatch = RegExp(r'<svg[^>]*\bwidth="([\d.]+)"').firstMatch(svgContent);
      final hMatch = RegExp(r'<svg[^>]*\bheight="([\d.]+)"').firstMatch(svgContent);
      if (wMatch != null) width = double.tryParse(wMatch.group(1)!) ?? width;
      if (hMatch != null) height = double.tryParse(hMatch.group(1)!) ?? height;
    }

    final pins = <MapPin>[];
    final circleRegex = RegExp(r'<circle\b([^>]*)/?>', caseSensitive: false);
    for (final m in circleRegex.allMatches(svgContent)) {
      final attrs = m.group(1) ?? '';
      final id = _attr(attrs, 'id');
      final name = _attr(attrs, 'data-name') ?? id;
      final type = _attr(attrs, 'data-type') ?? 'landmark';
      final cx = double.tryParse(_attr(attrs, 'cx') ?? '');
      final cy = double.tryParse(_attr(attrs, 'cy') ?? '');
      if (id != null && name != null && cx != null && cy != null) {
        pins.add(MapPin(id: id, name: name, type: type, x: cx, y: cy));
      }
    }

    final routes = <MapRoute>[];
    final pathRegex = RegExp(r'<path\b([^>]*)/?>', caseSensitive: false);
    for (final m in pathRegex.allMatches(svgContent)) {
      final attrs = m.group(1) ?? '';
      final id = _attr(attrs, 'id');
      final name = _attr(attrs, 'data-name') ?? id;
      final type = _attr(attrs, 'data-type') ?? 'land';
      final d = _attr(attrs, 'd');
      if (id != null && name != null && d != null && d.trim().isNotEmpty) {
        final pts = _parsePathPoints(d);
        if (pts.length >= 2) {
          routes.add(MapRoute(id: id, name: name, type: type, points: pts));
        }
      }
    }

    return ParsedRegionGuide(
      width: width,
      height: height,
      pins: pins,
      routes: routes,
    );
  }

  static String? _attr(String attrs, String name) {
    final m = RegExp('(?:^|\\s)${RegExp.escape(name)}="([^"]*)"').firstMatch(attrs);
    return m?.group(1);
  }

  static List<Offset> _parsePathPoints(String d) {
    final points = <Offset>[];
    final tokens = RegExp(r'[MLml]|-?\d+(?:\.\d+)?')
        .allMatches(d)
        .map((m) => m.group(0)!)
        .toList();

    int i = 0;
    String cmd = 'M';
    while (i < tokens.length) {
      final t = tokens[i];
      if (t == 'M' || t == 'L' || t == 'm' || t == 'l') {
        cmd = t;
        i++;
        continue;
      }
      if (i + 1 >= tokens.length) break;
      final x = double.tryParse(tokens[i]);
      final y = double.tryParse(tokens[i + 1]);
      if (x != null && y != null) {
        if ((cmd == 'm' || cmd == 'l') && points.isNotEmpty) {
          points.add(Offset(points.last.dx + x, points.last.dy + y));
        } else {
          points.add(Offset(x, y));
        }
        if (cmd == 'M') cmd = 'L';
        if (cmd == 'm') cmd = 'l';
      }
      i += 2;
    }
    return points;
  }
}
