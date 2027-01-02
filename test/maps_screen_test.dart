import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:Pokedex/data/region_specs.dart';
import 'package:Pokedex/screens/maps_screen.dart';
import 'package:Pokedex/services/map_guide_parser.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'All 11 PNG region maps and SVG guides exist and parse cleanly',
    () async {
      for (final spec in kRegionSpecs) {
        final imgFile = File(spec.imageAsset);
        expect(
          imgFile.existsSync(),
          isTrue,
          reason: '${spec.imageAsset} should exist',
        );
        final codec = await ui.instantiateImageCodec(imgFile.readAsBytesSync());
        final frame = await codec.getNextFrame();
        expect(frame.image.width, spec.defaultWidth.toInt(), reason: spec.id);
        expect(frame.image.height, spec.defaultHeight.toInt(), reason: spec.id);

      final guideFile = File(spec.guideAsset);
      expect(guideFile.existsSync(), isTrue, reason: '${spec.guideAsset} should exist');
      final parsed = MapGuideParser.parse(guideFile.readAsStringSync());
      expect(parsed.width, greaterThan(0), reason: spec.id);
      expect(parsed.height, greaterThan(0), reason: spec.id);
      expect(parsed.pins.length, greaterThanOrEqualTo(10), reason: spec.id);
      expect(parsed.routes.length, greaterThanOrEqualTo(4), reason: spec.id);
      }
    },
  );

  testWidgets(
    'MapsScreen loads Kanto and switches to Sinnoh with labels and selection',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: MapsScreen(initialRegionId: 'kanto')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kanto'), findsOneWidget);
      expect(find.text('Sinnoh'), findsOneWidget);
      expect(find.text('Pallet Town'), findsOneWidget);
      expect(find.text('Saffron City'), findsOneWidget);

      // Tap a pin to open its info card
      await tester.tap(find.text('Pewter City'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('CITY'), findsOneWidget);

      // Label mode toggle: All -> Towns -> Clean -> All
      await tester.tap(find.text('Towns'));
      await tester.pump();
      expect(find.text('Viridian Forest'), findsNothing);
      expect(find.text('Pallet Town'), findsOneWidget);

      await tester.tap(find.text('Clean'));
      await tester.pump();
      expect(find.text('Pallet Town'), findsNothing);

      await tester.tap(find.text('All'));
      await tester.pump();
      expect(find.text('Viridian Forest'), findsOneWidget);

      // Switch to Sinnoh
      await tester.tap(find.text('Sinnoh'));
      await tester.pumpAndSettle();
      expect(find.text('Twinleaf Town'), findsOneWidget);
      expect(find.text('Mt. Coronet'), findsOneWidget);
    },
  );
}
