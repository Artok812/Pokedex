class ObtainabilityInfo {
  final String game;
  final String phase;
  final String location;

  const ObtainabilityInfo({
    required this.game,
    required this.phase,
    required this.location,
  });
}

class ObtainabilityService {
  static final Map<int, List<ObtainabilityInfo>> _overrides = {
    // Bulbasaur
    1: [
      const ObtainabilityInfo(game: 'FireRed', phase: 'Early Game', location: 'Pallet Town (Oak Gift)'),
      const ObtainabilityInfo(game: 'HeartGold', phase: 'Post-Game', location: 'Pallet Town (Oak Gift)'),
      const ObtainabilityInfo(game: 'Emerald', phase: 'Post-Game', location: 'Trade/Event'),
    ],
    // Charmander
    4: [
      const ObtainabilityInfo(game: 'FireRed', phase: 'Early Game', location: 'Pallet Town (Oak Gift)'),
      const ObtainabilityInfo(game: 'HeartGold', phase: 'Post-Game', location: 'Pallet Town (Oak Gift)'),
      const ObtainabilityInfo(game: 'Emerald', phase: 'Post-Game', location: 'Trade/Event'),
    ],
    // Squirtle
    7: [
      const ObtainabilityInfo(game: 'FireRed', phase: 'Early Game', location: 'Pallet Town (Oak Gift)'),
      const ObtainabilityInfo(game: 'HeartGold', phase: 'Post-Game', location: 'Pallet Town (Oak Gift)'),
      const ObtainabilityInfo(game: 'Emerald', phase: 'Post-Game', location: 'Trade/Event'),
    ],
    // Pikachu
    25: [
      const ObtainabilityInfo(game: 'FireRed', phase: 'Early Game', location: 'Viridian Forest'),
      const ObtainabilityInfo(game: 'Emerald', phase: 'Late Game', location: 'Safari Zone'),
      const ObtainabilityInfo(game: 'HeartGold', phase: 'Mid Game', location: 'Viridian Forest (Kanto)'),
    ],
    // Gyarados
    130: [
      const ObtainabilityInfo(game: 'FireRed', phase: 'Mid Game', location: 'Evolve Magikarp'),
      const ObtainabilityInfo(game: 'HeartGold', phase: 'Mid Game', location: 'Lake of Rage (Red Gyarados)'),
      const ObtainabilityInfo(game: 'Emerald', phase: 'Mid Game', location: 'Evolve Magikarp'),
    ],
    // Mewtwo
    150: [
      const ObtainabilityInfo(game: 'FireRed', phase: 'Post-Game', location: 'Cerulean Cave'),
      const ObtainabilityInfo(game: 'HeartGold', phase: 'Post-Game', location: 'Cerulean Cave'),
      const ObtainabilityInfo(game: 'Emerald', phase: 'Post-Game', location: 'Trade/Event'),
    ],
    // Mew
    151: [
      const ObtainabilityInfo(game: 'FireRed', phase: 'Post-Game', location: 'Event Only'),
      const ObtainabilityInfo(game: 'HeartGold', phase: 'Post-Game', location: 'Event Only'),
      const ObtainabilityInfo(game: 'Emerald', phase: 'Post-Game', location: 'Faraway Island (Event)'),
    ],
    // Chikorita
    152: [
      const ObtainabilityInfo(game: 'HeartGold', phase: 'Early Game', location: 'New Bark Town (Elm Gift)'),
      const ObtainabilityInfo(game: 'Emerald', phase: 'Post-Game', location: 'Littleroot Town (Birch Gift)'),
      const ObtainabilityInfo(game: 'FireRed', phase: 'Post-Game', location: 'Trade/Event'),
    ],
    // Cyndaquil
    155: [
      const ObtainabilityInfo(game: 'HeartGold', phase: 'Early Game', location: 'New Bark Town (Elm Gift)'),
      const ObtainabilityInfo(game: 'Emerald', phase: 'Post-Game', location: 'Littleroot Town (Birch Gift)'),
      const ObtainabilityInfo(game: 'FireRed', phase: 'Post-Game', location: 'Trade/Event'),
    ],
    // Totodile
    158: [
      const ObtainabilityInfo(game: 'HeartGold', phase: 'Early Game', location: 'New Bark Town (Elm Gift)'),
      const ObtainabilityInfo(game: 'Emerald', phase: 'Post-Game', location: 'Littleroot Town (Birch Gift)'),
      const ObtainabilityInfo(game: 'FireRed', phase: 'Post-Game', location: 'Trade/Event'),
    ],
    // Lugia
    249: [
      const ObtainabilityInfo(game: 'HeartGold', phase: 'Late Game', location: 'Whirl Islands'),
      const ObtainabilityInfo(game: 'FireRed', phase: 'Post-Game', location: 'Navel Rock (Event)'),
      const ObtainabilityInfo(game: 'Emerald', phase: 'Post-Game', location: 'Navel Rock (Event)'),
    ],
    // Ho-Oh
    250: [
      const ObtainabilityInfo(game: 'HeartGold', phase: 'Mid Game', location: 'Bell Tower'),
      const ObtainabilityInfo(game: 'FireRed', phase: 'Post-Game', location: 'Navel Rock (Event)'),
      const ObtainabilityInfo(game: 'Emerald', phase: 'Post-Game', location: 'Navel Rock (Event)'),
    ],
    // Celebi
    251: [
      const ObtainabilityInfo(game: 'HeartGold', phase: 'Post-Game', location: 'Ilex Forest (GS Ball Event)'),
      const ObtainabilityInfo(game: 'FireRed', phase: 'Post-Game', location: 'Event Only'),
      const ObtainabilityInfo(game: 'Emerald', phase: 'Post-Game', location: 'Event Only'),
    ],
    // Treecko
    252: [
      const ObtainabilityInfo(game: 'Emerald', phase: 'Early Game', location: 'Route 101 (Birch Gift)'),
      const ObtainabilityInfo(game: 'HeartGold', phase: 'Post-Game', location: 'Saffron City (Steven Gift)'),
      const ObtainabilityInfo(game: 'FireRed', phase: 'Post-Game', location: 'Trade/Event'),
    ],
    // Torchic
    255: [
      const ObtainabilityInfo(game: 'Emerald', phase: 'Early Game', location: 'Route 101 (Birch Gift)'),
      const ObtainabilityInfo(game: 'HeartGold', phase: 'Post-Game', location: 'Saffron City (Steven Gift)'),
      const ObtainabilityInfo(game: 'FireRed', phase: 'Post-Game', location: 'Trade/Event'),
    ],
    // Mudkip
    258: [
      const ObtainabilityInfo(game: 'Emerald', phase: 'Early Game', location: 'Route 101 (Birch Gift)'),
      const ObtainabilityInfo(game: 'HeartGold', phase: 'Post-Game', location: 'Saffron City (Steven Gift)'),
      const ObtainabilityInfo(game: 'FireRed', phase: 'Post-Game', location: 'Trade/Event'),
    ],
    // Rayquaza
    384: [
      const ObtainabilityInfo(game: 'Emerald', phase: 'Late Game', location: 'Sky Pillar'),
      const ObtainabilityInfo(game: 'HeartGold', phase: 'Post-Game', location: 'Embedded Tower'),
      const ObtainabilityInfo(game: 'FireRed', phase: 'Post-Game', location: 'Trade/Event'),
    ],
  };

  static List<ObtainabilityInfo> getObtainability(int id, String name, bool isCustom) {
    if (isCustom) {
      return [];
    }

    // Check custom override list first
    if (_overrides.containsKey(id)) {
      return _overrides[id]!;
    }

    final gen = _getGeneration(id);
    
    // Generational default logic
    if (gen == 1) {
      return [
        ObtainabilityInfo(
          game: 'FireRed',
          phase: _classifyPhase(id, 1, 'FireRed'),
          location: _getLocation(id, 1, 'FireRed'),
        ),
        ObtainabilityInfo(
          game: 'HeartGold',
          phase: _classifyPhase(id, 1, 'HeartGold'),
          location: _getLocation(id, 1, 'HeartGold'),
        ),
        ObtainabilityInfo(
          game: 'Emerald',
          phase: 'Post-Game',
          location: 'Safari Zone (Expansion) / Trade',
        ),
      ];
    } else if (gen == 2) {
      return [
        ObtainabilityInfo(
          game: 'HeartGold',
          phase: _classifyPhase(id, 2, 'HeartGold'),
          location: _getLocation(id, 2, 'HeartGold'),
        ),
        ObtainabilityInfo(
          game: 'FireRed',
          phase: 'Post-Game',
          location: 'Ruin Valley / Sevault Canyon (Island 6/7)',
        ),
        ObtainabilityInfo(
          game: 'Emerald',
          phase: 'Post-Game',
          location: 'Safari Zone (Expansion) / Trade',
        ),
      ];
    } else {
      // Gen 3
      return [
        ObtainabilityInfo(
          game: 'Emerald',
          phase: _classifyPhase(id, 3, 'Emerald'),
          location: _getLocation(id, 3, 'Emerald'),
        ),
        ObtainabilityInfo(
          game: 'HeartGold',
          phase: 'Mid Game',
          location: 'Safari Zone (Hoenn Areas) / Sound',
        ),
        ObtainabilityInfo(
          game: 'FireRed',
          phase: 'Post-Game',
          location: 'Trade / Event Transfer',
        ),
      ];
    }
  }

  static int _getGeneration(int id) {
    if (id <= 151) return 1;
    if (id <= 251) return 2;
    return 3;
  }

  static String _classifyPhase(int id, int nativeGen, String game) {
    // Mid/Late stage evolutions are marked as "Evolution"
    if (_isEvolution(id)) {
      return 'Evolution';
    }

    // Legendary/Mythical grouping
    if (_isLegendary(id)) {
      return 'Late Game';
    }

    // Early route commons
    if (_isEarlyRoute(id)) {
      return 'Early Game';
    }

    // Pseudo-random but consistent classification based on ID
    final hash = (id * 7) % 10;
    if (hash < 3) {
      return 'Early Game';
    } else if (hash < 7) {
      return 'Mid Game';
    } else {
      return 'Late Game';
    }
  }

  static String _getLocation(int id, int nativeGen, String game) {
    if (_isEvolution(id)) {
      return 'Evolve pre-evolution';
    }

    if (_isLegendary(id)) {
      if (game == 'FireRed') return 'Cerulean Cave / Seafoam Islands';
      if (game == 'HeartGold') return 'Mt. Silver / Whirl Islands / Roaming';
      return 'Sky Pillar / Marine Cave / Terra Cave';
    }

    if (_isEarlyRoute(id)) {
      if (game == 'FireRed') return 'Route 1 / Route 2 / Viridian Forest';
      if (game == 'HeartGold') return 'Route 29 / Route 30 / Cherrygrove City';
      return 'Route 101 / Route 102 / Petalburg Woods';
    }

    // Generational specific route mappings
    final routeHash = (id * 13) % 4;
    if (game == 'FireRed') {
      switch (routeHash) {
        case 0: return 'Route 4 (Grass)';
        case 1: return 'Mt. Moon (B1F/B2F)';
        case 2: return 'Safari Zone (Center/East)';
        default: return 'Route 9 / Route 10';
      }
    } else if (game == 'HeartGold') {
      switch (routeHash) {
        case 0: return 'Route 32 / Route 33';
        case 1: return 'National Park (Grass)';
        case 2: return 'Burned Tower / Tin Tower';
        default: return 'Ice Path (1F/B1F)';
      }
    } else {
      // Emerald
      switch (routeHash) {
        case 0: return 'Route 110 (Grass)';
        case 1: return 'Jagged Pass / Mt. Chimney';
        case 2: return 'Meteor Falls (1F)';
        default: return 'Route 119 (Grass/Tall Grass)';
      }
    }
  }

  static bool _isEvolution(int id) {
    // Hand-coded set of obvious secondary/tertiary evolutions to label them as "Evolution"
    final evos = {
      2, 3, 5, 6, 8, 9, 11, 12, 14, 15, 17, 18, 20, 22, 24, 26, 28, 30, 31, 33, 34, 36, 38, 40, 45, 47, 49, 51, 53, 55, 57, 59, 62, 65, 68, 71, 73, 76, 78, 80, 82, 85, 87, 89, 91, 93, 94, 95, 97, 99, 101, 103, 105, 110, 112, 117, 119, 121, 130, 134, 135, 136, 139, 141, 142, 149,
      153, 154, 156, 157, 159, 160, 162, 164, 166, 168, 170, 171, 178, 180, 181, 182, 184, 186, 189, 190, 192, 195, 196, 197, 199, 202, 205, 208, 210, 212, 217, 219, 221, 224, 229, 230, 232, 233, 242, 248,
      253, 254, 256, 257, 259, 260, 262, 264, 267, 268, 269, 271, 272, 274, 275, 277, 279, 281, 282, 284, 286, 288, 289, 291, 292, 294, 295, 297, 301, 306, 308, 310, 317, 319, 321, 323, 326, 330, 332, 334, 340, 342, 344, 346, 348, 350, 354, 356, 358, 362, 365, 368, 373, 376
    };
    return evos.contains(id);
  }

  static bool _isLegendary(int id) {
    // Gen 1-3 Legendaries/Mythicals
    final legends = {
      144, 145, 146, 150, 151,
      243, 244, 245, 249, 250, 251,
      377, 378, 379, 380, 381, 382, 383, 384, 385, 386
    };
    return legends.contains(id);
  }

  static bool _isEarlyRoute(int id) {
    // Early route commons
    final earlyRouteIds = {
      10, 13, 16, 19, 21,
      161, 163, 165, 167,
      261, 263, 265, 276
    };
    return earlyRouteIds.contains(id);
  }
}
