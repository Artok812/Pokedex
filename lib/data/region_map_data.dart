import 'package:flutter/material.dart';

class Point2D {
  final double x; // 0.0 to 1.0 percentage across canvas width
  final double y; // 0.0 to 1.0 percentage across canvas height

  const Point2D(this.x, this.y);
}

enum LocationPinType {
  city,
  route,
  cave,
  landmark,
  league,
}

class LocationPin {
  final String id;
  final String name;
  final List<String> pokeApiKeys;
  final Point2D position;
  final LocationPinType type;
  final String? description;
  final List<String>? notableItems;
  final List<String>? features;

  const LocationPin({
    required this.id,
    required this.name,
    required this.pokeApiKeys,
    required this.position,
    required this.type,
    this.description,
    this.notableItems,
    this.features,
  });
}

class RegionRouteConnection {
  final Point2D start;
  final Point2D end;
  final Color color;
  final double width;
  final bool isWater;

  const RegionRouteConnection({
    required this.start,
    required this.end,
    this.color = const Color(0xFF333344),
    this.width = 5.0,
    this.isWater = false,
  });
}

class RegionMapData {
  final String id;
  final String name;
  final String gameTitle;
  final Color themeColor;
  final Color canvasBackgroundColor;
  final Color landColor;
  final Color seaColor;
  final List<LocationPin> pins;
  final List<RegionRouteConnection> connections;

  const RegionMapData({
    required this.id,
    required this.name,
    required this.gameTitle,
    required this.themeColor,
    required this.canvasBackgroundColor,
    required this.landColor,
    required this.seaColor,
    required this.pins,
    required this.connections,
  });

  static Map<String, RegionMapData> allRegions = {
    'kanto': _kantoData,
    'johto': _johtoData,
    'hoenn': _hoennData,
    'sinnoh': _sinnohData,
    'unova': _unovaData,
    'kalos': _kalosData,
    'alola': _alolaData,
    'galar': _galarData,
    'hisui': _hisuiData,
    'paldea': _paldeaData,
  };

  // --- 1. KALOS (OFFICIAL MAP TOPOLOGY) ---
  static const _kalosData = RegionMapData(
    id: 'kalos',
    name: 'Kalos',
    gameTitle: 'Pokémon X / Y',
    themeColor: Color(0xFFEC407A),
    canvasBackgroundColor: Color(0xFF132238),
    landColor: Color(0xFF3B7A46),
    seaColor: Color(0xFF21689C),
    connections: [
      // Central Spoke Hub from Lumiose
      RegionRouteConnection(start: Point2D(0.50, 0.45), end: Point2D(0.68, 0.60)), // R4 to Santalune
      RegionRouteConnection(start: Point2D(0.50, 0.45), end: Point2D(0.35, 0.58)), // R5 to Camphrier
      RegionRouteConnection(start: Point2D(0.50, 0.45), end: Point2D(0.50, 0.20)), // R14 to Laverre
      RegionRouteConnection(start: Point2D(0.50, 0.45), end: Point2D(0.65, 0.45)), // R16 to Lost Hotel
      RegionRouteConnection(start: Point2D(0.50, 0.45), end: Point2D(0.46, 0.35)), // R13 to Power Plant / Badlands

      // South & South-East Loop
      RegionRouteConnection(start: Point2D(0.68, 0.60), end: Point2D(0.68, 0.72)), // R3
      RegionRouteConnection(start: Point2D(0.68, 0.72), end: Point2D(0.68, 0.80)), // Aquacorde
      RegionRouteConnection(start: Point2D(0.68, 0.80), end: Point2D(0.68, 0.88)), // R1
      RegionRouteConnection(start: Point2D(0.68, 0.88), end: Point2D(0.68, 0.94)), // Vaniville
      RegionRouteConnection(start: Point2D(0.68, 0.60), end: Point2D(0.62, 0.70)), // R22 to Victory Road

      // West Coast Arc
      RegionRouteConnection(start: Point2D(0.35, 0.58), end: Point2D(0.35, 0.44)), // R6 / Parfum Palace
      RegionRouteConnection(start: Point2D(0.35, 0.58), end: Point2D(0.22, 0.58)), // R7 to Connecting Cave
      RegionRouteConnection(start: Point2D(0.22, 0.58), end: Point2D(0.22, 0.75)), // R8 to Ambrette
      RegionRouteConnection(start: Point2D(0.22, 0.75), end: Point2D(0.12, 0.75)), // R9 to Glittering Cave
      RegionRouteConnection(start: Point2D(0.22, 0.75), end: Point2D(0.14, 0.60)), // R10 to Cyllage
      RegionRouteConnection(start: Point2D(0.14, 0.60), end: Point2D(0.14, 0.45)), // R11 / Reflection Cave
      RegionRouteConnection(start: Point2D(0.14, 0.45), end: Point2D(0.08, 0.45)), // Geosenge Town
      RegionRouteConnection(start: Point2D(0.14, 0.45), end: Point2D(0.18, 0.35)), // Shalour City
      RegionRouteConnection(start: Point2D(0.18, 0.35), end: Point2D(0.32, 0.25)), // R12 to Azure Bay
      RegionRouteConnection(start: Point2D(0.32, 0.25), end: Point2D(0.42, 0.25)), // Coumarine City

      // North & East Arc
      RegionRouteConnection(start: Point2D(0.50, 0.20), end: Point2D(0.68, 0.25)), // R15 to Dendemille
      RegionRouteConnection(start: Point2D(0.68, 0.25), end: Point2D(0.82, 0.38)), // R17 to Anistar
      RegionRouteConnection(start: Point2D(0.82, 0.38), end: Point2D(0.88, 0.50)), // R18 to Terminus Cave
      RegionRouteConnection(start: Point2D(0.88, 0.50), end: Point2D(0.92, 0.60)), // Couriway Town
      RegionRouteConnection(start: Point2D(0.92, 0.60), end: Point2D(0.78, 0.70)), // R19 to Snowbelle
      RegionRouteConnection(start: Point2D(0.78, 0.70), end: Point2D(0.78, 0.85)), // R20 to Pokémon Village
      RegionRouteConnection(start: Point2D(0.78, 0.70), end: Point2D(0.62, 0.70)), // R21 to Victory Road
      RegionRouteConnection(start: Point2D(0.62, 0.70), end: Point2D(0.55, 0.70)), // Victory Road to League
    ],
    pins: [
      LocationPin(
        id: 'lumiose',
        name: 'Lumiose City',
        pokeApiKeys: ['kalos-lumiose-city', 'lumiose-city'],
        position: Point2D(0.50, 0.45),
        type: LocationPinType.city,
        description: 'Grand central city of light & Prism Tower Gym',
        notableItems: ['Voltage Badge', 'TM09 Venom Drench', 'Blastoisinite', 'Venusaurite', 'Charizardite X/Y', 'Lumiose Galette'],
        features: ['Prism Tower Electric Gym', 'Professor Sycamore Lab', 'Lysandre Labs', 'Looker Bureau', 'Boutique Couture'],
      ),
      LocationPin(
        id: 'r4',
        name: 'Route 4 (Parterre Way)',
        pokeApiKeys: ['kalos-route-4', 'route-4'],
        position: Point2D(0.59, 0.525),
        type: LocationPinType.route,
        description: 'Formal garden path filled with flowerbeds & Flabébé',
        notableItems: ['Poison Barb', 'Repel', 'Super Potion', 'Great Ball', 'Ether'],
        features: ['Flower Fields', 'Gardener Trainers'],
      ),
      LocationPin(
        id: 'santalune',
        name: 'Santalune City',
        pokeApiKeys: ['kalos-santalune-city', 'santalune-city'],
        position: Point2D(0.68, 0.60),
        type: LocationPinType.city,
        description: 'City of flowers, photography & Bug Gym',
        notableItems: ['Bug Badge', 'TM83 Infestation', 'Roller Skates', 'Exp. Share'],
        features: ['Santalune Bug Gym (Viola)', 'Trainer School', 'Roselia Fountain'],
      ),
      LocationPin(
        id: 'r3',
        name: 'Route 3 (Ouvert Way)',
        pokeApiKeys: ['kalos-route-3', 'route-3'],
        position: Point2D(0.68, 0.72),
        type: LocationPinType.route,
        description: 'Winding path along the forest pond',
        notableItems: ['Super Potion', 'Dawn Stone', 'Revive'],
        features: ['Pond Anglers', 'Sky Trainer spot'],
      ),
      LocationPin(
        id: 'aquacorde',
        name: 'Aquacorde Town',
        pokeApiKeys: ['kalos-aquacorde-town', 'aquacorde-town'],
        position: Point2D(0.68, 0.80),
        type: LocationPinType.city,
        description: 'Riverside town where you receive your starter Pokémon',
        notableItems: ['Kalos Starter Pokémon', 'Pokedex', 'Town Map'],
        features: ['Aquacorde River Bridge', 'Potion Merchant'],
      ),
      LocationPin(
        id: 'r1',
        name: 'Route 1 (Vaniville Pathway)',
        pokeApiKeys: ['kalos-route-1', 'route-1'],
        position: Point2D(0.68, 0.88),
        type: LocationPinType.route,
        description: 'Short forest path connecting Vaniville & Aquacorde',
        notableItems: ['Potion'],
        features: ['Peaceful Woodland Walk'],
      ),
      LocationPin(
        id: 'vaniville',
        name: 'Vaniville Town',
        pokeApiKeys: ['kalos-vaniville-town', 'vaniville-town'],
        position: Point2D(0.68, 0.94),
        type: LocationPinType.city,
        description: 'Quiet hometown of the Kalos protagonist',
        notableItems: ['Town Map', 'Rhyhorn Racing Saddle'],
        features: ['Player\'s Home', 'Rhyhorn Yard'],
      ),
      LocationPin(
        id: 'r5',
        name: 'Route 5 (Versant Way)',
        pokeApiKeys: ['kalos-route-5', 'route-5'],
        position: Point2D(0.42, 0.515),
        type: LocationPinType.route,
        description: 'Skate park route with grinding rails',
        notableItems: ['TM01 Hone Claws', 'Super Potion', 'Oran Berry', 'Sharp Beak'],
        features: ['Skate Park Rails', 'Horde Battles (Gulpin, Plusle, Minun)'],
      ),
      LocationPin(
        id: 'camphrier',
        name: 'Camphrier Town',
        pokeApiKeys: ['kalos-camphrier-town', 'camphrier-town'],
        position: Point2D(0.35, 0.58),
        type: LocationPinType.city,
        description: 'Historic town near Shibourne Castle',
        notableItems: ['TM46 Thief', 'Berry Juice', 'Full Heal'],
        features: ['Shibourne Castle', 'Name Rater'],
      ),
      LocationPin(
        id: 'r6',
        name: 'Route 6 & Parfum Palace',
        pokeApiKeys: ['kalos-route-6', 'parfum-palace'],
        position: Point2D(0.35, 0.44),
        type: LocationPinType.landmark,
        description: 'Grand palace gardens & Furfrou hedge maze',
        notableItems: ['Poke Flute', 'TM102 Secret Power', 'HM01 Cut', 'Leftovers'],
        features: ['Parfum Palace Courtyard', 'Furfrou Maze', 'Fireworks Balcony'],
      ),
      LocationPin(
        id: 'r7',
        name: 'Route 7 (Rivière Walk)',
        pokeApiKeys: ['kalos-route-7', 'route-7', 'berry-fields'],
        position: Point2D(0.28, 0.58),
        type: LocationPinType.route,
        description: 'Daycare route, Berry Fields & Snorlax bridge',
        notableItems: ['Poké Flute Event', 'TM86 Grass Knot', 'Miracle Seed', 'Sprinklotad'],
        features: ['Pokémon Day Care', 'Berry Fields', 'Battle Chateau'],
      ),
      LocationPin(
        id: 'connecting_cave',
        name: 'Connecting Cave (Zubat\'s Roost)',
        pokeApiKeys: ['connecting-cave', 'kalos-connecting-cave'],
        position: Point2D(0.22, 0.58),
        type: LocationPinType.cave,
        description: 'Tunnel linking Central & Coastal Kalos',
        notableItems: ['TM40 Aerial Ace', 'TM21 Frustration'],
        features: ['Scientist Healer', 'Axew & Zubat habitat'],
      ),
      LocationPin(
        id: 'r8',
        name: 'Route 8 (Muraille Coast)',
        pokeApiKeys: ['kalos-route-8', 'route-8'],
        position: Point2D(0.22, 0.66),
        type: LocationPinType.route,
        description: 'Coastal cliffs overlooking the ocean',
        notableItems: ['Leaf Stone', 'HP Up', 'Pearl', 'Miltank Milk'],
        features: ['Sky Trainers', 'Coasting Ledges'],
      ),
      LocationPin(
        id: 'ambrette',
        name: 'Ambrette Town',
        pokeApiKeys: ['kalos-ambrette-town', 'ambrette-town'],
        position: Point2D(0.22, 0.75),
        type: LocationPinType.city,
        description: 'Fossil Research Lab seaside town',
        notableItems: ['Jaw Fossil', 'Sail Fossil', 'Rocky Helmet', 'TM94 Rock Smash'],
        features: ['Ambrette Fossil Lab', 'Aquarium'],
      ),
      LocationPin(
        id: 'r9',
        name: 'Route 9 & Glittering Cave',
        pokeApiKeys: ['kalos-route-9', 'glittering-cave'],
        position: Point2D(0.12, 0.75),
        type: LocationPinType.cave,
        description: 'Rhyhorn riding trail & Team Flare fossil cave',
        notableItems: ['TM65 Shadow Claw', 'Hard Stone', 'Thick Club', 'Kangaskhanite'],
        features: ['Rhyhorn Riding Track', '3D Tunnel Maze', 'Fossil Revival'],
      ),
      LocationPin(
        id: 'r10',
        name: 'Route 10 (Menhir Trail)',
        pokeApiKeys: ['kalos-route-10', 'route-10'],
        position: Point2D(0.18, 0.67),
        type: LocationPinType.route,
        description: 'Ancient megalithic standing stones path',
        notableItems: ['TM73 Thunder Wave', 'Mind Plate', 'Iapapa Berry'],
        features: ['Ancient Menhir Ruins', 'Eevee & Hawlucha habitat'],
      ),
      LocationPin(
        id: 'cyllage',
        name: 'Cyllage City',
        pokeApiKeys: ['kalos-cyllage-city', 'cyllage-city'],
        position: Point2D(0.14, 0.60),
        type: LocationPinType.city,
        description: 'Seaside cliff city & Rock Gym',
        notableItems: ['Cliff Badge', 'TM39 Rock Tomb', 'Bicycle', 'HM04 Strength'],
        features: ['Cyllage Rock Gym (Grant)', 'Bicycle Shop', 'Hotel Cyllage'],
      ),
      LocationPin(
        id: 'r11',
        name: 'Route 11 & Reflection Cave',
        pokeApiKeys: ['kalos-route-11', 'reflection-cave'],
        position: Point2D(0.14, 0.45),
        type: LocationPinType.cave,
        description: 'Mirror-walled crystal cave',
        notableItems: ['TM70 Flash', 'TM74 Gyro Ball', 'Black Belt', 'Earth Plate'],
        features: ['Mirror Wall Puzzles', 'Carbink & Sableye habitat'],
      ),
      LocationPin(
        id: 'geosenge',
        name: 'Geosenge Town',
        pokeApiKeys: ['kalos-geosenge-town', 'geosenge-town'],
        position: Point2D(0.08, 0.45),
        type: LocationPinType.city,
        description: 'Town of mysterious ancient monoliths & Ultimate Weapon',
        notableItems: ['Timer Ball', 'Rare Candy', 'Soft Sand'],
        features: ['Ultimate Weapon Crater', 'Team Flare Secret HQ'],
      ),
      LocationPin(
        id: 'shalour',
        name: 'Shalour City',
        pokeApiKeys: ['kalos-shalour-city', 'shalour-city', 'tower-of-mastery'],
        position: Point2D(0.18, 0.35),
        type: LocationPinType.city,
        description: 'Tower of Mastery & Fighting Gym',
        notableItems: ['Rumble Badge', 'TM98 Power-Up Punch', 'Mega Ring', 'Lucarionite'],
        features: ['Shalour Fighting Gym (Korrina)', 'Tower of Mastery', 'Mega Evolution Guru'],
      ),
      LocationPin(
        id: 'r12',
        name: 'Route 12 & Azure Bay',
        pokeApiKeys: ['kalos-route-12', 'azure-bay', 'sea-spirits-den'],
        position: Point2D(0.32, 0.25),
        type: LocationPinType.route,
        description: 'Skiddo farm route & tropical Azure Bay islands',
        notableItems: ['HM03 Surf', 'Lapras Gift', 'Ampharosite', 'Splash Plate'],
        features: ['Skiddo Riding Ranch', 'Sea Spirit\'s Den (Legendary Birds)'],
      ),
      LocationPin(
        id: 'coumarine',
        name: 'Coumarine City',
        pokeApiKeys: ['kalos-coumarine-city', 'coumarine-city'],
        position: Point2D(0.42, 0.25),
        type: LocationPinType.city,
        description: 'Split coastal harbor city & Grass Gym',
        notableItems: ['Plant Badge', 'TM86 Grass Knot', 'HM02 Fly', 'Good Rod'],
        features: ['Coumarine Grass Gym (Ramos)', 'Monorail Station', 'Incense Shop'],
      ),
      LocationPin(
        id: 'r13',
        name: 'Route 13 & Kalos Power Plant',
        pokeApiKeys: ['kalos-route-13', 'kalos-power-plant'],
        position: Point2D(0.46, 0.35),
        type: LocationPinType.landmark,
        description: 'Windy badlands desert & Power Plant',
        notableItems: ['Power Plant Pass', 'TM57 Charge Beam', 'Smooth Rock', 'Sun Stone'],
        features: ['Kalos Power Plant', 'Rail Grinding Trails', 'Gible habitat'],
      ),
      LocationPin(
        id: 'r14',
        name: 'Route 14 (Laverre Nature Trail)',
        pokeApiKeys: ['kalos-route-14', 'route-14'],
        position: Point2D(0.50, 0.32),
        type: LocationPinType.route,
        description: 'Swampy marsh trail filled with Goomy & Bellsprout',
        notableItems: ['TM06 Toxic', 'Cleanse Tag', 'Big Mushroom', 'Damp Rock'],
        features: ['Ghost House', 'Swamp Puddles', 'Wetland Trainers'],
      ),
      LocationPin(
        id: 'laverre',
        name: 'Laverre City',
        pokeApiKeys: ['kalos-laverre-city', 'laverre-city'],
        position: Point2D(0.50, 0.20),
        type: LocationPinType.city,
        description: 'Fairy Gym built inside an ancient giant tree',
        notableItems: ['Fairy Badge', 'TM99 Dazzling Gleam', 'Gengarite', 'Super Rod'],
        features: ['Laverre Fairy Gym (Valerie)', 'Poké Ball Factory', 'Treehouse Center'],
      ),
      LocationPin(
        id: 'r15',
        name: 'Route 15 (Brun Way)',
        pokeApiKeys: ['kalos-route-15', 'route-15'],
        position: Point2D(0.59, 0.225),
        type: LocationPinType.route,
        description: 'Autumn fallen leaf path leading to Dendemille',
        notableItems: ['TM97 Dark Pulse', 'Leapa Berry', 'PP Up', 'Macho Brace'],
        features: ['Fallen Leaf Piles', 'Lost Hotel entrance'],
      ),
      LocationPin(
        id: 'dendemille',
        name: 'Dendemille Town & Frost Cavern',
        pokeApiKeys: ['kalos-dendemille-town', 'dendemille-town', 'frost-cavern'],
        position: Point2D(0.68, 0.25),
        type: LocationPinType.city,
        description: 'Windmill mountain town & icy Frost Cavern',
        notableItems: ['TM71 Stone Edge', 'Abomasite', 'Never-Melt Ice', 'Icy Rock'],
        features: ['Move Reminder / Deleter', 'Windmills', 'Cryogonal & Mamoswine habitat'],
      ),
      LocationPin(
        id: 'r16',
        name: 'Route 16 (Melancolie Way)',
        pokeApiKeys: ['kalos-route-16', 'lost-hotel'],
        position: Point2D(0.65, 0.45),
        type: LocationPinType.route,
        description: 'Autumn leaves, fishing ruins & Lost Hotel',
        notableItems: ['TM66 Payback', 'Super Rod', 'Dread Plate', 'Fist Plate'],
        features: ['Lost Hotel (Rotom)', 'Folklorist Anglers'],
      ),
      LocationPin(
        id: 'r17',
        name: 'Route 17 (Mamoswine Trail)',
        pokeApiKeys: ['kalos-route-17', 'route-17'],
        position: Point2D(0.75, 0.315),
        type: LocationPinType.route,
        description: 'Heavy snowdrift trail traversed on Mamoswine',
        notableItems: ['TM84 Poison Jab', 'Icicle Plate', 'Calcium', 'Never-Melt Ice'],
        features: ['Mamoswine Riding Track', 'Deep Snowdrifts'],
      ),
      LocationPin(
        id: 'anistar',
        name: 'Anistar City',
        pokeApiKeys: ['kalos-anistar-city', 'anistar-city'],
        position: Point2D(0.82, 0.38),
        type: LocationPinType.city,
        description: 'Psychic Gym & cosmic crystal Sundial',
        notableItems: ['Psychic Badge', 'TM04 Calm Mind', 'TM35 Flamethrower', 'Escape Rope'],
        features: ['Anistar Psychic Gym (Olympia)', 'Cosmic Sundial', 'Mega Stone Time Sync'],
      ),
      LocationPin(
        id: 'r18',
        name: 'Route 18 & Terminus Cave',
        pokeApiKeys: ['kalos-route-18', 'terminus-cave'],
        position: Point2D(0.88, 0.50),
        type: LocationPinType.cave,
        description: 'Mining cart route & Zygarde Terminus Cave',
        notableItems: ['TM26 Earthquake', 'TM31 Brick Break', 'Dragon Scale', 'Griseous Orb'],
        features: ['Terminus Cave (Zygarde 50%)', 'Mine Cart Tracks'],
      ),
      LocationPin(
        id: 'couriway',
        name: 'Couriway Town',
        pokeApiKeys: ['kalos-couriway-town', 'couriway-town'],
        position: Point2D(0.92, 0.60),
        type: LocationPinType.city,
        description: 'Scenic waterfall town with train station',
        notableItems: ['TM89 U-turn', 'Miracle Seed', 'Prism Scale', 'Ether'],
        features: ['Couriway Waterfalls', 'Train Station'],
      ),
      LocationPin(
        id: 'r19',
        name: 'Route 19 (Grande Vallée)',
        pokeApiKeys: ['kalos-route-19', 'route-19'],
        position: Point2D(0.85, 0.65),
        type: LocationPinType.route,
        description: 'Deep valley suspension bridges route',
        notableItems: ['TM36 Sludge Bomb', 'Yache Berry', 'Max Revive', 'PP Up'],
        features: ['Suspension Rope Bridges', 'Swamp & River'],
      ),
      LocationPin(
        id: 'snowbelle',
        name: 'Snowbelle City',
        pokeApiKeys: ['kalos-snowbelle-city', 'snowbelle-city'],
        position: Point2D(0.78, 0.70),
        type: LocationPinType.city,
        description: 'Ice Gym & wintry pine metropolis',
        notableItems: ['Iceberg Badge', 'TM13 Ice Beam', 'Move Tutor Ultimate Moves'],
        features: ['Snowbelle Ice Gym (Wulfric)', 'Ultimate Move Tutors'],
      ),
      LocationPin(
        id: 'r20',
        name: 'Route 20 & Pokémon Village',
        pokeApiKeys: ['kalos-route-20', 'pokemon-village', 'unknown-dungeon'],
        position: Point2D(0.78, 0.85),
        type: LocationPinType.landmark,
        description: 'Winding Woods & Mewtwo Unknown Dungeon',
        notableItems: ['Mewtwonite X/Y', 'TM53 Energy Ball', 'Kasib Berry', 'Meadow Plate'],
        features: ['Pokémon Sanctuary Village', 'Unknown Dungeon (Mewtwo)'],
      ),
      LocationPin(
        id: 'r21',
        name: 'Route 21 (Dernière Way)',
        pokeApiKeys: ['kalos-route-21', 'route-21'],
        position: Point2D(0.70, 0.70),
        type: LocationPinType.route,
        description: 'River valley leading into Victory Road',
        notableItems: ['TM22 Solar Beam', 'Insect Plate', 'Figy Berry', 'Repeat Ball'],
        features: ['Strength Boulder Puzzles', 'Dratini fishing spot'],
      ),
      LocationPin(
        id: 'r22',
        name: 'Route 22 (Détournière Way)',
        pokeApiKeys: ['kalos-route-22', 'route-22'],
        position: Point2D(0.65, 0.65),
        type: LocationPinType.route,
        description: 'Shortcut connecting Santalune & Victory Road',
        notableItems: ['TM47 Low Sweep', 'Elixir', 'Super Potion'],
        features: ['Chamber of Empty Void'],
      ),
      LocationPin(
        id: 'kalos_league',
        name: 'Victory Road & Kalos League',
        pokeApiKeys: ['kalos-victory-road', 'kalos-pokemon-league', 'pokemon-league'],
        position: Point2D(0.55, 0.70),
        type: LocationPinType.league,
        description: 'Grand Champion Castle & Elite Four Chambers',
        notableItems: ['TM02 Dragon Claw', 'TM93 Wild Charge', 'Dragon Fang', 'PP Max'],
        features: ['Elite Four Chambers (Siebold, Wikstrom, Drasna, Malva)', 'Champion Diantha Throne'],
      ),
    ],
  );

  // Fallbacks for other 9 regions with rich pin arrays & official style connections
  static const _kantoData = RegionMapData(
    id: 'kanto',
    name: 'Kanto',
    gameTitle: 'Red / Blue / Yellow / FireRed / LeafGreen / Let\'s Go',
    themeColor: Color(0xFFE53935),
    canvasBackgroundColor: Color(0xFF0D1B2A),
    landColor: Color(0xFF285933),
    seaColor: Color(0xFF1B5583),
    connections: [
      RegionRouteConnection(start: Point2D(0.20, 0.85), end: Point2D(0.20, 0.68)),
      RegionRouteConnection(start: Point2D(0.20, 0.68), end: Point2D(0.20, 0.44)),
      RegionRouteConnection(start: Point2D(0.20, 0.44), end: Point2D(0.68, 0.44)),
      RegionRouteConnection(start: Point2D(0.68, 0.44), end: Point2D(0.68, 0.64)),
      RegionRouteConnection(start: Point2D(0.68, 0.64), end: Point2D(0.42, 0.64)),
      RegionRouteConnection(start: Point2D(0.68, 0.64), end: Point2D(0.86, 0.64)),
      RegionRouteConnection(start: Point2D(0.68, 0.64), end: Point2D(0.68, 0.82)),
      RegionRouteConnection(start: Point2D(0.86, 0.64), end: Point2D(0.68, 0.88)),
      RegionRouteConnection(start: Point2D(0.42, 0.64), end: Point2D(0.68, 0.88)),
      RegionRouteConnection(start: Point2D(0.68, 0.88), end: Point2D(0.20, 0.94), isWater: true),
      RegionRouteConnection(start: Point2D(0.20, 0.94), end: Point2D(0.20, 0.85), isWater: true),
      RegionRouteConnection(start: Point2D(0.20, 0.68), end: Point2D(0.10, 0.32)),
    ],
    pins: [
      LocationPin(id: 'pallet', name: 'Pallet Town', pokeApiKeys: ['kanto-pallet-town', 'pallet-town'], position: Point2D(0.20, 0.85), type: LocationPinType.city, description: 'Home town of the protagonist', notableItems: ['Town Map', 'Oak\'s Parcel']),
      LocationPin(id: 'r1', name: 'Route 1', pokeApiKeys: ['kanto-route-1', 'route-1'], position: Point2D(0.20, 0.77), type: LocationPinType.route, description: 'Grassy road linking Pallet and Viridian', notableItems: ['Potion']),
      LocationPin(id: 'viridian', name: 'Viridian City', pokeApiKeys: ['kanto-viridian-city', 'viridian-city'], position: Point2D(0.20, 0.68), type: LocationPinType.city, description: 'The City of Evergreen Greenery', notableItems: ['Earth Badge', 'TM26 Earthquake']),
      LocationPin(id: 'viridian_forest', name: 'Viridian Forest', pokeApiKeys: ['kanto-viridian-forest', 'viridian-forest'], position: Point2D(0.20, 0.56), type: LocationPinType.cave, description: 'Dense forest filled with Bug Pokémon', notableItems: ['Antidote', 'Poke Ball', 'Leaf Stone']),
      LocationPin(id: 'pewter', name: 'Pewter City', pokeApiKeys: ['kanto-pewter-city', 'pewter-city'], position: Point2D(0.20, 0.44), type: LocationPinType.city, description: 'A Stone Gray City', notableItems: ['Boulder Badge', 'TM34 Bide', 'Old Amber']),
      LocationPin(id: 'mt_moon', name: 'Mt. Moon (Route 3/4)', pokeApiKeys: ['kanto-mt-moon', 'mt-moon', 'kanto-route-3', 'kanto-route-4'], position: Point2D(0.44, 0.44), type: LocationPinType.cave, description: 'Mountain known for Moon Stones and Clefairy', notableItems: ['Helix Fossil', 'Dome Fossil', 'Moon Stone', 'TM12 Water Gun']),
      LocationPin(id: 'cerulean', name: 'Cerulean City & Cape', pokeApiKeys: ['kanto-cerulean-city', 'cerulean-city', 'kanto-route-24', 'kanto-route-25'], position: Point2D(0.68, 0.44), type: LocationPinType.city, description: 'A Mysterious, Blue Aura Surrounds It & Bill\'s Cottage', notableItems: ['Cascade Badge', 'TM11 Bubble Beam', 'SS Ticket', 'Nugget']),
      LocationPin(id: 'saffron', name: 'Saffron City', pokeApiKeys: ['kanto-saffron-city', 'saffron-city', 'silph-co'], position: Point2D(0.68, 0.64), type: LocationPinType.city, description: 'Shining, Golden Land of Commerce & Silph Co', notableItems: ['Marsh Badge', 'TM29 Psychic', 'Master Ball', 'Silph Scope']),
      LocationPin(id: 'celadon', name: 'Celadon City', pokeApiKeys: ['kanto-celadon-city', 'celadon-city', 'kanto-route-7'], position: Point2D(0.42, 0.64), type: LocationPinType.city, description: 'The City of Rainbow Dreams & Department Store', notableItems: ['Rainbow Badge', 'TM21 Mega Drain', 'Tea', 'Coin Case', 'Silph Scope']),
      LocationPin(id: 'lavender', name: 'Lavender Town & Tower', pokeApiKeys: ['kanto-lavender-town', 'lavender-town', 'pokemon-tower'], position: Point2D(0.86, 0.64), type: LocationPinType.city, description: 'The Noble Purple Town & Pokémon Tower', notableItems: ['Poke Flute', 'Cleanse Tag', 'Spell Tag']),
      LocationPin(id: 'vermilion', name: 'Vermilion City & S.S. Anne', pokeApiKeys: ['kanto-vermilion-city', 'vermilion-city', 'kanto-route-6', 'kanto-route-11'], position: Point2D(0.68, 0.82), type: LocationPinType.city, description: 'The Port of Exquisite Sunsets', notableItems: ['Thunder Badge', 'TM24 Thunderbolt', 'HM01 Cut', 'Bike Voucher']),
      LocationPin(id: 'fuchsia', name: 'Fuchsia City & Safari Zone', pokeApiKeys: ['kanto-fuchsia-city', 'fuchsia-city', 'kanto-safari-zone'], position: Point2D(0.68, 0.88), type: LocationPinType.city, description: 'Behold! It\'s Passion Pink! & Safari Zone', notableItems: ['Soul Badge', 'TM06 Toxic', 'HM03 Surf', 'HM04 Strength', 'Gold Teeth']),
      LocationPin(id: 'seafoam', name: 'Seafoam Islands', pokeApiKeys: ['kanto-seafoam-islands', 'seafoam-islands'], position: Point2D(0.44, 0.94), type: LocationPinType.cave, description: 'Twin icy islands home to Articuno', notableItems: ['Articuno', 'Big Pearl', 'Ice Stone']),
      LocationPin(id: 'cinnabar', name: 'Cinnabar Island', pokeApiKeys: ['kanto-cinnabar-island', 'cinnabar-island', 'pokemon-mansion'], position: Point2D(0.20, 0.94), type: LocationPinType.city, description: 'The Fiery Town & Pokémon Mansion', notableItems: ['Volcano Badge', 'TM38 Fire Blast', 'Secret Key', 'Fossil Revival Lab']),
      LocationPin(id: 'victory_road', name: 'Victory Road & Indigo Plateau', pokeApiKeys: ['kanto-victory-road-1', 'kanto-victory-road-2', 'victory-road', 'indigo-plateau'], position: Point2D(0.10, 0.32), type: LocationPinType.league, description: 'Final trial for aspiring Champions & Elite Four', notableItems: ['TM05 Mega Kick', 'Max Revive', 'PP Max', 'Champion Hall']),
    ],
  );

  static const _johtoData = RegionMapData(
    id: 'johto',
    name: 'Johto',
    gameTitle: 'Gold / Silver / Crystal / HeartGold / SoulSilver',
    themeColor: Color(0xFFFFB300),
    canvasBackgroundColor: Color(0xFF141724),
    landColor: Color(0xFF2E5E35),
    seaColor: Color(0xFF1B5583),
    connections: [
      RegionRouteConnection(start: Point2D(0.88, 0.72), end: Point2D(0.68, 0.72)),
      RegionRouteConnection(start: Point2D(0.68, 0.72), end: Point2D(0.48, 0.52)),
      RegionRouteConnection(start: Point2D(0.48, 0.52), end: Point2D(0.48, 0.78)),
      RegionRouteConnection(start: Point2D(0.48, 0.78), end: Point2D(0.28, 0.78)),
      RegionRouteConnection(start: Point2D(0.28, 0.78), end: Point2D(0.28, 0.52)),
      RegionRouteConnection(start: Point2D(0.28, 0.52), end: Point2D(0.48, 0.32)),
      RegionRouteConnection(start: Point2D(0.48, 0.32), end: Point2D(0.28, 0.32)),
      RegionRouteConnection(start: Point2D(0.28, 0.32), end: Point2D(0.12, 0.55), isWater: true),
      RegionRouteConnection(start: Point2D(0.48, 0.32), end: Point2D(0.68, 0.32)),
      RegionRouteConnection(start: Point2D(0.68, 0.32), end: Point2D(0.68, 0.18)),
      RegionRouteConnection(start: Point2D(0.68, 0.32), end: Point2D(0.88, 0.32)),
      RegionRouteConnection(start: Point2D(0.88, 0.32), end: Point2D(0.88, 0.72)),
    ],
    pins: [
      LocationPin(id: 'new_bark', name: 'New Bark Town', pokeApiKeys: ['johto-new-bark-town', 'new-bark-town'], position: Point2D(0.88, 0.72), type: LocationPinType.city, description: 'Winds of a New Beginning', notableItems: ['Johto Starter', 'Pokedex']),
      LocationPin(id: 'cherrygrove', name: 'Cherrygrove City (R29/30)', pokeApiKeys: ['johto-cherrygrove-city', 'cherrygrove-city', 'johto-route-29', 'johto-route-30'], position: Point2D(0.68, 0.72), type: LocationPinType.city, description: 'The City of Fragrant Flowers', notableItems: ['Map Card', 'Mystery Egg', 'Exp. Share']),
      LocationPin(id: 'violet', name: 'Violet City & Sprout Tower', pokeApiKeys: ['johto-violet-city', 'violet-city', 'sprout-tower', 'johto-route-31'], position: Point2D(0.48, 0.52), type: LocationPinType.city, description: 'The City of Nostalgic Scenery', notableItems: ['Zephyr Badge', 'TM70 Flash', 'TM51 Roost', 'Togepi Egg']),
      LocationPin(id: 'azalea', name: 'Azalea Town & Ilex Forest', pokeApiKeys: ['johto-azalea-town', 'azalea-town', 'johto-ilex-forest', 'ilex-forest', 'slowpoke-well'], position: Point2D(0.38, 0.78), type: LocationPinType.city, description: 'Living in Harmony & Slowpoke Well', notableItems: ['Hive Badge', 'TM89 U-turn', 'HM01 Cut', 'Lure Ball', 'Fast Ball']),
      LocationPin(id: 'goldenrod', name: 'Goldenrod City', pokeApiKeys: ['johto-goldenrod-city', 'goldenrod-city', 'radio-tower', 'johto-route-34', 'johto-route-35'], position: Point2D(0.28, 0.52), type: LocationPinType.city, description: 'A Sprawling Metropolis & Radio Tower', notableItems: ['Plain Badge', 'TM45 Attract', 'Bicycle', 'SquirtBottle', 'Coin Case']),
      LocationPin(id: 'ecruteak', name: 'Ecruteak City & Towers', pokeApiKeys: ['johto-ecruteak-city', 'ecruteak-city', 'burned-tower', 'bell-tower', 'johto-route-36', 'johto-route-37'], position: Point2D(0.48, 0.32), type: LocationPinType.city, description: 'City Where Past Meets Present & Ho-Oh/Suicune', notableItems: ['Fog Badge', 'TM30 Shadow Ball', 'HM03 Surf', 'Dowsing Machine', 'Rainbow Wing']),
      LocationPin(id: 'olivine', name: 'Olivine City & Lighthouse', pokeApiKeys: ['johto-olivine-city', 'olivine-city', 'glitter-lighthouse', 'johto-route-38', 'johto-route-39'], position: Point2D(0.28, 0.32), type: LocationPinType.city, description: 'The Port of Sea Breezes & Ampharos Lighthouse', notableItems: ['Mineral Badge', 'TM23 Iron Tail', 'Good Rod', 'SecretPotion']),
      LocationPin(id: 'cianwood', name: 'Cianwood City & Whirl Islands', pokeApiKeys: ['johto-cianwood-city', 'cianwood-city', 'whirl-islands', 'johto-route-40', 'johto-route-41'], position: Point2D(0.08, 0.65), type: LocationPinType.city, description: 'Port Surrounded by Rough Seas & Lugia', notableItems: ['Storm Badge', 'TM01 Focus Punch', 'HM02 Fly', 'SecretPotion', 'Silver Wing']),
      LocationPin(id: 'mahogany', name: 'Mahogany Town & Lake of Rage', pokeApiKeys: ['johto-mahogany-town', 'mahogany-town', 'lake-of-rage', 'johto-route-42', 'johto-route-43'], position: Point2D(0.68, 0.32), type: LocationPinType.city, description: 'Home of Ninja Clan & Red Gyarados', notableItems: ['Glacier Badge', 'TM07 Hail', 'HM05 Whirlpool', 'Red Scale', 'Exp. Share']),
      LocationPin(id: 'blackthorn', name: 'Blackthorn City & Dragon\'s Den', pokeApiKeys: ['johto-blackthorn-city', 'blackthorn-city', 'dragons-den', 'ice-path', 'johto-route-44', 'johto-route-45'], position: Point2D(0.88, 0.32), type: LocationPinType.city, description: 'Quiet Mountain Retreat & Dragon\'s Den', notableItems: ['Rising Badge', 'TM59 Dragon Pulse', 'Dragon Fang', 'HM07 Waterfall', 'Draken Plate']),
    ],
  );

  static const _hoennData = RegionMapData(
    id: 'hoenn',
    name: 'Hoenn',
    gameTitle: 'Ruby / Sapphire / Emerald / Omega Ruby / Alpha Sapphire',
    themeColor: Color(0xFF00E676),
    canvasBackgroundColor: Color(0xFF0A192F),
    landColor: Color(0xFF286938),
    seaColor: Color(0xFF1B5583),
    connections: [
      RegionRouteConnection(start: Point2D(0.15, 0.80), end: Point2D(0.15, 0.60)),
      RegionRouteConnection(start: Point2D(0.15, 0.60), end: Point2D(0.15, 0.40)),
      RegionRouteConnection(start: Point2D(0.15, 0.40), end: Point2D(0.15, 0.20)),
      RegionRouteConnection(start: Point2D(0.15, 0.80), end: Point2D(0.28, 0.90), isWater: true),
      RegionRouteConnection(start: Point2D(0.28, 0.90), end: Point2D(0.40, 0.78), isWater: true),
      RegionRouteConnection(start: Point2D(0.40, 0.78), end: Point2D(0.40, 0.48)),
      RegionRouteConnection(start: Point2D(0.40, 0.48), end: Point2D(0.28, 0.48)),
      RegionRouteConnection(start: Point2D(0.40, 0.48), end: Point2D(0.40, 0.24)),
      RegionRouteConnection(start: Point2D(0.40, 0.48), end: Point2D(0.58, 0.22)),
      RegionRouteConnection(start: Point2D(0.58, 0.22), end: Point2D(0.72, 0.34)),
      RegionRouteConnection(start: Point2D(0.72, 0.34), end: Point2D(0.86, 0.34), isWater: true),
      RegionRouteConnection(start: Point2D(0.86, 0.34), end: Point2D(0.80, 0.54), isWater: true),
      RegionRouteConnection(start: Point2D(0.86, 0.34), end: Point2D(0.92, 0.62), isWater: true),
    ],
    pins: [
      LocationPin(id: 'littleroot', name: 'Littleroot Town', pokeApiKeys: ['hoenn-littleroot-town', 'littleroot-town', 'hoenn-route-101'], position: Point2D(0.15, 0.80), type: LocationPinType.city, description: 'Town that can\'t be shaded any hue', notableItems: ['Hoenn Starter', 'Pokedex', 'Running Shoes']),
      LocationPin(id: 'petalburg', name: 'Petalburg City & Woods', pokeApiKeys: ['hoenn-petalburg-city', 'petalburg-city', 'petalburg-woods', 'hoenn-route-102', 'hoenn-route-104'], position: Point2D(0.15, 0.40), type: LocationPinType.city, description: 'Where people mingle with nature & Norman Gym', notableItems: ['Balance Badge', 'TM42 Facade', 'HM03 Surf', 'Miracle Seed']),
      LocationPin(id: 'rustboro', name: 'Rustboro City', pokeApiKeys: ['hoenn-rustboro-city', 'rustboro-city', 'hoenn-route-115'], position: Point2D(0.15, 0.20), type: LocationPinType.city, description: 'City expanding technological bounds', notableItems: ['Stone Badge', 'TM39 Rock Tomb', 'HM01 Cut', 'PokeNav', 'Exp. Share']),
      LocationPin(id: 'dewford', name: 'Dewford Town & Granite Cave', pokeApiKeys: ['hoenn-dewford-town', 'granite-cave', 'hoenn-route-105', 'hoenn-route-106', 'hoenn-route-107', 'hoenn-route-108'], position: Point2D(0.28, 0.90), type: LocationPinType.city, description: 'Tiny island & Steven\'s Granite Cave', notableItems: ['Knuckle Badge', 'TM08 Bulk Up', 'HM05 Flash', 'Silk Scarf']),
      LocationPin(id: 'slateport', name: 'Slateport City', pokeApiKeys: ['hoenn-slateport-city', 'slateport-city', 'hoenn-route-109'], position: Point2D(0.40, 0.78), type: LocationPinType.city, description: 'Where people and Pokémon cross paths', notableItems: ['Deep Sea Tooth/Scale', 'Powder Jar', 'Soot Sack', 'TM46 Thief']),
      LocationPin(id: 'mauville', name: 'Mauville City', pokeApiKeys: ['hoenn-mauville-city', 'mauville-city', 'hoenn-route-110', 'hoenn-route-117', 'hoenn-route-118'], position: Point2D(0.40, 0.48), type: LocationPinType.city, description: 'The bright city of high energy & Electric Gym', notableItems: ['Dynamo Badge', 'TM34 Shock Wave', 'HM06 Rock Smash', 'Mach/Acro Bike']),
      LocationPin(id: 'lavaridge', name: 'Lavaridge Town & Mt. Chimney', pokeApiKeys: ['hoenn-lavaridge-town', 'lavaridge-town', 'mt-chimney', 'fiery-path', 'hoenn-route-111', 'hoenn-route-112'], position: Point2D(0.40, 0.24), type: LocationPinType.city, description: 'Hot Springs, Cable Car & Volcano', notableItems: ['Heat Badge', 'TM50 Overheat', 'Go-Goggles', 'Meteorite', 'Wynaut Egg']),
      LocationPin(id: 'fortree', name: 'Fortree City', pokeApiKeys: ['hoenn-fortree-city', 'fortree-city', 'hoenn-route-119', 'hoenn-route-120'], position: Point2D(0.58, 0.22), type: LocationPinType.city, description: 'The treetop city that loves nature & Flying Gym', notableItems: ['Feather Badge', 'TM40 Aerial Ace', 'Devon Scope']),
      LocationPin(id: 'lilycove', name: 'Lilycove City & Mt. Pyre', pokeApiKeys: ['hoenn-lilycove-city', 'mt-pyre', 'hoenn-route-121', 'hoenn-route-122', 'hoenn-route-123'], position: Point2D(0.72, 0.34), type: LocationPinType.city, description: 'Harbor city, Dept Store & Mt. Pyre', notableItems: ['Master Ball', 'TM44 Rest', 'Red Orb', 'Blue Orb']),
      LocationPin(id: 'mossdeep', name: 'Mossdeep City & Shoal Cave', pokeApiKeys: ['hoenn-mossdeep-city', 'mossdeep-city', 'shoal-cave', 'hoenn-route-124', 'hoenn-route-125'], position: Point2D(0.86, 0.34), type: LocationPinType.city, description: 'Space Center island & Psychic Gym', notableItems: ['Mind Badge', 'TM04 Calm Mind', 'HM08 Dive', 'King\'s Rock', 'Sun Stone']),
      LocationPin(id: 'sootopolis', name: 'Sootopolis City & Cave of Origin', pokeApiKeys: ['hoenn-sootopolis-city', 'cave-of-origin', 'hoenn-route-126', 'hoenn-route-127'], position: Point2D(0.80, 0.54), type: LocationPinType.city, description: 'Crater city & Kyogre/Groudon/Rayquaza site', notableItems: ['Rain Badge', 'TM03 Water Pulse', 'HM07 Waterfall']),
      LocationPin(id: 'ever_grande', name: 'Ever Grande City & League', pokeApiKeys: ['hoenn-ever-grande-city', 'hoenn-victory-road', 'ever-grande-city', 'hoenn-route-128'], position: Point2D(0.92, 0.62), type: LocationPinType.league, description: 'Flowers, Victory Road & Hoenn League', notableItems: ['TM29 Psychic', 'TM35 Flamethrower', 'TM13 Ice Beam', 'Champion Trophy']),
    ],
  );

  static const _sinnohData = RegionMapData(
    id: 'sinnoh',
    name: 'Sinnoh',
    gameTitle: 'Diamond / Pearl / Platinum / Brilliant Diamond / Shining Pearl',
    themeColor: Color(0xFF29B6F6),
    canvasBackgroundColor: Color(0xFF0F1A2A),
    landColor: Color(0xFF275438),
    seaColor: Color(0xFF1B5583),
    connections: [
      RegionRouteConnection(start: Point2D(0.15, 0.88), end: Point2D(0.28, 0.88)),
      RegionRouteConnection(start: Point2D(0.28, 0.88), end: Point2D(0.28, 0.65)),
      RegionRouteConnection(start: Point2D(0.28, 0.65), end: Point2D(0.10, 0.65)),
      RegionRouteConnection(start: Point2D(0.28, 0.65), end: Point2D(0.48, 0.65)),
      RegionRouteConnection(start: Point2D(0.28, 0.65), end: Point2D(0.28, 0.42)),
      RegionRouteConnection(start: Point2D(0.28, 0.42), end: Point2D(0.40, 0.26)),
      RegionRouteConnection(start: Point2D(0.40, 0.26), end: Point2D(0.50, 0.45)),
      RegionRouteConnection(start: Point2D(0.48, 0.65), end: Point2D(0.56, 0.56)),
      RegionRouteConnection(start: Point2D(0.56, 0.56), end: Point2D(0.56, 0.78)),
      RegionRouteConnection(start: Point2D(0.56, 0.78), end: Point2D(0.78, 0.78)),
      RegionRouteConnection(start: Point2D(0.78, 0.78), end: Point2D(0.78, 0.42)),
      RegionRouteConnection(start: Point2D(0.78, 0.42), end: Point2D(0.68, 0.48)),
      RegionRouteConnection(start: Point2D(0.68, 0.48), end: Point2D(0.58, 0.34)),
      RegionRouteConnection(start: Point2D(0.50, 0.45), end: Point2D(0.55, 0.12)),
      RegionRouteConnection(start: Point2D(0.78, 0.42), end: Point2D(0.92, 0.50)),
      RegionRouteConnection(start: Point2D(0.92, 0.50), end: Point2D(0.92, 0.22), isWater: true),
    ],
    pins: [
      LocationPin(id: 'twinleaf', name: 'Twinleaf Town', pokeApiKeys: ['twinleaf-town', 'sinnoh-route-201'], position: Point2D(0.15, 0.88), type: LocationPinType.city, description: 'Fresh and Green Town', notableItems: ['Sinnoh Starter', 'Pokedex']),
      LocationPin(id: 'sandgem', name: 'Sandgem Town & Lake Verity', pokeApiKeys: ['sandgem-town', 'lake-verity', 'sinnoh-route-202'], position: Point2D(0.28, 0.88), type: LocationPinType.city, description: 'Rowan Lab & Mesprit Lake', notableItems: ['Pokedex', 'National Dex', 'Mesprit Site']),
      LocationPin(id: 'jubilife', name: 'Jubilife City', pokeApiKeys: ['jubilife-city', 'sinnoh-route-203', 'sinnoh-route-218'], position: Point2D(0.28, 0.65), type: LocationPinType.city, description: 'City of Joyful Life & GTS', notableItems: ['Poketch', 'Old Rod', 'Town Map']),
      LocationPin(id: 'canalave', name: 'Canalave City & Iron Island', pokeApiKeys: ['canalave-city', 'iron-island'], position: Point2D(0.10, 0.65), type: LocationPinType.city, description: 'Canal harbor city & Mine island', notableItems: ['Mine Badge', 'TM91 Flash Cannon', 'HM04 Strength', 'Riolu Egg']),
      LocationPin(id: 'oreburgh', name: 'Oreburgh City & Gate', pokeApiKeys: ['oreburgh-city', 'oreburgh-mine', 'oreburgh-gate'], position: Point2D(0.48, 0.65), type: LocationPinType.city, description: 'Mining City & Coal Mine', notableItems: ['Coal Badge', 'TM76 Stealth Rock', 'HM06 Rock Smash', 'Fossil Revival']),
      LocationPin(id: 'floaroma', name: 'Floaroma Town & Windworks', pokeApiKeys: ['floaroma-town', 'valley-windworks', 'fuego-ironworks', 'sinnoh-route-204', 'sinnoh-route-205'], position: Point2D(0.28, 0.42), type: LocationPinType.city, description: 'Vibrant Flower Town & Windworks', notableItems: ['Sprayduck', 'Works Key', 'Fire Stone', 'TM24 Thunderbolt']),
      LocationPin(id: 'eterna', name: 'Eterna City & Forest', pokeApiKeys: ['eterna-city', 'eterna-forest', 'old-chateau', 'sinnoh-route-206'], position: Point2D(0.40, 0.26), type: LocationPinType.city, description: 'Ancient Statues & Bug Gym', notableItems: ['Forest Badge', 'TM86 Grass Knot', 'HM01 Cut', 'Explorer Kit', 'Rotom Key']),
      LocationPin(id: 'hearthome', name: 'Hearthome City & Amity', pokeApiKeys: ['hearthome-city', 'trophy-garden', 'sinnoh-route-207', 'sinnoh-route-208'], position: Point2D(0.56, 0.56), type: LocationPinType.city, description: 'Contest Hall & Ghost Gym', notableItems: ['Relic Badge', 'TM65 Shadow Claw', 'HM03 Surf', 'Poffin Case']),
      LocationPin(id: 'pastoria', name: 'Pastoria City & Great Marsh', pokeApiKeys: ['pastoria-city', 'great-marsh', 'sinnoh-route-212'], position: Point2D(0.56, 0.78), type: LocationPinType.city, description: 'Great Marsh Safari Preserve & Water Gym', notableItems: ['Fen Badge', 'TM55 Brine', 'HM05 Defog']),
      LocationPin(id: 'veilstone', name: 'Veilstone City', pokeApiKeys: ['veilstone-city', 'lake-valor', 'sinnoh-route-213', 'sinnoh-route-214', 'sinnoh-route-215'], position: Point2D(0.78, 0.42), type: LocationPinType.city, description: 'Dept Store, Game Corner & Fighting Gym', notableItems: ['Cobble Badge', 'TM60 Drain Punch', 'TM63 Embargo', 'Master Ball']),
      LocationPin(id: 'solaceon', name: 'Solaceon Town & Ruins', pokeApiKeys: ['solaceon-town', 'solaceon-ruins', 'sinnoh-route-209', 'sinnoh-route-210'], position: Point2D(0.68, 0.48), type: LocationPinType.city, description: 'Daycare town & Unown ruins', notableItems: ['Daycare', 'Seal Case', 'HM05 Defog']),
      LocationPin(id: 'celestic', name: 'Celestic Town', pokeApiKeys: ['celestic-town', 'sinnoh-route-211'], position: Point2D(0.58, 0.34), type: LocationPinType.city, description: 'Ancient town preserving Sinnoh myths', notableItems: ['HM03 Surf', 'Celestic Cave Mural', 'Black Glasses']),
      LocationPin(id: 'snowpoint', name: 'Snowpoint City & Temple', pokeApiKeys: ['snowpoint-city', 'snowpoint-temple', 'lake-acuity', 'sinnoh-route-216', 'sinnoh-route-217'], position: Point2D(0.55, 0.12), type: LocationPinType.city, description: 'Snow city & Regigigas Temple', notableItems: ['Icicle Badge', 'TM72 Avalanche', 'HM08 Rock Climb', 'Regigigas Site']),
      LocationPin(id: 'sunyshore', name: 'Sunyshore City', pokeApiKeys: ['sunyshore-city', 'sinnoh-route-222'], position: Point2D(0.92, 0.50), type: LocationPinType.city, description: 'Solar Power City & Electric Gym', notableItems: ['Beacon Badge', 'TM57 Charge Beam', 'HM07 Waterfall']),
      LocationPin(id: 'sinnoh_league', name: 'Victory Road & Pokémon League', pokeApiKeys: ['sinnoh-victory-road', 'sinnoh-pokemon-league', 'pokemon-league', 'sinnoh-route-223'], position: Point2D(0.92, 0.22), type: LocationPinType.league, description: 'Sinnoh Pokémon League Headquarters', notableItems: ['TM26 Earthquake', 'TM71 Stone Edge', 'Champion Trophy']),
    ],
  );

  static const _unovaData = RegionMapData(
    id: 'unova',
    name: 'Unova',
    gameTitle: 'Black / White / Black 2 / White 2',
    themeColor: Color(0xFFAB47BC),
    canvasBackgroundColor: Color(0xFF1B0E2A),
    landColor: Color(0xFF381E47),
    seaColor: Color(0xFF1D3557),
    connections: [
      RegionRouteConnection(start: Point2D(0.70, 0.88), end: Point2D(0.70, 0.75)),
      RegionRouteConnection(start: Point2D(0.70, 0.75), end: Point2D(0.70, 0.62)),
      RegionRouteConnection(start: Point2D(0.70, 0.62), end: Point2D(0.52, 0.68)),
      RegionRouteConnection(start: Point2D(0.52, 0.68), end: Point2D(0.38, 0.80)),
      RegionRouteConnection(start: Point2D(0.38, 0.80), end: Point2D(0.38, 0.52)),
      RegionRouteConnection(start: Point2D(0.38, 0.52), end: Point2D(0.22, 0.52)),
      RegionRouteConnection(start: Point2D(0.22, 0.52), end: Point2D(0.22, 0.32)),
      RegionRouteConnection(start: Point2D(0.22, 0.32), end: Point2D(0.40, 0.22)),
      RegionRouteConnection(start: Point2D(0.40, 0.22), end: Point2D(0.68, 0.22)),
    ],
    pins: [
      LocationPin(id: 'nuvema', name: 'Nuvema Town', pokeApiKeys: ['unova-nuvema-town', 'nuvema-town', 'unova-route-1'], position: Point2D(0.70, 0.88), type: LocationPinType.city, description: 'Peaceful rural starting town', notableItems: ['Unova Starter', 'Pokedex']),
      LocationPin(id: 'accumula', name: 'Accumula Town', pokeApiKeys: ['unova-accumula-town', 'accumula-town', 'unova-route-2'], position: Point2D(0.70, 0.75), type: LocationPinType.city, description: 'Fast-paced hill town & Team Plasma speech', notableItems: ['Running Shoes', 'Poke Ball']),
      LocationPin(id: 'striaton', name: 'Striaton City', pokeApiKeys: ['unova-striaton-city', 'striaton-city', 'unova-route-3'], position: Point2D(0.70, 0.62), type: LocationPinType.city, description: 'Home of the Triple Gym & Cilan/Chili/Cress', notableItems: ['Trio Badge', 'TM83 Work Up', 'Elemental Monkey Gift']),
      LocationPin(id: 'nacrene', name: 'Nacrene City & Pinwheel', pokeApiKeys: ['unova-nacrene-city', 'nacrene-city', 'pinwheel-forest'], position: Point2D(0.52, 0.68), type: LocationPinType.city, description: 'Artistic warehouse city & Normal Gym', notableItems: ['Basic Badge', 'TM67 Retaliate', 'Plume Fossil', 'Cover Fossil']),
      LocationPin(id: 'castelia', name: 'Castelia City', pokeApiKeys: ['unova-castelia-city', 'castelia-city'], position: Point2D(0.38, 0.80), type: LocationPinType.city, description: 'Skyscrapers harbor metropolis & Bug Gym', notableItems: ['Insect Badge', 'TM76 Struggle Bug', 'Eviolite', 'Casteliacone']),
      LocationPin(id: 'nimbasa', name: 'Nimbasa City & Desert', pokeApiKeys: ['unova-nimbasa-city', 'nimbasa-city', 'desert-resort', 'relic-castle', 'unova-route-4', 'unova-route-5'], position: Point2D(0.38, 0.52), type: LocationPinType.city, description: 'Amusement park, Electric Gym & Desert Resort', notableItems: ['Bolt Badge', 'TM24 Thunderbolt', 'Bicycle', 'HM02 Fly']),
      LocationPin(id: 'driftveil', name: 'Driftveil City', pokeApiKeys: ['unova-driftveil-city', 'driftveil-city', 'unova-route-6'], position: Point2D(0.22, 0.52), type: LocationPinType.city, description: 'Port city of trade & Ground Gym', notableItems: ['Quake Badge', 'TM78 Bulldoze', 'Expert Belt', 'Water Stone']),
      LocationPin(id: 'mistralton', name: 'Mistralton City & Chargestone', pokeApiKeys: ['unova-mistralton-city', 'mistralton-city', 'chargestone-cave', 'unova-route-7'], position: Point2D(0.22, 0.32), type: LocationPinType.city, description: 'Cargo airport hub & Flying Gym', notableItems: ['Jet Badge', 'TM62 Acrobatics', 'HM06 Rock Smash', 'Lucky Egg']),
      LocationPin(id: 'icirrus', name: 'Icirrus City & Dragonspiral', pokeApiKeys: ['unova-icirrus-city', 'icirrus-city', 'dragonspiral-tower', 'twist-mountain', 'unova-route-8'], position: Point2D(0.40, 0.22), type: LocationPinType.city, description: 'Wetlands city, Ice Gym & Reshiram/Zekrom tower', notableItems: ['Freeze Badge', 'TM79 Frost Breath', 'Light/Dark Stone']),
      LocationPin(id: 'opelucid', name: 'Opelucid City & League', pokeApiKeys: ['unova-opelucid-city', 'opelucid-city', 'unova-victory-road', 'pokemon-league', 'unova-route-9'], position: Point2D(0.68, 0.22), type: LocationPinType.league, description: 'City of Dragon masters & Unova League', notableItems: ['Legend Badge', 'TM82 Dragon Tail', 'Champion Trophy']),
    ],
  );

  static const _alolaData = RegionMapData(
    id: 'alola',
    name: 'Alola',
    gameTitle: 'Sun / Moon / Ultra Sun / Ultra Moon',
    themeColor: Color(0xFFFF7043),
    canvasBackgroundColor: Color(0xFF0A2233),
    landColor: Color(0xFF1B4E38),
    seaColor: Color(0xFF1565C0),
    connections: [
      RegionRouteConnection(start: Point2D(0.22, 0.35), end: Point2D(0.48, 0.35), isWater: true),
      RegionRouteConnection(start: Point2D(0.48, 0.35), end: Point2D(0.78, 0.35), isWater: true),
      RegionRouteConnection(start: Point2D(0.48, 0.35), end: Point2D(0.55, 0.72), isWater: true),
      RegionRouteConnection(start: Point2D(0.50, 0.50), end: Point2D(0.48, 0.35), isWater: true),
    ],
    pins: [
      LocationPin(id: 'hauoli', name: 'Hau\'oli City & Route 1', pokeApiKeys: ['alola-hauoli-city', 'hauoli-city', 'alola-route-1'], position: Point2D(0.20, 0.42), type: LocationPinType.city, description: 'Melemele Island port city & Kukui Lab', notableItems: ['Z-Ring', 'Normalium Z', 'Exp. Share']),
      LocationPin(id: 'iki_town', name: 'Iki Town & Ruins of Conflict', pokeApiKeys: ['alola-iki-town', 'iki-town'], position: Point2D(0.22, 0.25), type: LocationPinType.city, description: 'Tapu Koko plaza & Melemele Grand Trial', notableItems: ['Melemele Kahuna Stamp', 'Fightinium Z']),
      LocationPin(id: 'heahea', name: 'Heahea City & Akala Routes', pokeApiKeys: ['alola-heahea-city', 'heahea-city', 'alola-route-4', 'alola-route-5'], position: Point2D(0.48, 0.30), type: LocationPinType.city, description: 'Akala Island entry port & Game Freak Office', notableItems: ['Waterium Z', 'Firium Z', 'Grassium Z']),
      LocationPin(id: 'konikoni', name: 'Konikoni City (Akala)', pokeApiKeys: ['alola-konikoni-city', 'konikoni-city'], position: Point2D(0.48, 0.48), type: LocationPinType.city, description: 'Traditional market city & Olivia Grand Trial', notableItems: ['Rockium Z', 'Eviolite', 'Thunder Stone']),
      LocationPin(id: 'malie', name: 'Malie City & Ula\'ula Routes', pokeApiKeys: ['alola-malie-city', 'malie-city', 'alola-route-10', 'alola-route-11'], position: Point2D(0.78, 0.28), type: LocationPinType.city, description: 'Ula\'ula Island Johto gardens & Malie Library', notableItems: ['Electrium Z', 'Ghostium Z', 'Darkinium Z']),
      LocationPin(id: 'po_town', name: 'Po Town (Ula\'ula)', pokeApiKeys: ['alola-po-town', 'po-town'], position: Point2D(0.85, 0.18), type: LocationPinType.city, description: 'Team Skull stronghold & Guzma Mansion', notableItems: ['Buginium Z', 'Iceium Z']),
      LocationPin(id: 'seafolk', name: 'Seafolk Village (Poni Island)', pokeApiKeys: ['alola-seafolk-village', 'seafolk-village', 'vast-poni-canyon'], position: Point2D(0.55, 0.72), type: LocationPinType.city, description: 'Houseboat village & Poni Grand Trial', notableItems: ['Dragonium Z', 'Groundium Z', 'Fairium Z']),
      LocationPin(id: 'aether_paradise', name: 'Aether Paradise', pokeApiKeys: ['alola-aether-paradise', 'aether-paradise'], position: Point2D(0.50, 0.50), type: LocationPinType.landmark, description: 'Artificial floating conservation island & Lusamine', notableItems: ['Master Ball', 'Type: Null', 'Silvally Memory Disc']),
    ],
  );

  static const _galarData = RegionMapData(
    id: 'galar',
    name: 'Galar',
    gameTitle: 'Sword / Shield',
    themeColor: Color(0xFF7E57C2),
    canvasBackgroundColor: Color(0xFF100B22),
    landColor: Color(0xFF2C224D),
    seaColor: Color(0xFF1A2A4A),
    connections: [
      RegionRouteConnection(start: Point2D(0.50, 0.90), end: Point2D(0.50, 0.78)),
      RegionRouteConnection(start: Point2D(0.50, 0.78), end: Point2D(0.50, 0.58)),
      RegionRouteConnection(start: Point2D(0.50, 0.58), end: Point2D(0.30, 0.58)),
      RegionRouteConnection(start: Point2D(0.50, 0.58), end: Point2D(0.70, 0.58)),
      RegionRouteConnection(start: Point2D(0.50, 0.58), end: Point2D(0.50, 0.42)),
      RegionRouteConnection(start: Point2D(0.50, 0.42), end: Point2D(0.30, 0.35)),
      RegionRouteConnection(start: Point2D(0.50, 0.42), end: Point2D(0.70, 0.35)),
      RegionRouteConnection(start: Point2D(0.50, 0.42), end: Point2D(0.50, 0.16)),
    ],
    pins: [
      LocationPin(id: 'postwick', name: 'Postwick & Route 1', pokeApiKeys: ['galar-postwick', 'postwick', 'galar-route-1'], position: Point2D(0.50, 0.90), type: LocationPinType.city, description: 'Quiet countryside starting village', notableItems: ['Galar Starter', 'Dynamax Band']),
      LocationPin(id: 'wedgehurst', name: 'Wedgehurst & Route 2', pokeApiKeys: ['galar-wedgehurst', 'wedgehurst', 'galar-route-2'], position: Point2D(0.50, 0.78), type: LocationPinType.city, description: 'Research laboratory hub', notableItems: ['Pokedex', 'Wishing Star']),
      LocationPin(id: 'wild_area', name: 'Wild Area', pokeApiKeys: ['galar-wild-area', 'wild-area'], position: Point2D(0.50, 0.68), type: LocationPinType.landmark, description: 'Vast open wilderness & Max Raid Dens', notableItems: ['Watts', 'TRs', 'Camping Set']),
      LocationPin(id: 'motostoke', name: 'Motostoke & Route 3', pokeApiKeys: ['galar-motostoke', 'motostoke', 'galar-route-3'], position: Point2D(0.50, 0.58), type: LocationPinType.city, description: 'Industrial steam metropolis & Fire Gym', notableItems: ['Fire Badge', 'TM38 Will-O-Wisp']),
      LocationPin(id: 'turffield', name: 'Turffield & Route 4/5', pokeApiKeys: ['galar-turffield', 'turffield', 'galar-route-4', 'galar-route-5'], position: Point2D(0.30, 0.58), type: LocationPinType.city, description: 'Agricultural town & Grass Gym', notableItems: ['Grass Badge', 'TM10 Magical Leaf']),
      LocationPin(id: 'hulbury', name: 'Hulbury & Galar Mine', pokeApiKeys: ['galar-hulbury', 'hulbury', 'galar-mine'], position: Point2D(0.70, 0.58), type: LocationPinType.city, description: 'Seafood port & Water Gym', notableItems: ['Water Badge', 'TM36 Whirlpool']),
      LocationPin(id: 'hammerlocke', name: 'Hammerlocke & Route 6/7/8', pokeApiKeys: ['galar-hammerlocke', 'hammerlocke', 'galar-route-6', 'galar-route-7', 'galar-route-8'], position: Point2D(0.50, 0.42), type: LocationPinType.city, description: 'Historic castle city & Dragon Gym', notableItems: ['Dragon Badge', 'Dragon Claw']),
      LocationPin(id: 'wyndon', name: 'Wyndon & Route 10', pokeApiKeys: ['galar-wyndon', 'wyndon', 'galar-route-10'], position: Point2D(0.50, 0.16), type: LocationPinType.league, description: 'Grand Champion Stadium', notableItems: ['Master Ball', 'Champion Trophy']),
    ],
  );

  static const _hisuiData = RegionMapData(
    id: 'hisui',
    name: 'Hisui',
    gameTitle: 'Legends: Arceus',
    themeColor: Color(0xFF26A69A),
    canvasBackgroundColor: Color(0xFF0B1F1D),
    landColor: Color(0xFF1E4D47),
    seaColor: Color(0xFF154347),
    connections: [
      RegionRouteConnection(start: Point2D(0.20, 0.80), end: Point2D(0.35, 0.65)),
      RegionRouteConnection(start: Point2D(0.35, 0.65), end: Point2D(0.50, 0.48)),
      RegionRouteConnection(start: Point2D(0.50, 0.48), end: Point2D(0.68, 0.65)),
      RegionRouteConnection(start: Point2D(0.50, 0.48), end: Point2D(0.78, 0.35)),
      RegionRouteConnection(start: Point2D(0.50, 0.48), end: Point2D(0.35, 0.22)),
    ],
    pins: [
      LocationPin(id: 'jubilife_village', name: 'Jubilife Village', pokeApiKeys: ['hisui-jubilife-village', 'jubilife-village'], position: Point2D(0.20, 0.80), type: LocationPinType.city, description: 'Galaxy Expedition Team base camp', notableItems: ['Survey Corps Arc Phone', 'Crafting Kit']),
      LocationPin(id: 'obsidian_fieldlands', name: 'Obsidian Fieldlands', pokeApiKeys: ['hisui-obsidian-fieldlands', 'obsidian-fieldlands'], position: Point2D(0.35, 0.65), type: LocationPinType.landmark, description: 'Grandtree Arena & Kleavor', notableItems: ['Feather Ball Recipe', 'Oran Berry']),
      LocationPin(id: 'crimson_mirelands', name: 'Crimson Mirelands', pokeApiKeys: ['hisui-crimson-mirelands', 'crimson-mirelands'], position: Point2D(0.68, 0.65), type: LocationPinType.landmark, description: 'Brava Arena & Lilligant', notableItems: ['Heavy Ball Recipe', 'Sticky Glob']),
      LocationPin(id: 'cobalt_coastlands', name: 'Cobalt Coastlands', pokeApiKeys: ['hisui-cobalt-coastlands', 'cobalt-coastlands'], position: Point2D(0.78, 0.35), type: LocationPinType.landmark, description: 'Molten Arena & Arcanine', notableItems: ['Basculegion Mount', 'Jet Ball Recipe']),
      LocationPin(id: 'coronet_highlands', name: 'Coronet Highlands', pokeApiKeys: ['hisui-coronet-highlands', 'coronet-highlands'], position: Point2D(0.50, 0.48), type: LocationPinType.cave, description: 'Moonview Arena & Electrode', notableItems: ['Sneasler Mount', 'Origin Ore']),
      LocationPin(id: 'alabaster_icelands', name: 'Alabaster Icelands', pokeApiKeys: ['hisui-alabaster-icelands', 'alabaster-icelands'], position: Point2D(0.35, 0.22), type: LocationPinType.landmark, description: 'Icepeak Arena & Avalugg', notableItems: ['Braviary Mount', 'Origin Ball']),
    ],
  );

  static const _paldeaData = RegionMapData(
    id: 'paldea',
    name: 'Paldea',
    gameTitle: 'Scarlet / Violet',
    themeColor: Color(0xFFFF5722),
    canvasBackgroundColor: Color(0xFF24120A),
    landColor: Color(0xFF4A2B1D),
    seaColor: Color(0xFF1E3557),
    connections: [
      RegionRouteConnection(start: Point2D(0.50, 0.88), end: Point2D(0.50, 0.62)),
      RegionRouteConnection(start: Point2D(0.50, 0.62), end: Point2D(0.32, 0.68)),
      RegionRouteConnection(start: Point2D(0.50, 0.62), end: Point2D(0.68, 0.68)),
      RegionRouteConnection(start: Point2D(0.68, 0.68), end: Point2D(0.82, 0.52)),
      RegionRouteConnection(start: Point2D(0.32, 0.68), end: Point2D(0.22, 0.48)),
      RegionRouteConnection(start: Point2D(0.22, 0.48), end: Point2D(0.35, 0.35)),
      RegionRouteConnection(start: Point2D(0.35, 0.35), end: Point2D(0.50, 0.22)),
    ],
    pins: [
      LocationPin(id: 'mesagoza', name: 'Mesagoza', pokeApiKeys: ['paldea-mesagoza', 'mesagoza'], position: Point2D(0.50, 0.62), type: LocationPinType.city, description: 'Central university metropolis', notableItems: ['Naranja/Uva Academy Badge', 'TM Machine']),
      LocationPin(id: 'cabo_poco', name: 'Cabo Poco & Poco Path', pokeApiKeys: ['paldea-cabo-poco', 'cabo-poco', 'poco-path'], position: Point2D(0.50, 0.88), type: LocationPinType.city, description: 'Hometown overlooking southern sea', notableItems: ['Paldea Starter', 'Koraidon/Miraidon Ride']),
      LocationPin(id: 'cortondo', name: 'Cortondo', pokeApiKeys: ['paldea-cortondo', 'cortondo'], position: Point2D(0.32, 0.68), type: LocationPinType.city, description: 'Olive oil town & Bug Gym', notableItems: ['Bug Badge', 'TM015 Pounce']),
      LocationPin(id: 'artazon', name: 'Artazon', pokeApiKeys: ['paldea-artazon', 'artazon'], position: Point2D(0.68, 0.68), type: LocationPinType.city, description: 'Town of sculptures & Grass Gym', notableItems: ['Grass Badge', 'TM020 Trailblaze']),
      LocationPin(id: 'levincia', name: 'Levincia', pokeApiKeys: ['paldea-levincia', 'levincia'], position: Point2D(0.82, 0.52), type: LocationPinType.city, description: 'High-tech coastal city & Electric Gym', notableItems: ['Electric Badge', 'TM048 Volt Switch']),
      LocationPin(id: 'cascarafa', name: 'Cascarafa', pokeApiKeys: ['paldea-cascarafa', 'cascarafa', 'asado-desert'], position: Point2D(0.22, 0.48), type: LocationPinType.city, description: 'Oasis city & Water Gym', notableItems: ['Water Badge', 'TM022 Chilling Water']),
      LocationPin(id: 'medali', name: 'Medali', pokeApiKeys: ['paldea-medali', 'medali'], position: Point2D(0.35, 0.35), type: LocationPinType.city, description: 'Famous dining city & Normal Gym', notableItems: ['Normal Badge', 'TM025 Facade']),
      LocationPin(id: 'montenevera', name: 'Montenevera', pokeApiKeys: ['paldea-montenevera', 'montenevera', 'glaseado-mountain'], position: Point2D(0.50, 0.22), type: LocationPinType.city, description: 'Mountain concert stage city & Ghost Gym', notableItems: ['Ghost Badge', 'TM114 Shadow Ball']),
      LocationPin(id: 'area_zero', name: 'Area Zero (Great Crater)', pokeApiKeys: ['paldea-area-zero', 'area-zero', 'great-crater-of-paldea'], position: Point2D(0.50, 0.45), type: LocationPinType.landmark, description: 'Mysterious central crater & Paradox Pokémon', notableItems: ['Master Ball', 'Herba Mystica', 'Paradox encounters']),
    ],
  );
}
