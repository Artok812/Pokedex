import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:Pokedex/screens/backup_screen.dart';
import 'package:Pokedex/services/backup_service.dart';

void main() {
  testWidgets('CompareChooseDialog renders unhandled changes in UI and falls back to pretty JSON', (WidgetTester tester) async {
    // 1. Create a SyncItem with mock local/remote JSON values containing obscure changes
    final syncItem = SyncItem(
      id: 'fakemon-123',
      name: 'Custom-Fakemon',
      boxName: 'fakemon_box',
      category: 'fakemon',
      localVal: jsonEncode({
        'name': 'Custom-Fakemon',
        'base_experience': 112,
        'is_secret_form': true,
        'moves_list': ['ember', 'scratch'],
        'nested_attributes': {
          'rarity': 'epic',
          'generation': 9,
        }
      }),
      remoteVal: jsonEncode({
        'name': 'Custom-Fakemon',
        'base_experience': 150,
        'is_secret_form': false,
        'moves_list': ['ember'],
        'nested_attributes': {
          'rarity': 'legendary',
          'generation': 9,
        }
      }),
    );

    // 2. Pump the CompareChooseDialog widget
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CompareChooseDialog(item: syncItem),
        ),
      ),
    );

    // Allow state to initialize and parse JSON
    await tester.pump();

    // 3. Verify high-level name header
    expect(find.text('CUSTOM FAKEMON'), findsOneWidget);

    // 4. Verify unhandled primitive changes are formatted and rendered directly in the UI as text
    // "base_experience" should be formatted as "Base Experience" and values should be shown
    expect(find.textContaining('Base Experience:'), findsNWidgets(2)); // Both APP and BACKUP columns
    expect(find.text('112'), findsOneWidget); // App value
    expect(find.text('150'), findsOneWidget); // Backup value

    // "is_secret_form" should be formatted as "Is Secret Form"
    expect(find.textContaining('Is Secret Form:'), findsNWidgets(2));
    expect(find.text('true'), findsOneWidget); // App value
    expect(find.text('false'), findsOneWidget); // Backup value

    // 5. Verify unhandled simple list primitive change is joined and rendered as text
    // "moves_list" -> "Moves List"
    expect(find.textContaining('Moves List:'), findsNWidgets(2));
    expect(find.text('ember, scratch'), findsOneWidget); // App value list
    expect(find.text('ember'), findsOneWidget); // Backup value list

    // 6. Verify unhandled complex nested object falls back to pretty printed JSON code blocks
    // "nested_attributes" -> "Nested Attributes"
    expect(find.text('Nested Attributes:'), findsNWidgets(2));
    
    // Check for pretty JSON content inside APP version
    expect(find.textContaining('"rarity": "epic"'), findsOneWidget);
    // Check for pretty JSON content inside BACKUP version
    expect(find.textContaining('"rarity": "legendary"'), findsOneWidget);
  });
}
