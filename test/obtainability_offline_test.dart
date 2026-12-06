import 'package:flutter_test/flutter_test.dart';
import 'package:Pokedex/services/obtainability_service.dart';

void main() {
  test('ObtainabilityService parses minified and raw encounters accurately', () {
    final sampleEncounters = [
      {
        'location': 'viridian-forest-area',
        'versions': [
          {
            'version': 'red',
            'details': [
              {'min': 3, 'max': 5, 'method': 'walk'},
            ]
          },
          {
            'version': 'blue',
            'details': [
              {'min': 3, 'max': 5, 'method': 'walk'},
            ]
          }
        ]
      }
    ];

    final parsed = ObtainabilityService.parseEncounters(sampleEncounters, pokemonId: 25);
    expect(parsed.containsKey('red'), isTrue);
    expect(parsed['red']!.first.locationName, equals('Viridian Forest Area'));
    expect(parsed['red']!.first.minLevel, equals(3));
    expect(parsed['red']!.first.maxLevel, equals(5));
    expect(parsed['red']!.first.method, equals('Walk'));
    expect(parsed['red']!.first.phase, equals('Early Game'));
  });

  test('Mudkip has Hoenn starters, HGSS and Scarlet/Violet encounters', () {
    final parsed = ObtainabilityService.parseEncounters([], pokemonId: 258);
    expect(parsed.containsKey('ruby'), isTrue);
    expect(parsed.containsKey('sapphire'), isTrue);
    expect(parsed.containsKey('emerald'), isTrue);
    expect(parsed.containsKey('omega-ruby'), isTrue);
    expect(parsed.containsKey('alpha-sapphire'), isTrue);
    expect(parsed.containsKey('heartgold'), isTrue);
    expect(parsed.containsKey('soulsilver'), isTrue);
    expect(parsed.containsKey('scarlet'), isTrue);
    expect(parsed.containsKey('violet'), isTrue);
    expect(parsed['ruby']!.first.locationName, contains('Route 101'));
  });
}
