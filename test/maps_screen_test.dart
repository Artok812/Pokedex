import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:Pokedex/screens/maps_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('All map asset files exist on disk and decode correctly', () async {
    final mapFiles = [
      'assets/images/maps/kanto.jpg',
      'assets/images/maps/johto.webp',
      'assets/images/maps/hoenn.webp',
      'assets/images/maps/sinnoh.jpg',
      'assets/images/maps/unova.webp',
      'assets/images/maps/kalos.webp',
      'assets/images/maps/alola.webp',
      'assets/images/maps/galar.webp',
      'assets/images/maps/hisui.webp',
      'assets/images/maps/paldea.webp',
    ];

    for (final path in mapFiles) {
      final file = File(path);
      expect(file.existsSync(), isTrue, reason: '$path should exist');
      final bytes = file.readAsBytesSync();
      expect(bytes.isNotEmpty, isTrue, reason: '$path should not be empty');

      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      print('$path: ${frame.image.width}x${frame.image.height} OK');
    }
  });

  testWidgets('MapsScreen renders interactive town, route, and landmark labels for unlabelled maps', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MapsScreen(initialRegionId: 'johto'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Towns, routes, and landmarks are rendered on Johto map
    expect(find.text('Towns & Routes'), findsOneWidget);
    expect(find.text('Goldenrod'), findsOneWidget);
    expect(find.text('New Bark'), findsOneWidget);
    expect(find.text('Rt 29'), findsOneWidget);
    expect(find.text('Mt. Silver'), findsOneWidget);

    // Tapping a pin opens its quick location info card
    await tester.tap(find.text('Goldenrod'));
    await tester.pump();
    expect(find.text('Goldenrod City'), findsOneWidget);
    expect(find.textContaining('Plain Badge'), findsOneWidget);

    // Label toggle cycles cleanly: Towns & Routes -> Towns Only -> Labels Off
    await tester.tap(find.text('Towns & Routes'));
    await tester.pump();
    expect(find.text('Towns Only'), findsOneWidget);
    expect(find.text('Rt 29'), findsNothing);
    expect(find.text('Goldenrod'), findsOneWidget);

    await tester.tap(find.text('Towns Only'));
    await tester.pump();
    expect(find.text('Labels Off'), findsOneWidget);
    expect(find.text('Goldenrod'), findsNothing);

    await tester.tap(find.text('Labels Off'));
    await tester.pump();
    expect(find.text('Towns & Routes'), findsOneWidget);

    // Switch to Paldea and verify cities & Area Zero labels render
    await tester.scrollUntilVisible(
      find.text('Paldea'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Paldea'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Mesagoza'), findsOneWidget);
    expect(find.text('Area Zero'), findsOneWidget);
    expect(find.text('Levincia'), findsOneWidget);

    // Verify bottom floating controls stay above a 48px Android system navigation bar
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(
          size: Size(400, 800),
          padding: EdgeInsets.only(bottom: 48),
        ),
        child: MaterialApp(
          home: MapsScreen(initialRegionId: 'johto'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final routesBtnBottom = tester.getBottomLeft(find.textContaining('Routes & Places')).dy;
    final zoomInBottom = tester.getBottomRight(find.byTooltip('Zoom in')).dy;
    expect(routesBtnBottom, lessThanOrEqualTo(800 - 48));
    expect(zoomInBottom, lessThanOrEqualTo(800 - 48));
  });
}

