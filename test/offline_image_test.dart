import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:Pokedex/widgets/offline_image.dart';

void main() {
  testWidgets('OfflineImage handles base, variety, missing, and custom Pokémon without recursion', (tester) async {
    final testIds = [25, 10034, 10100, 9999, -1];

    for (final id in testIds) {
      for (final useArtwork in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: OfflineImage(
                pokemonId: id,
                width: 40,
                height: 40,
                useArtwork: useArtwork,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(OfflineImage), findsOneWidget);
      }
    }
  });
}
