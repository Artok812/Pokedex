import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

/// Region model for the high-resolution labeled region maps viewer.
class RegionMapEntry {
  final String id;
  final String name;
  final String generation;
  final String games;
  final Color themeColor;
  final String description;
  final String professor;
  final String league;
  final String starters;
  final String assetPath;
  final String fallbackUrl;
  final double imageAspectRatio;
  final bool hasBakedLabels;
  final List<RegionLandmark> landmarks;

  const RegionMapEntry({
    required this.id,
    required this.name,
    required this.generation,
    required this.games,
    required this.themeColor,
    required this.description,
    required this.professor,
    required this.league,
    required this.starters,
    required this.assetPath,
    required this.fallbackUrl,
    required this.imageAspectRatio,
    this.hasBakedLabels = false,
    required this.landmarks,
  });
}

/// Detailed location, route, or landmark entry with navigational guides.
class RegionLandmark {
  final String name;
  final String? shortLabel;
  final String? code; // Matches map visual legend (e.g., 'P', 'L', '12', 'Route 205')
  final String type; // City, Town, Route, Island, Facility, Landmark, Cave, League
  final String description;
  final String? howToAccess; // Practical directions on how to reach this place
  final String? gymBadge;
  final String? notableEncounters; // Wild or legendary Pokémon found here
  final double? mapX; // Normalized horizontal position (0.0 .. 1.0) on map asset
  final double? mapY; // Normalized vertical position (0.0 .. 1.0) on map asset

  const RegionLandmark({
    required this.name,
    this.shortLabel,
    this.code,
    required this.type,
    required this.description,
    this.howToAccess,
    this.gymBadge,
    this.notableEncounters,
    this.mapX,
    this.mapY,
  });
}

/// A dedicated screen for viewing super high-resolution, labeled Pokémon region maps.
///
/// Features:
/// 1. Comprehensive, authentic labeled maps for all 10 major Pokémon regions (Kanto through Paldea + Hisui).
/// 2. Clear route numbers and specific landmark identifiers (Fullmoon Island, Fuego Ironworks, etc.).
/// 3. Offline-first: loads local bundled high-res assets with automatic CDN fallback.
/// 4. Smooth pinch-to-zoom (0.7x to 8.0x), double-tap zoom, and panning.
/// 5. Interactive Location & Landmark Explorer with search bar, category filters, access guides, and encounters.
/// 6. Fullscreen viewing mode with floating zoom controls.
class MapsScreen extends StatefulWidget {
  final String? initialRegionId;

  const MapsScreen({super.key, this.initialRegionId});

  @override
  State<MapsScreen> createState() => _MapsScreenState();
}

class _MapsScreenState extends State<MapsScreen> {
  late int _selectedRegionIndex;
  late final TransformationController _transformationController;
  TapDownDetails? _doubleTapDetails;
  bool _isFullscreen = false;
  int _labelMode = 0; // 0 = All Labels, 1 = Towns & Landmarks, 2 = Clean Map
  RegionLandmark? _selectedLandmark;
  final GlobalKey _viewportKey = GlobalKey();
  Size _renderedMapSize = Size.zero;

  static const Map<String, String> _fandomHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
    'Referer': 'https://pokemon.fandom.com/',
  };

  static const List<RegionMapEntry> _regions = [
    // ----------------------------------------------------
    // 1. KANTO
    // ----------------------------------------------------
    RegionMapEntry(
      id: 'kanto',
      name: 'Kanto',
      generation: 'Gen I • III • VII',
      games: 'Red / Blue / Yellow • FireRed / LeafGreen • Let\'s Go',
      themeColor: Color(0xFFEF5350),
      description:
          'The birthplace of Pokémon journeys. Features 8 classic gyms, all routes 1 through 25, and the iconic Indigo Plateau.',
      professor: 'Prof. Oak',
      league: 'Indigo Plateau',
      starters: 'Bulbasaur, Charmander, Squirtle (or Pikachu / Eevee)',
      assetPath: 'assets/images/maps/kanto.jpg',
      fallbackUrl:
          'https://static.wikia.nocookie.net/pokemon/images/8/85/Kanto_Let%27s_Go%2C_Pikachu%21_and_Let%27s_Go%2C_Eevee%21.png/revision/latest',
      imageAspectRatio: 900.0 / 883.0,
      hasBakedLabels: true,
      landmarks: [
        RegionLandmark(
          name: 'Pallet Town',
          type: 'Town',
          description: 'A tranquil rural hamlet and home of Professor Oak\'s Research Laboratory and Red\'s house.',
          howToAccess: 'Starting town on the southern coast; connects north to Viridian City via Route 1.',
          notableEncounters: 'Bulbasaur, Charmander, Squirtle (Prof. Oak\'s Lab)',
        ),
        RegionLandmark(
          name: 'Viridian City',
          type: 'City',
          description: 'A vibrant crossroad city hosting the final gym and the Pokémon Trainer School.',
          howToAccess: 'North of Pallet Town via Route 1; connects to Route 22 (west) and Route 2 (north).',
          gymBadge: 'Earth Badge (Ground-type • Leader Giovanni)',
          notableEncounters: 'Nidoran♂, Nidoran♀, Mankey (Route 22)',
        ),
        RegionLandmark(
          name: 'Pewter City',
          type: 'City',
          description: 'A rugged city carved into stone cliffs, famous for the Pewter Museum of Science and Brock\'s Gym.',
          howToAccess: 'North from Viridian City through the Viridian Forest along Route 2.',
          gymBadge: 'Boulder Badge (Rock-type • Leader Brock)',
          notableEncounters: 'Old Amber / Aerodactyl fossil from museum',
        ),
        RegionLandmark(
          name: 'Cerulean City',
          type: 'City',
          description: 'A floral seaside city surrounded by waterways. Gateway to the northern cape and Sea Cottage.',
          howToAccess: 'East from Pewter City via Route 3 and Mt. Moon on Route 4.',
          gymBadge: 'Cascade Badge (Water-type • Leader Misty)',
          notableEncounters: 'Mewtwo (Cerulean Cave post-game), Abra (Route 24/25)',
        ),
        RegionLandmark(
          name: 'Vermilion City',
          type: 'City',
          description: 'A bustling southern ocean port famous for the luxury ocean liner S.S. Anne and Pokémon Fan Club.',
          howToAccess: 'South from Cerulean City through the Underground Path along Route 5 and Route 6.',
          gymBadge: 'Thunder Badge (Electric-type • Leader Lt. Surge)',
          notableEncounters: 'Squirtle (Officer Jenny gift), Diglett, Dugtrio (Diglett\'s Cave)',
        ),
        RegionLandmark(
          name: 'Lavender Town',
          type: 'Town',
          description: 'A quiet, spiritual town housing the historic Pokémon Tower resting grounds and Kanto Radio Tower.',
          howToAccess: 'East of Cerulean City through Route 9 and the dark Rock Tunnel on Route 10.',
          notableEncounters: 'Gastly, Haunter, Cubone, Marowak (Pokémon Tower with Silph Scope)',
        ),
        RegionLandmark(
          name: 'Celadon City',
          type: 'City',
          description: 'The premier metropolis of Kanto with the giant Department Store, Game Corner, and Rocket Hideout.',
          howToAccess: 'West of Lavender Town along Route 8, or east of Cycling Road (Route 16).',
          gymBadge: 'Rainbow Badge (Grass-type • Leader Erika)',
          notableEncounters: 'Eevee (Celadon Mansion rooftop), Porygon, Dratini (Game Corner)',
        ),
        RegionLandmark(
          name: 'Saffron City',
          type: 'City',
          description: 'The golden central heart of Kanto. Encircled by checkpoints; home of Silph Co. and the Fighting Dojo.',
          howToAccess: 'Central hub accessible from Routes 5, 6, 7, and 8 after giving tea to the guards.',
          gymBadge: 'Marsh Badge (Psychic-type • Leader Sabrina)',
          notableEncounters: 'Hitmonlee or Hitmonchan (Fighting Dojo), Lapras (Silph Co. gift)',
        ),
        RegionLandmark(
          name: 'Fuchsia City',
          type: 'City',
          description: 'A southern coastal city famous for the Safari Zone and Warden Slowpoke\'s sanctuary.',
          howToAccess: 'South along the seaside Silence Bridge (Routes 12-15) or down Cycling Road (Routes 16-18).',
          gymBadge: 'Soul Badge (Poison-type • Leader Koga / Janine)',
          notableEncounters: 'Chansey, Kangaskhan, Scyther, Pinsir, Tauros, Dratini (Safari Zone)',
        ),
        RegionLandmark(
          name: 'Cinnabar Island',
          type: 'City',
          description: 'A volcanic island in the southwestern sea hosting the Pokémon Mansion ruins and Fossil Lab.',
          howToAccess: 'Surf south from Pallet Town along Route 21, or west from Fuchsia through Routes 19 and 20.',
          gymBadge: 'Volcano Badge (Fire-type • Leader Blaine)',
          notableEncounters: 'Omanyte / Kabuto fossil revival, Magmar, Koffing (Pokémon Mansion)',
        ),
        RegionLandmark(
          name: 'Indigo Plateau',
          type: 'League',
          description: 'The grand summit fortress hosting the Pokémon League Elite Four and the Champion.',
          howToAccess: 'West from Viridian City along Route 22, through Route 23 checkpoints and Victory Road.',
          notableEncounters: 'Lorelei, Bruno, Agatha, Lance, and Blue / Champion',
        ),
        RegionLandmark(
          name: 'Viridian Forest',
          type: 'Landmark',
          description: 'A dark, maze-like woodland rich with bug catchers and electric sparks.',
          howToAccess: 'Located along Route 2 between Viridian City and Pewter City.',
          notableEncounters: 'Pikachu (rare 5% wild encounter), Caterpie, Weedle',
        ),
        RegionLandmark(
          name: 'Mt. Moon',
          type: 'Cave',
          description: 'A mystical mountain cavern known for falling meteorites, Moon Stones, and Clefairy dances.',
          howToAccess: 'Between Pewter City and Cerulean City along Route 3 and Route 4.',
          notableEncounters: 'Clefairy, Zubat, Geodude, Paras, Moon Stone',
        ),
        RegionLandmark(
          name: 'Power Plant',
          type: 'Landmark',
          description: 'An abandoned electrical generation facility overrun by wild Electric Pokémon and Voltorb traps.',
          howToAccess: 'Surf down the river starting on Route 10 just north of the Rock Tunnel entrance.',
          notableEncounters: 'Zapdos (Legendary • Level 50), Electabuzz, Magneton, Voltorb',
        ),
        RegionLandmark(
          name: 'Seafoam Islands',
          type: 'Cave',
          description: 'A twin pair of freezing glacial island caverns featuring rapid water currents and boulder puzzles.',
          howToAccess: 'Located along sea Route 20 between Fuchsia City and Cinnabar Island.',
          notableEncounters: 'Articuno (Legendary • Level 50), Seel, Dewgong, Slowbro',
        ),
        RegionLandmark(
          name: 'Victory Road & Route 23',
          type: 'Cave',
          description: 'The final, grueling obstacle cave testing trainers who possess all eight Gym Badges.',
          howToAccess: 'North from Route 22 past the Badge Check gates leading to Indigo Plateau.',
          notableEncounters: 'Moltres (Legendary • Level 50 in Gen I/FRLG), Machoke, Onix',
        ),
      ],
    ),

    // ----------------------------------------------------
    // 2. JOHTO
    // ----------------------------------------------------
    RegionMapEntry(
      id: 'johto',
      name: 'Johto',
      generation: 'Gen II • IV',
      games: 'Gold / Silver / Crystal • HeartGold / SoulSilver',
      themeColor: Color(0xFFFFB300),
      description:
          'A culturally steeped region known for ancient pagodas, legendary towers, and historical ties to Kanto directly to its east.',
      professor: 'Prof. Elm',
      league: 'Indigo Plateau (Shared with Kanto)',
      starters: 'Chikorita, Cyndaquil, Totodile',
      assetPath: 'assets/images/maps/johto.webp',
      fallbackUrl:
          'https://static.wikia.nocookie.net/pokemon/images/f/fe/Johto_HGSS.png/revision/latest',
      imageAspectRatio: 1956.0 / 1316.0,
      landmarks: [
        RegionLandmark(
          name: 'New Bark Town',
          shortLabel: 'New Bark',
          type: 'Town',
          mapX: 0.895,
          mapY: 0.635,
          description: 'The town where the winds of a new beginning blow. Home of Prof. Elm\'s lab.',
          howToAccess: 'Southeastern edge of Johto; connects west to Route 29 and east to Route 27.',
          notableEncounters: 'Chikorita, Cyndaquil, Totodile (Starter gift)',
        ),
        RegionLandmark(
          name: 'Cherrygrove City',
          shortLabel: 'Cherrygrove',
          type: 'City',
          mapX: 0.585,
          mapY: 0.655,
          description: 'A welcoming seaside floral town where Guide Gent teaches newcomers.',
          howToAccess: 'West of New Bark Town along Route 29; connects north to Route 30.',
        ),
        RegionLandmark(
          name: 'Violet City',
          shortLabel: 'Violet City',
          type: 'City',
          mapX: 0.495,
          mapY: 0.455,
          description: 'An ancient city of old nostalgia featuring Sprout Tower and the Bellsprout monks.',
          howToAccess: 'North from Cherrygrove City through Route 30 and Route 31.',
          gymBadge: 'Zephyr Badge (Flying-type • Leader Falkner)',
          notableEncounters: 'Togepi (Mystery Egg from Elm\'s aide), Bellsprout',
        ),
        RegionLandmark(
          name: 'Azalea Town',
          shortLabel: 'Azalea',
          type: 'Town',
          mapX: 0.435,
          mapY: 0.785,
          description: 'A cozy artisan village famous for Kurt\'s Apricorn Poké Balls and the Slowpoke Well.',
          howToAccess: 'South of Violet City through Route 32 and Union Cave onto Route 33.',
          gymBadge: 'Hive Badge (Bug-type • Leader Bugsy)',
          notableEncounters: 'Slowpoke (Slowpoke Well), Kurt\'s handcrafted balls',
        ),
        RegionLandmark(
          name: 'Goldenrod City',
          shortLabel: 'Goldenrod',
          type: 'City',
          mapX: 0.37,
          mapY: 0.57,
          description: 'The bustling metropolis of Johto featuring the Magnet Train, Radio Tower, Department Store, and Game Corner.',
          howToAccess: 'North of Azalea Town through Ilex Forest and Route 34.',
          gymBadge: 'Plain Badge (Normal-type • Leader Whitney)',
          notableEncounters: 'Whitney\'s infamous Miltank, Eevee (Bill\'s gift)',
        ),
        RegionLandmark(
          name: 'Ecruteak City',
          shortLabel: 'Ecruteak',
          type: 'City',
          mapX: 0.405,
          mapY: 0.32,
          description: 'A historical sanctuary honoring ancient architecture, Kimono Girls, Bell Tower, and Burned Tower.',
          howToAccess: 'North of Goldenrod City through Route 35, National Park, and Routes 36-37.',
          gymBadge: 'Fog Badge (Ghost-type • Leader Morty)',
          notableEncounters: 'Ho-Oh (Bell Tower with Rainbow Wing), Legendary Beasts in Burned Tower',
        ),
        RegionLandmark(
          name: 'Olivine City',
          shortLabel: 'Olivine',
          type: 'City',
          mapX: 0.275,
          mapY: 0.47,
          description: 'A port city known for the Shining Lighthouse, Jasmine\'s sick Ampharos (Amphy), and the S.S. Aqua dock.',
          howToAccess: 'West of Ecruteak City through Route 38 and Route 39.',
          gymBadge: 'Mineral Badge (Steel-type • Leader Jasmine)',
          notableEncounters: 'Good Rod fisherman, Voltorb trade',
        ),
        RegionLandmark(
          name: 'Cianwood City',
          shortLabel: 'Cianwood',
          type: 'City',
          mapX: 0.08,
          mapY: 0.56,
          description: 'A remote island town situated on the western edge of the sea, famous for 500-year-old traditional pharmacy medicine.',
          howToAccess: 'Surf west from Olivine City across the open sea Routes 40 and 41.',
          gymBadge: 'Storm Badge (Fighting-type • Leader Chuck)',
          notableEncounters: 'SecretPotion (for Amphy), Lugia (Whirl Islands with Silver Wing)',
        ),
        RegionLandmark(
          name: 'Mahogany Town',
          shortLabel: 'Mahogany',
          type: 'Town',
          mapX: 0.55,
          mapY: 0.32,
          description: 'A secretive mountain settlement hiding a Team Rocket subterranean broadcast laboratory.',
          howToAccess: 'East of Ecruteak City along Route 42 through Mt. Mortar.',
          gymBadge: 'Glacier Badge (Ice-type • Leader Pryce)',
          notableEncounters: 'Red Gyarados (Shiny at Lake of Rage on Route 43)',
        ),
        RegionLandmark(
          name: 'Blackthorn City',
          shortLabel: 'Blackthorn',
          type: 'City',
          mapX: 0.685,
          mapY: 0.33,
          description: 'A high mountain sanctuary of Dragon Masters, nestled below the sacred Dragon\'s Den.',
          howToAccess: 'South of Lake of Rage through Ice Path on Route 44, or north via Route 45.',
          gymBadge: 'Rising Badge (Dragon-type • Leader Clair)',
          notableEncounters: 'Dratini (with ExtremeSpeed at Dragon\'s Den shrine)',
        ),
        RegionLandmark(
          name: 'Mt. Silver',
          shortLabel: 'Mt. Silver',
          type: 'Landmark',
          mapX: 0.90,
          mapY: 0.30,
          description: 'The towering, isolated mountain summit bordering Kanto and Johto where Champion Red waits.',
          howToAccess: 'West from the Pokémon League Reception Gate on Route 28 (unlocked after 16 badges).',
          notableEncounters: 'Pokemon Trainer Red (Ultimate Battle), Larvitar, Misdreavus',
        ),
        RegionLandmark(
          name: 'Indigo Plateau',
          shortLabel: 'Indigo Plateau',
          type: 'League',
          mapX: 0.92,
          mapY: 0.39,
          description: 'The Pokémon League HQ serving both Kanto and Johto trainers.',
          howToAccess: 'North of New Bark Town via Tohjo Falls, Route 27, Route 26, and Victory Road.',
        ),
        RegionLandmark(
          name: 'Lake of Rage',
          shortLabel: 'Lake of Rage',
          type: 'Landmark',
          mapX: 0.545,
          mapY: 0.16,
          description: 'A misty northern crater lake famed for the Red Shiny Gyarados.',
          howToAccess: 'North of Mahogany Town via Route 43.',
          notableEncounters: 'Guaranteed Shiny Gyarados, Magikarp',
        ),
        RegionLandmark(
          name: 'Whirl Islands',
          shortLabel: 'Whirl Islands',
          type: 'Cave',
          mapX: 0.23,
          mapY: 0.60,
          description: 'Four dangerous sea-whirlpool caverns hiding Lugia in the depths.',
          howToAccess: 'Between Olivine and Cianwood on Route 41 using HM Surf & Whirlpool.',
          notableEncounters: 'Lugia, Krabby, Seel, Horsea',
        ),
        RegionLandmark(
          name: 'National Park & Pokéathlon',
          shortLabel: 'National Park',
          type: 'Landmark',
          mapX: 0.375,
          mapY: 0.425,
          description: 'A scenic park hosting the Bug-Catching Contest alongside the Pokéathlon Dome.',
          howToAccess: 'North of Goldenrod City along Route 35.',
          notableEncounters: 'Scyther, Pinsir, Caterpie, Weedle (Bug-Catching Contest)',
        ),
        RegionLandmark(
          name: 'Ruins of Alph',
          shortLabel: 'Ruins of Alph',
          type: 'Cave',
          mapX: 0.46,
          mapY: 0.51,
          description: 'Ancient stone chambers housing tile puzzles and the 28 Unown forms.',
          howToAccess: 'Southwest of Violet City off Route 32 and Route 36.',
          notableEncounters: 'Unown (A–Z, !, ?), Smeargle, Natu',
        ),
        RegionLandmark(
          name: 'Ilex Forest',
          shortLabel: 'Ilex Forest',
          type: 'Landmark',
          mapX: 0.39,
          mapY: 0.75,
          description: 'A dense woodland protected by the Celebi shrine.',
          howToAccess: 'Between Azalea Town and Route 34.',
          notableEncounters: 'Oddish, Paras, Pineco (Headbutt), Celebi event',
        ),
        RegionLandmark(
          name: 'Johto Safari Zone',
          shortLabel: 'Safari Zone',
          type: 'Landmark',
          mapX: 0.08,
          mapY: 0.45,
          description: 'Customizable multi-biome reserve opened by Warden Baoba.',
          howToAccess: 'Northwest cliffside from Cianwood City through Routes 47 & 48.',
        ),
        RegionLandmark(
          name: 'Battle Frontier',
          shortLabel: 'Battle Frontier',
          type: 'Facility',
          mapX: 0.22,
          mapY: 0.41,
          description: 'Elite five-facility tournament complex northwest of Olivine City.',
          howToAccess: 'North from Olivine City past Route 40 gate.',
        ),
        RegionLandmark(name: 'Route 29', shortLabel: 'Rt 29', type: 'Route', mapX: 0.69, mapY: 0.655, description: 'Scenic beginner grass trail linking New Bark Town and Cherrygrove City.'),
        RegionLandmark(name: 'Route 30', shortLabel: 'Rt 30', type: 'Route', mapX: 0.56, mapY: 0.56, description: 'Forest route north from Cherrygrove past Mr. Pokémon\'s house.'),
        RegionLandmark(name: 'Route 31', shortLabel: 'Rt 31', type: 'Route', mapX: 0.54, mapY: 0.46, description: 'East-west trail connecting Route 30, Dark Cave, and Violet City.'),
        RegionLandmark(name: 'Route 32', shortLabel: 'Rt 32', type: 'Route', mapX: 0.50, mapY: 0.62, description: 'Long coastal boardwalk running south from Violet City to Union Cave.'),
        RegionLandmark(name: 'Route 34', shortLabel: 'Rt 34', type: 'Route', mapX: 0.39, mapY: 0.67, description: 'Day Care path running between Ilex Forest and Goldenrod City.'),
        RegionLandmark(name: 'Route 35', shortLabel: 'Rt 35', type: 'Route', mapX: 0.38, mapY: 0.48, description: 'Parkside trail north of Goldenrod leading to National Park.'),
        RegionLandmark(name: 'Route 36', shortLabel: 'Rt 36', type: 'Route', mapX: 0.45, mapY: 0.425, description: 'Crossroad path guarded by Sudowoodo between Violet and National Park.'),
        RegionLandmark(name: 'Route 37', shortLabel: 'Rt 37', type: 'Route', mapX: 0.42, mapY: 0.37, description: 'Apricorn grove just south of Ecruteak City.'),
        RegionLandmark(name: 'Route 38', shortLabel: 'Rt 38', type: 'Route', mapX: 0.33, mapY: 0.34, description: 'Breezy meadow path west of Ecruteak leading toward Moomoo Farm.'),
        RegionLandmark(name: 'Route 39', shortLabel: 'Rt 39', type: 'Route', mapX: 0.28, mapY: 0.37, description: 'Downhill road past Moomoo Farm leading into Olivine City.'),
        RegionLandmark(name: 'Route 40 & 41', shortLabel: 'Rt 40-41', type: 'Route', mapX: 0.185, mapY: 0.535, description: 'Western ocean sea routes linking Olivine, Whirl Islands, and Cianwood.'),
        RegionLandmark(name: 'Route 42', shortLabel: 'Rt 42', type: 'Route', mapX: 0.48, mapY: 0.33, description: 'Waterway and Mt. Mortar passage connecting Ecruteak to Mahogany.'),
        RegionLandmark(name: 'Route 43', shortLabel: 'Rt 43', type: 'Route', mapX: 0.55, mapY: 0.24, description: 'Northern woodland road connecting Mahogany Town and Lake of Rage.'),
        RegionLandmark(name: 'Route 44', shortLabel: 'Rt 44', type: 'Route', mapX: 0.62, mapY: 0.33, description: 'Lakeside trail east from Mahogany Town to the Ice Path entrance.'),
        RegionLandmark(name: 'Route 45', shortLabel: 'Rt 45', type: 'Route', mapX: 0.67, mapY: 0.48, description: 'Mountain descent south of Blackthorn City packed with Dragon/Ground wilds.'),
        RegionLandmark(name: 'Route 46', shortLabel: 'Rt 46', type: 'Route', mapX: 0.675, mapY: 0.58, description: 'Foothill shortcut dropping onto Route 29.'),
        RegionLandmark(name: 'Route 47 & 48', shortLabel: 'Rt 47-48', type: 'Route', mapX: 0.08, mapY: 0.51, description: 'Cliffside canyon and waterfalls leading from Cianwood to the Safari Zone.'),
        RegionLandmark(name: 'Route 27', shortLabel: 'Rt 27', type: 'Route', mapX: 0.94, mapY: 0.655, description: 'Sea crossing & Tohjo Falls linking New Bark Town toward Kanto.'),
        RegionLandmark(name: 'Route 26', shortLabel: 'Rt 26', type: 'Route', mapX: 0.905, mapY: 0.54, description: 'Long northbound highway leading to the Pokémon League Reception Gate.'),
      ],
    ),

    // ----------------------------------------------------
    // 3. HOENN
    // ----------------------------------------------------
    RegionMapEntry(
      id: 'hoenn',
      name: 'Hoenn',
      generation: 'Gen III • VI',
      games: 'Ruby / Sapphire / Emerald • Omega Ruby / Alpha Sapphire',
      themeColor: Color(0xFF26A69A),
      description:
          'A tropical, sea-rich island region with an active volcano, extensive ocean dive routes, and ancient weather titans.',
      professor: 'Prof. Birch',
      league: 'Ever Grande City',
      starters: 'Treecko, Torchic, Mudkip',
      assetPath: 'assets/images/maps/hoenn.webp',
      fallbackUrl:
          'https://static.wikia.nocookie.net/pokemon/images/8/85/Hoenn_ORAS.png/revision/latest',
      imageAspectRatio: 700.0 / 495.0,
      landmarks: [
        RegionLandmark(
          name: 'Littleroot Town',
          shortLabel: 'Littleroot',
          type: 'Town',
          mapX: 0.205,
          mapY: 0.735,
          description: 'A town that can\'t be shaded any color. Home of Prof. Birch and the moving truck beginning.',
          howToAccess: 'Southern Hoenn; connects north to Route 101.',
          notableEncounters: 'Treecko, Torchic, Mudkip (Birch\'s bag rescue)',
        ),
        RegionLandmark(
          name: 'Oldale Town',
          shortLabel: 'Oldale',
          type: 'Town',
          mapX: 0.205,
          mapY: 0.645,
          description: 'A small rest town connecting Route 101, Route 102 (west to Petalburg), and Route 103 (north).',
          howToAccess: 'North from Littleroot Town along Route 101.',
        ),
        RegionLandmark(
          name: 'Petalburg City',
          shortLabel: 'Petalburg',
          type: 'City',
          mapX: 0.13,
          mapY: 0.645,
          description: 'A pleasant city surrounded by nature where the player\'s father Norman leads the gym.',
          howToAccess: 'West from Oldale Town along Route 102.',
          gymBadge: 'Balance Badge (Normal-type • Leader Norman - requires 4 badges)',
          notableEncounters: 'Wally\'s Ralts capture encounter',
        ),
        RegionLandmark(
          name: 'Rustboro City',
          shortLabel: 'Rustboro',
          type: 'City',
          mapX: 0.095,
          mapY: 0.46,
          description: 'The industrial tech hub of Devon Corporation, producing the PokéNav and Poké Balls.',
          howToAccess: 'North from Petalburg City through Petalburg Woods and Route 104.',
          gymBadge: 'Stone Badge (Rock-type • Leader Roxanne)',
          notableEncounters: 'Fossil revival at Devon Corp (Anorith / Lileep)',
        ),
        RegionLandmark(
          name: 'Dewford Town',
          shortLabel: 'Dewford',
          type: 'Town',
          mapX: 0.11,
          mapY: 0.875,
          description: 'A relaxed island community in the southern sea known for trendy sayings and Granite Cave.',
          howToAccess: 'Mr. Briney\'s boat ferry from Route 104, or Surf via Route 105/106.',
          gymBadge: 'Knuckle Badge (Fighting-type • Leader Brawly)',
          notableEncounters: 'Steven Stone encounter in Granite Cave (gives Steel Wing / Mega Bracelet)',
        ),
        RegionLandmark(
          name: 'Slateport City',
          shortLabel: 'Slateport',
          type: 'City',
          mapX: 0.305,
          mapY: 0.67,
          description: 'A bustling port metropolis featuring Stern\'s Shipyard, the Oceanic Museum, Market, and Contest Hall.',
          howToAccess: 'Ferry from Dewford Town or Surf across Route 108/109.',
          notableEncounters: 'Contest Hall, Name Rater, Team Aqua/Magma museum raid',
        ),
        RegionLandmark(
          name: 'Mauville City',
          shortLabel: 'Mauville',
          type: 'City',
          mapX: 0.33,
          mapY: 0.37,
          description: 'The electric crossroads of Hoenn, expanded into a giant multi-story indoor mall in ORAS.',
          howToAccess: 'North from Slateport City via Route 110 (or Seaside Cycling Road).',
          gymBadge: 'Dynamo Badge (Electric-type • Leader Wattson)',
          notableEncounters: 'Mach Bike & Acro Bike from Rydel\'s Cycles, New Mauville key',
        ),
        RegionLandmark(
          name: 'Verdanturf Town',
          shortLabel: 'Verdanturf',
          type: 'Town',
          mapX: 0.21,
          mapY: 0.38,
          description: 'A breezy, clean-air mountain town linked to Rustboro via Rusturf Tunnel.',
          howToAccess: 'West of Mauville City along Route 117.',
        ),
        RegionLandmark(
          name: 'Fallarbor Town',
          shortLabel: 'Fallarbor',
          type: 'Town',
          mapX: 0.18,
          mapY: 0.09,
          description: 'A farming town blanketed in volcanic ash from Mt. Chimney. Home of the Move Relearner and Prof. Cozmo.',
          howToAccess: 'West from Route 111 through Route 113 ashen plains.',
          notableEncounters: 'Soot Sack for collecting volcanic ash flutes, Swablu',
        ),
        RegionLandmark(
          name: 'Lavaridge Town',
          shortLabel: 'Lavaridge',
          type: 'Town',
          mapX: 0.275,
          mapY: 0.21,
          description: 'A soothing hot-spring town located at the base of Mt. Chimney with steam-heated sand baths.',
          howToAccess: 'Take the Cable Car up Mt. Chimney and descend the ledges of Jagged Pass.',
          gymBadge: 'Heat Badge (Fire-type • Leader Flannery)',
          notableEncounters: 'Wynaut Egg (gift from hot springs elder), Go-Goggles from Brendan/May',
        ),
        RegionLandmark(
          name: 'Fortree City',
          shortLabel: 'Fortree',
          type: 'City',
          mapX: 0.50,
          mapY: 0.09,
          description: 'A picturesque treetop canopy village where treehouses are linked by rope bridges.',
          howToAccess: 'East from Mauville across water Route 118 and Route 119 Weather Institute.',
          gymBadge: 'Feather Badge (Flying-type • Leader Winona)',
          notableEncounters: 'Devon Scope from Steven to reveal invisible Kecleon, Castform',
        ),
        RegionLandmark(
          name: 'Lilycove City',
          shortLabel: 'Lilycove',
          type: 'City',
          mapX: 0.695,
          mapY: 0.22,
          description: 'A grand harbor city with the giant Lilycove Department Store, Art Museum, and Team Aqua/Magma Hideout.',
          howToAccess: 'East from Fortree City along Route 120 and Route 121.',
          notableEncounters: 'Master Ball (Team Hideout), Wailmer Pail, Move Deleter',
        ),
        RegionLandmark(
          name: 'Mossdeep City',
          shortLabel: 'Mossdeep',
          type: 'City',
          mapX: 0.88,
          mapY: 0.23,
          description: 'An island city hosting the Mossdeep Space Center and psychic twin Gym Leaders.',
          howToAccess: 'Surf east from Lilycove along Route 124 (requires HM03 Surf).',
          gymBadge: 'Mind Badge (Psychic-type • Leaders Tate & Liza)',
          notableEncounters: 'HM08 Dive from Steven Stone, Beldum gift in Steven\'s house post-game',
        ),
        RegionLandmark(
          name: 'Sootopolis City',
          shortLabel: 'Sootopolis',
          type: 'City',
          mapX: 0.775,
          mapY: 0.44,
          description: 'A mystical Greek-inspired white city built inside the crater of an extinct underwater volcano.',
          howToAccess: 'Dive underwater on Route 126 and surface inside the submerged crater cavern.',
          gymBadge: 'Rain Badge (Water-type • Leader Wallace / Juan)',
          notableEncounters: 'Kyogre (Sapphire/AS) / Groudon (Ruby/OR) at Cave of Origin',
        ),
        RegionLandmark(
          name: 'Pacifidlog Town',
          shortLabel: 'Pacifidlog',
          type: 'Town',
          mapX: 0.62,
          mapY: 0.63,
          description: 'A floating wooden raft town adrift over corals in the south sea, leading to the rapid ocean currents.',
          howToAccess: 'Surf west from Route 130 through Route 131.',
          notableEncounters: 'Mirage Island sightings, gateway to Sky Pillar (Rayquaza)',
        ),
        RegionLandmark(
          name: 'Ever Grande City',
          shortLabel: 'Pokémon League',
          type: 'League',
          mapX: 0.94,
          mapY: 0.44,
          description: 'A flower-filled ocean island paradise crowned by the Hoenn Pokémon League Castle.',
          howToAccess: 'Surf east through Route 128 and scale the massive waterfall with HM07 Waterfall.',
          notableEncounters: 'Elite Four Sidney, Phoebe, Glacia, Drake, and Champion Steven',
        ),
        RegionLandmark(
          name: 'Mt. Chimney',
          shortLabel: 'Mt. Chimney',
          type: 'Landmark',
          mapX: 0.225,
          mapY: 0.145,
          description: 'Active volcanic peak towering over northern Hoenn, site of Team Magma/Aqua crater battles.',
          howToAccess: 'Ride the Cable Car from Route 112.',
        ),
        RegionLandmark(
          name: 'Mt. Pyre',
          shortLabel: 'Mt. Pyre',
          type: 'Landmark',
          mapX: 0.61,
          mapY: 0.28,
          description: 'Sacred spectral mountain shrine guarding the Red and Blue Orbs.',
          howToAccess: 'Surf south from Route 122 between Route 121 and Route 123.',
          notableEncounters: 'Shuppet, Duskull, Chimecho, Vulpix',
        ),
        RegionLandmark(
          name: 'Sky Pillar',
          shortLabel: 'Sky Pillar',
          type: 'Landmark',
          mapX: 0.695,
          mapY: 0.69,
          description: 'Ancient tower piercing the clouds where Rayquaza sleeps.',
          howToAccess: 'East of Pacifidlog Town off Route 131.',
          notableEncounters: 'Rayquaza (Level 70)',
        ),
        RegionLandmark(
          name: 'Southern Island',
          shortLabel: 'Southern Isle',
          type: 'Island',
          mapX: 0.47,
          mapY: 0.855,
          description: 'Remote southern sanctuary inhabited by Latios & Latias.',
          howToAccess: 'Reached via Eon Ticket ferry from Lilycove or ORAS storyline flight.',
        ),
        RegionLandmark(
          name: 'Sea Mauville',
          shortLabel: 'Sea Mauville',
          type: 'Facility',
          mapX: 0.24,
          mapY: 0.80,
          description: 'Abandoned offshore research rig housing Spiritomb and Scanner secrets.',
          howToAccess: 'Route 108 between Dewford Town and Slateport City.',
        ),
        RegionLandmark(name: 'Route 101–103', shortLabel: 'Rt 101-103', type: 'Route', mapX: 0.19, mapY: 0.68, description: 'Starter grass routes linking Littleroot, Oldale, and Petalburg.'),
        RegionLandmark(name: 'Route 104', shortLabel: 'Rt 104', type: 'Route', mapX: 0.08, mapY: 0.56, description: 'Petalburg Woods forest trail between Petalburg and Rustboro.'),
        RegionLandmark(name: 'Route 110', shortLabel: 'Rt 110', type: 'Route', mapX: 0.325, mapY: 0.51, description: 'Seaside Cycling Road & Trick House linking Slateport to Mauville.'),
        RegionLandmark(name: 'Route 111 Desert', shortLabel: 'Rt 111', type: 'Route', mapX: 0.33, mapY: 0.24, description: 'Sandstorm desert home to Mirage Tower, Trapinch, and Root/Claw Fossils.'),
        RegionLandmark(name: 'Route 114', shortLabel: 'Rt 114', type: 'Route', mapX: 0.11, mapY: 0.16, description: 'Mountain valley path south of Fallarbor leading into Meteor Falls.'),
        RegionLandmark(name: 'Route 117', shortLabel: 'Rt 117', type: 'Route', mapX: 0.27, mapY: 0.375, description: 'Pokémon Day Care flower trail between Mauville and Verdanturf.'),
        RegionLandmark(name: 'Route 119', shortLabel: 'Rt 119', type: 'Route', mapX: 0.415, mapY: 0.24, description: 'Rainy tall-grass river valley housing the Weather Institute and Feebas tiles.'),
        RegionLandmark(name: 'Route 120–121', shortLabel: 'Rt 120-121', type: 'Route', mapX: 0.585, mapY: 0.195, description: 'Lakeside & Safari Zone route leading east into Lilycove City.'),
        RegionLandmark(name: 'Route 124–125', shortLabel: 'Rt 124-125', type: 'Route', mapX: 0.785, mapY: 0.20, description: 'Open eastern sea dotted with underwater Dive trenches and Shoal Cave.'),
        RegionLandmark(name: 'Route 126–128', shortLabel: 'Rt 126-128', type: 'Route', mapX: 0.85, mapY: 0.51, description: 'Deep ocean routes surrounding Sootopolis and Seafloor Cavern.'),
        RegionLandmark(name: 'Route 132–134', shortLabel: 'Rt 132-134', type: 'Route', mapX: 0.48, mapY: 0.63, description: 'Fast west-flowing ocean currents west of Pacifidlog hiding Sealed Chamber.'),
      ],
    ),

    // ----------------------------------------------------
    // 4. SINNOH (Comprehensively Labeled with All Routes & Specific Landmarks)
    // ----------------------------------------------------
    RegionMapEntry(
      id: 'sinnoh',
      name: 'Sinnoh',
      generation: 'Gen IV • VIII',
      games: 'Diamond / Pearl / Platinum • Brilliant Diamond / Shining Pearl',
      themeColor: Color(0xFF42A5F5),
      description:
          'A majestic northern region divided in half by the snow-capped Mt. Coronet. Rich in space-time mythology, underground mining, and unique island sanctuaries.',
      professor: 'Prof. Rowan',
      league: 'Sinnoh Pokémon League',
      starters: 'Turtwig, Chimchar, Piplup',
      assetPath: 'assets/images/maps/sinnoh.jpg',
      fallbackUrl:
          'https://static.wikia.nocookie.net/pokemon/images/6/6a/Sinnoh_DP.jpg/revision/latest',
      imageAspectRatio: 863.0 / 810.0,
      hasBakedLabels: true,
      landmarks: [
        // Map Legend Numbers 1 - 18
        RegionLandmark(
          name: 'Twinleaf Town',
          code: '1',
          type: 'Town',
          description: 'A quiet, rural woodland town where the player and their rival begin their Pokémon adventure.',
          howToAccess: 'Starting town in southwestern Sinnoh; connects directly north to Route 201.',
          notableEncounters: 'Turtwig, Chimchar, Piplup (Starter gift from Prof. Rowan)',
        ),
        RegionLandmark(
          name: 'Sandgem Town',
          code: '2',
          type: 'Town',
          description: 'A coastal research settlement housing Professor Rowan\'s laboratory and assistant Dawn/Lucas\'s home.',
          howToAccess: 'Head east from Twinleaf Town through Route 201.',
          notableEncounters: 'Pokédex handed out by Prof. Rowan',
        ),
        RegionLandmark(
          name: 'Jubilife City',
          code: '3',
          type: 'City',
          description: 'The technological metropolis of Sinnoh. Home of the Pokétch Company, TV Station, and GTS terminal.',
          howToAccess: 'North from Sandgem Town along Route 202; crossroads to Routes 203, 204, and 218.',
          notableEncounters: 'Pokétch watch with 25+ apps, Quick Claw from resident',
        ),
        RegionLandmark(
          name: 'Oreburgh City',
          code: '4',
          type: 'City',
          description: 'An industrial coal-mining town carved into the mountainside. Features the Oreburgh Mine and Mining Museum.',
          howToAccess: 'East of Jubilife City through Route 203 and Oreburgh Gate cave.',
          gymBadge: 'Coal Badge (Rock-type • Leader Roark)',
          notableEncounters: 'Cranidos / Shieldon revived from Fossils at Museum',
        ),
        RegionLandmark(
          name: 'Floaroma Town',
          code: '5',
          type: 'Town',
          description: 'A vibrant town blanketed in blooming flowers and honey scents. Gateway to Floaroma Meadow and Valley Windworks.',
          howToAccess: 'North from Jubilife City through Route 204 and Ravaged Path.',
          notableEncounters: 'Gracidea flower for Shaymin, Honey trees (Combee, Cherubi, Munchlax)',
        ),
        RegionLandmark(
          name: 'Eterna City',
          code: '6',
          type: 'City',
          description: 'An ancient historical city with a giant dragon deity statue, Bicycle Shop, and Team Galactic Eterna HQ.',
          howToAccess: 'North from Floaroma Town through Route 205 and Eterna Forest, or west from Route 211.',
          gymBadge: 'Forest Badge (Grass-type • Leader Gardenia)',
          notableEncounters: 'Togepi Egg from Cynthia, Explorer Kit for Underground / Grand Underground',
        ),
        RegionLandmark(
          name: 'Hearthome City',
          code: '7',
          type: 'City',
          description: 'A warm, lively cultural hub featuring the Super Contest Hall, Pokémon Fan Club, Poffin House, and Amity Square.',
          howToAccess: 'South of Eterna City via Cycling Road (Route 206) and Route 207, or west from Route 209.',
          gymBadge: 'Relic Badge (Ghost-type • Leader Fantina)',
          notableEncounters: 'Eevee (Gift from Bebe in her cottage), Happiny Egg',
        ),
        RegionLandmark(
          name: 'Solaceon Town',
          code: '8',
          type: 'Town',
          description: 'A tranquil farming community famous for the Pokémon Day Care / Nursery and ancient Solaceon Ruins.',
          howToAccess: 'East of Hearthome City along Route 209.',
          notableEncounters: 'Unown letters in Solaceon Ruins, Pokémon breeding',
        ),
        RegionLandmark(
          name: 'Veilstone City',
          code: '9',
          type: 'City',
          description: 'A sprawling city carved out of steep stone cliffs. Features the Department Store and Galactic HQ.',
          howToAccess: 'East from Solaceon Town through Route 210 and Route 215, or north from Pastoria via Route 214.',
          gymBadge: 'Cobble Badge (Fighting-type • Leader Maylene)',
          notableEncounters: 'Porygon gift, Coin Case, Evolution Stones at Department Store',
        ),
        RegionLandmark(
          name: 'Pastoria City',
          code: '10',
          type: 'City',
          description: 'A coastal marshland city famous for Crasher Wake\'s Gym and the Great Marsh (Sinnoh Safari Zone).',
          howToAccess: 'South of Veilstone City along Route 214, or east of Hearthome via Route 212.',
          gymBadge: 'Fen Badge (Water-type • Leader Crasher Wake)',
          notableEncounters: 'Carnivine, Croagunk, Skorupi, Yanma (Great Marsh), Move Relearner',
        ),
        RegionLandmark(
          name: 'Celestic Town',
          code: '11',
          type: 'Town',
          description: 'One of the oldest settlements in Sinnoh, preserving sacred shrines and shrine paintings of Dialga and Palkia.',
          howToAccess: 'North from Solaceon along foggy Route 210 (requires Defog), or east of Eterna via Route 211.',
          notableEncounters: 'Dragon Pulse TM from Cynthia\'s grandmother, ancient cave lore',
        ),
        RegionLandmark(
          name: 'Canalave City',
          code: '12',
          type: 'City',
          description: 'A historic port divided by a canal. Houses the Canalave Library, Move Deleter, and passenger ferry docks.',
          howToAccess: 'West of Jubilife City through Route 218 across the water using Surf.',
          gymBadge: 'Mine Badge (Steel-type • Leader Byron)',
          notableEncounters: 'Sailor Eldritch ferry to Iron Island and Fullmoon Island',
        ),
        RegionLandmark(
          name: 'Snowpoint City',
          code: '13',
          type: 'City',
          description: 'A sub-zero winter wonderland at the northern peak of Sinnoh, housing the ancient Snowpoint Temple.',
          howToAccess: 'North through Mt. Coronet and blizzard Routes 216 and 217.',
          gymBadge: 'Icicle Badge (Ice-type • Leader Candice)',
          notableEncounters: 'Regigigas (Snowpoint Temple depths - requires Regirock, Regice, Registeel)',
        ),
        RegionLandmark(
          name: 'Sunyshore City',
          code: '14',
          type: 'City',
          description: 'A brilliant solar-powered seaside city connected by elevated solar-panel walkways. Features the Vista Lighthouse.',
          howToAccess: 'East of Pastoria City / Valor Lakefront along Route 222.',
          gymBadge: 'Beacon Badge (Electric-type • Leader Volkner)',
          notableEncounters: 'Jasmine gives HM07 Waterfall at the beach',
        ),
        RegionLandmark(
          name: 'Sinnoh Pokémon League',
          code: '15',
          type: 'League',
          description: 'The monumental fortress on the eastern peak where trainers challenge the Elite Four and Champion Cynthia.',
          howToAccess: 'Surf north from Sunyshore City on water Route 223 and conquer Victory Road.',
          notableEncounters: 'Elite Four Aaron, Bertha, Flint, Lucian, and Champion Cynthia',
        ),
        RegionLandmark(
          name: 'Fight Area',
          code: '16',
          type: 'City',
          description: 'The port entrance to the northeastern Battle Zone island, housing the Battle Tower / Battle Frontier.',
          howToAccess: 'Take the ferry ship from Snowpoint City harbor after entering the Hall of Fame.',
          notableEncounters: 'Battle Tower, Super Rod from fisherman, Stat Trainer partners',
        ),
        RegionLandmark(
          name: 'Survival Area',
          code: '17',
          type: 'Town',
          description: 'A rugged mountain training camp for veteran trainers in the central Battle Zone. Houses the Battleground.',
          howToAccess: 'North from Fight Area through Route 225, or west from Stark Mountain via Route 226.',
          notableEncounters: 'Gym Leader and rival rematches in the Battleground club',
        ),
        RegionLandmark(
          name: 'Resort Area',
          code: '18',
          type: 'Town',
          description: 'A tropical paradise in the southeastern Battle Zone featuring palm trees and the prestigious Ribbon Syndicate.',
          howToAccess: 'East from Fight Area across water Route 230, or south from Route 228 through Route 229.',
          notableEncounters: 'Wild Level 1 to 100 Magikarp in the pond (Super Rod)',
        ),

        // Map Legend Letters A - S (Specific Special Landmarks)
        RegionLandmark(
          name: 'Fullmoon Island',
          code: 'P',
          type: 'Island',
          description:
              'A remote crescent-shaped island far off the northwestern coast of Sinnoh. Sacred roost of the Lunar Pokémon Cresselia.',
          howToAccess:
              'In the post-game, visit Sailor Eldritch\'s house in Canalave City to learn of his sick son trapped in a nightmare. Speak to Sailor Eldritch at the docks to take his boat to Fullmoon Island. Recover the Lunar Feather to cure the boy.',
          notableEncounters: 'Cresselia (Legendary • Level 50, leaves behind Lunar Feather then roams Sinnoh)',
        ),
        RegionLandmark(
          name: 'Fuego Ironworks',
          code: 'L',
          type: 'Facility',
          description:
              'An industrial iron foundry and smelting facility located in northern Sinnoh. Filled with spinning directional conveyor tile puzzles and molten smelting pots.',
          howToAccess:
              'From Floaroma Town, travel east onto Route 205 (South), pass through Eterna Forest to Route 205 (North). At the wooden bridge, use Surf to cruise west down the river directly into the factory entrance.',
          notableEncounters:
              'Mr. Fuego (trades colored shards for evolutionary Fire/Water/Thunder/Leaf stones), TM35 Flamethrower, Fire Stone, Magmar, Magnemite, Floatzel',
        ),
        RegionLandmark(
          name: 'Newmoon Island',
          code: 'Q',
          type: 'Island',
          description:
              'The shadowy dark twin island immediately east of Fullmoon Island, enveloped in perpetual pitch-black darkness. Sacred roost of the Pitch-Black Pokémon Darkrai.',
          howToAccess:
              'Obtain the Member Card event item. Unlock and sleep in the Harbor Inn in Canalave City. You will awaken in a dream-state on Newmoon Island where Darkrai lurks in the forest clearing.',
          notableEncounters: 'Darkrai (Mythical • Level 40/50)',
        ),
        RegionLandmark(
          name: 'Iron Island',
          code: 'I',
          type: 'Island',
          description:
              'A rugged ore-rich island off the west coast used as a training sanctuary. Houses deep mine shafts and steel ore veins.',
          howToAccess:
              'Take the ferry from the Canalave City docks at any time. Partner with Aura Guardian Riley to defeat Team Galactic deep in the caverns.',
          notableEncounters:
              'Riolu Egg (gift from Riley), Steelix, Graveler, Golbat, Shiny Stone, Iron Ball',
        ),
        RegionLandmark(
          name: 'Valley Windworks',
          code: 'C',
          type: 'Landmark',
          description:
              'A clean-energy wind turbine electricity plant located along the river east of Floaroma Town. Scene of early battle against Galactic Commander Mars.',
          howToAccess: 'Head east from Floaroma Town along Route 205.',
          notableEncounters:
              'Drifloon (spawns outside the turbines every Friday after clearing Team Galactic), Buizel, Pachirisu',
        ),
        RegionLandmark(
          name: 'Mt. Coronet & Spear Pillar',
          code: 'F/M',
          type: 'Landmark',
          description:
              'The gigantic sacred mountain range dividing Sinnoh into east and west halves. At its summit lies Spear Pillar, the legendary altar where time and space converge.',
          howToAccess:
              'Enter from Route 207/208, Route 211, Route 216, or Celestic Town. Summit requires Surf, Strength, Rock Smash, and Rock Climb.',
          notableEncounters:
              'Dialga (Diamond / BD), Palkia (Pearl / SP), Giratina (Distortion World in Platinum), Arceus (Azure Flute at Hall of Origin), Feebas (in underground mist lake)',
        ),
        RegionLandmark(
          name: 'Lake Verity',
          code: 'A',
          type: 'Landmark',
          description: 'The peaceful lake of Emotion situated in southwestern Sinnoh, protected by the Lake Guardian Mesprit.',
          howToAccess: 'Northwest from Twinleaf Town through Route 201 via Verity Lakefront.',
          notableEncounters: 'Mesprit (Legendary • Level 50, encounters then roams Sinnoh)',
        ),
        RegionLandmark(
          name: 'Lake Valor',
          code: 'J',
          type: 'Landmark',
          description: 'The crater lake of Willpower located in central Sinnoh, protected by the Lake Guardian Azelf. Target of the Galactic Bomb.',
          howToAccess: 'Valor Lakefront connecting Route 213 and Route 214.',
          notableEncounters: 'Azelf (Legendary • Level 50 in the cavern sanctum)',
        ),
        RegionLandmark(
          name: 'Lake Acuity',
          code: 'K',
          type: 'Landmark',
          description: 'The frigid, snow-bound lake of Knowledge in northern Sinnoh, protected by the Lake Guardian Uxie.',
          howToAccess: 'Acuity Lakefront west of Snowpoint City on Route 217 (requires Rock Climb).',
          notableEncounters: 'Uxie (Legendary • Level 50 in the cavern sanctum)',
        ),
        RegionLandmark(
          name: 'Stark Mountain',
          code: 'R',
          type: 'Landmark',
          description: 'A violent, active volcano situated at the northernmost point of the Battle Zone, harboring subterranean magma chambers.',
          howToAccess: 'North from Survival Area through Route 226 and Route 227 (requires Rock Bike, Strength, Rock Smash). Explore with trainer Buck.',
          notableEncounters: 'Heatran (Legendary • Level 50/70 after returning Magma Stone), Magcargo, Weezing',
        ),
        RegionLandmark(
          name: 'Flower Paradise',
          code: 'S',
          type: 'Landmark',
          description: 'A boundless blooming meadow island located at the far end of the Seabreak Path ocean corridor, home of Shaymin.',
          howToAccess: 'Obtain Oak\'s Letter. Head past Victory Road onto Route 224 to trigger Professor Oak and reveal the long floral path.',
          notableEncounters: 'Shaymin (Mythical • Level 30)',
        ),
        RegionLandmark(
          name: 'Turnback Cave & Sendoff Spring',
          code: 'N',
          type: 'Cave',
          description: 'A mysterious dimensional cavern hiding behind the fourth lake where the spirit world and Sinnoh intersect.',
          howToAccess: 'Hidden path east off Route 214 unlocked after receiving the National Pokédex.',
          notableEncounters: 'Giratina (Altered Forme in DP / Distortion World portal in Platinum), Reaper Cloth',
        ),
        RegionLandmark(
          name: 'Wayward Cave',
          code: 'E',
          type: 'Cave',
          description: 'A dark cavern beneath Cycling Road featuring a secret hidden lower basement directly under the bridge pillars.',
          howToAccess: 'Under Route 206 Cycling Road bridge. Secret lower entrance is hidden directly under the bridge pillars.',
          notableEncounters: 'Gible (Dragon • Secret basement entrance), TM26 Earthquake',
        ),
        RegionLandmark(
          name: 'Eterna Forest',
          code: 'D',
          type: 'Landmark',
          description: 'A dark, dense ancient woodland housing the Moss Rock and the haunted Old Chateau manor.',
          howToAccess: 'Between Route 205 (South) and Eterna City. Team up with trainer Cheryl.',
          notableEncounters: 'Rotom (Old Chateau television at night), Leafeon, Gastly, Gengar',
        ),
        RegionLandmark(
          name: 'Oreburgh Gate',
          code: 'B',
          type: 'Cave',
          description: 'A natural mountain tunnel connecting Jubilife City to Oreburgh City with an underground lake.',
          howToAccess: 'Directly along Route 203.',
          notableEncounters: 'Psyduck, Zubat, Geodude',
        ),
        RegionLandmark(
          name: 'Maniac Tunnel',
          code: 'G',
          type: 'Cave',
          description: 'A tunnel excavated by the Ruin Maniac along Route 214 that connects to the Solaceon Ruins when Unown are caught.',
          howToAccess: 'Enter from the cliffside along Route 214.',
          notableEncounters: 'Hippopotas, TM28 Dig',
        ),
        RegionLandmark(
          name: 'Pal Park / Ramanas Park',
          code: 'H',
          type: 'Facility',
          description: 'A premier preservation park in southern Sinnoh where past generation Pokémon are transferred and legendary slates are placed.',
          howToAccess: 'South of Sandgem Town via water Routes 219, 220, and 221.',
          notableEncounters: 'Transferred Pokémon / Legendary Pokémon encounters with slates',
        ),
        RegionLandmark(
          name: 'Victory Road',
          code: 'O',
          type: 'Cave',
          description: 'A colossal multi-level cavern featuring waterfalls, boulder puzzles, and elite trainer trials.',
          howToAccess: 'North of Route 223 leading into the Sinnoh Pokémon League.',
          notableEncounters: 'Gabite, Steelix, Medicham, Route 224 secret exit',
        ),
      ],
    ),

    // ----------------------------------------------------
    // 5. UNOVA
    // ----------------------------------------------------
    RegionMapEntry(
      id: 'unova',
      name: 'Unova',
      generation: 'Gen V',
      games: 'Black / White • Black 2 / White 2',
      themeColor: Color(0xFF7E57C2),
      description:
          'An urban, sprawling metropolis inspired by the New York metropolitan area. Features massive suspension bridges, seasonal transformations, and the pursuit of Truth and Ideals.',
      professor: 'Prof. Juniper',
      league: 'Unova Pokémon League',
      starters: 'Snivy, Tepig, Oshawott',
      assetPath: 'assets/images/maps/unova.webp',
      fallbackUrl:
          'https://static.wikia.nocookie.net/pokemon/images/8/81/Unova_Black_2_and_White_2.png/revision/latest',
      imageAspectRatio: 1536.0 / 1006.0,
      landmarks: [
        RegionLandmark(
          name: 'Nuvema Town',
          shortLabel: 'Nuvema',
          type: 'Town',
          mapX: 0.885,
          mapY: 0.875,
          description: 'A quiet coastal town where the Black/White journey begins. Home of Prof. Juniper\'s lab.',
          howToAccess: 'Southeastern corner of Unova; connects north to Route 1.',
        ),
        RegionLandmark(
          name: 'Accumula Town',
          shortLabel: 'Accumula',
          type: 'Town',
          mapX: 0.945,
          mapY: 0.785,
          description: 'Hilltop town overlooking southeastern Unova where Team Plasma holds its first rally.',
          howToAccess: 'North of Nuvema Town via Route 1.',
        ),
        RegionLandmark(
          name: 'Striaton City',
          shortLabel: 'Striaton',
          type: 'City',
          mapX: 0.935,
          mapY: 0.67,
          description: 'Home to the Dreamyard and the Trio Badge Gym run by Cilan, Chili, and Cress.',
          howToAccess: 'North of Accumula Town along Route 2.',
          gymBadge: 'Trio Badge (Grass/Fire/Water • Leaders Cilan, Chili & Cress)',
        ),
        RegionLandmark(
          name: 'Nacrene City',
          shortLabel: 'Nacrene',
          type: 'City',
          mapX: 0.885,
          mapY: 0.65,
          description: 'Artistic warehouse district housing Lenora\'s Museum Gym and Dragon Skull.',
          howToAccess: 'West of Striaton City via Route 3 and Wellspring Cave.',
          gymBadge: 'Basic Badge in BW (Normal-type • Leader Lenora)',
        ),
        RegionLandmark(
          name: 'Aspertia City',
          shortLabel: 'Aspertia',
          type: 'City',
          mapX: 0.055,
          mapY: 0.80,
          description: 'A hillside city featuring the Lookout platform, where the Black 2/White 2 journey begins.',
          howToAccess: 'Southwestern Unova; connects north to Route 19.',
          gymBadge: 'Basic Badge in B2W2 (Normal-type • Leader Cheren)',
        ),
        RegionLandmark(
          name: 'Virbank City',
          shortLabel: 'Virbank',
          type: 'City',
          mapX: 0.21,
          mapY: 0.75,
          description: 'Industrial harbor town hosting Roxie\'s Poison Gym and Pokéstar Studios.',
          howToAccess: 'East from Aspertia City across Route 20 and Virbank Complex.',
          gymBadge: 'Toxic Badge (Poison-type • Leader Roxie)',
        ),
        RegionLandmark(
          name: 'Castelia City',
          shortLabel: 'Castelia',
          type: 'City',
          mapX: 0.51,
          mapY: 0.82,
          description: 'A massive coastal metropolis with towering skyscrapers, bustling piers, and Castelia Cones.',
          howToAccess: 'Cross the Skyarrow Bridge from Pinwheel Forest or arrive by ship from Virbank.',
          gymBadge: 'Insect Badge (Bug-type • Leader Burgh)',
          notableEncounters: 'Zorua event, Castelia Cone, Battle Company',
        ),
        RegionLandmark(
          name: 'Nimbasa City',
          shortLabel: 'Nimbasa',
          type: 'City',
          mapX: 0.51,
          mapY: 0.55,
          description: 'The entertainment heart of Unova with an amusement park, Musical Theater, Big Stadium, and Gear Station.',
          howToAccess: 'North of Castelia City across desert Route 4.',
          gymBadge: 'Bolt Badge (Electric-type • Leader Elesa)',
          notableEncounters: 'Battle Subway, Roller coaster gym, sports rematches',
        ),
        RegionLandmark(
          name: 'Driftveil City',
          shortLabel: 'Driftveil',
          type: 'City',
          mapX: 0.28,
          mapY: 0.55,
          description: 'A busy port city featuring the Cold Storage, Pokémon World Tournament (PWT), and Clay Tunnel.',
          howToAccess: 'West of Nimbasa City across Driftveil Drawbridge.',
          gymBadge: 'Quake Badge (Ground-type • Leader Clay)',
          notableEncounters: 'Zorua gift from Rood, PWT legendary tournaments',
        ),
        RegionLandmark(
          name: 'Mistralton City',
          shortLabel: 'Mistralton',
          type: 'City',
          mapX: 0.105,
          mapY: 0.34,
          description: 'An aviation city with an active airport runway and cargo transport hangars.',
          howToAccess: 'North of Driftveil through Chargestone Cave along Route 6.',
          gymBadge: 'Jet Badge (Flying-type • Leader Skyla)',
          notableEncounters: 'Plane rides to Lentimas Town, Celestial Tower',
        ),
        RegionLandmark(
          name: 'Lentimas Town',
          shortLabel: 'Lentimas',
          type: 'Town',
          mapX: 0.16,
          mapY: 0.22,
          description: 'Volcanic desert settlement connecting to Strange House and Reversal Mountain.',
          howToAccess: 'Fly by cargo plane from Mistralton City.',
        ),
        RegionLandmark(
          name: 'Icirrus City',
          shortLabel: 'Icirrus',
          type: 'City',
          mapX: 0.23,
          mapY: 0.13,
          description: 'A snowy basin town surrounded by wetlands and windmills. Gateway to Dragonspiral Tower.',
          howToAccess: 'North of Route 7 through Twist Mountain.',
          gymBadge: 'Freeze Badge (Ice-type • Leader Brycen in BW)',
          notableEncounters: 'Dragonspiral Tower (Reshiram / Zekrom awakening)',
        ),
        RegionLandmark(
          name: 'Opelucid City',
          shortLabel: 'Opelucid',
          type: 'City',
          mapX: 0.475,
          mapY: 0.22,
          description: 'A city that represents the connection of past and future. Target of Team Plasma\'s ice cannon.',
          howToAccess: 'East of Icirrus City through Route 8 and Tubeline Bridge.',
          gymBadge: 'Legend Badge (Dragon-type • Leader Drayden / Iris)',
          notableEncounters: 'DNA Splicers (for Kyurem Fusion)',
        ),
        RegionLandmark(
          name: 'Lacunosa Town',
          shortLabel: 'Lacunosa',
          type: 'Town',
          mapX: 0.74,
          mapY: 0.11,
          description: 'Walled northern town with legends warning residents indoors before nightfall.',
          howToAccess: 'East from Opelucid City via Route 11 and Village Bridge.',
        ),
        RegionLandmark(
          name: 'Undella Town',
          shortLabel: 'Undella',
          type: 'Town',
          mapX: 0.85,
          mapY: 0.34,
          description: 'A premier seaside summer resort with sandy beaches and the ancient Abyssal Ruins underwater.',
          howToAccess: 'South of Lacunosa Town along Route 13.',
          notableEncounters: 'Cynthia summer villa vacation battles, Abyssal Ruins treasures',
        ),
        RegionLandmark(
          name: 'Humilau City',
          shortLabel: 'Humilau',
          type: 'City',
          mapX: 0.945,
          mapY: 0.28,
          description: 'Tropical boardwalk resort city built over azure northern waters.',
          howToAccess: 'North from Undella Town via Marine Tube or Route 22.',
          gymBadge: 'Wave Badge (Water-type • Leader Marlon)',
        ),
        RegionLandmark(
          name: 'Black City / White Forest',
          shortLabel: 'Black City',
          type: 'City',
          mapX: 0.81,
          mapY: 0.51,
          description: 'Dynamic metropolis or lush forest depending on game version.',
          howToAccess: 'Between Route 14 and Route 15 east of Marvelous Bridge.',
        ),
        RegionLandmark(
          name: 'Unova Pokémon League',
          shortLabel: 'Pokémon League',
          type: 'League',
          mapX: 0.61,
          mapY: 0.06,
          description: 'Grand mountain sanctuary atop Victory Road.',
          howToAccess: 'North from Route 10 (BW) or Route 23 & Victory Road (B2W2).',
        ),
        RegionLandmark(
          name: 'Giant Chasm',
          shortLabel: 'Giant Chasm',
          type: 'Landmark',
          mapX: 0.68,
          mapY: 0.10,
          description: 'A massive meteorite impact crater shrouded in freezing fog and deep forest.',
          howToAccess: 'Located off Route 13 near Undella Town and Lacunosa Town.',
          notableEncounters: 'Kyurem (Legendary • Level 70 / 75), Clefable, Metagross',
        ),
        RegionLandmark(
          name: 'Entralink',
          shortLabel: 'Entralink',
          type: 'Landmark',
          mapX: 0.505,
          mapY: 0.38,
          description: 'Sacred central island housing Entree Forest and High Link.',
        ),
        RegionLandmark(
          name: 'Relic Castle & Desert Resort',
          shortLabel: 'Relic Castle',
          type: 'Landmark',
          mapX: 0.44,
          mapY: 0.64,
          description: 'Ancient sunken ruins buried under the central desert.',
          howToAccess: 'West of Route 4 north of Castelia City.',
          notableEncounters: 'Volcarona (Level 35 / 65), Darmanitan',
        ),
        RegionLandmark(name: 'Skyarrow Bridge', shortLabel: 'Skyarrow Br.', type: 'Route', mapX: 0.66, mapY: 0.74, description: 'Iconic suspension bridge spanning southern bay into Castelia City.'),
        RegionLandmark(name: 'Driftveil Drawbridge', shortLabel: 'Driftveil Br.', type: 'Route', mapX: 0.355, mapY: 0.54, description: 'Bascule bridge linking Route 5 and Driftveil City.'),
        RegionLandmark(name: 'Tubeline Bridge', shortLabel: 'Tubeline Br.', type: 'Route', mapX: 0.39, mapY: 0.22, description: 'Steampunk viaduct linking Route 8 and Route 9.'),
        RegionLandmark(name: 'Village Bridge', shortLabel: 'Village Br.', type: 'Route', mapX: 0.59, mapY: 0.22, description: 'Inhabited river bridge crossing between Route 11 and Route 12.'),
        RegionLandmark(name: 'Marvelous Bridge', shortLabel: 'Marvelous Br.', type: 'Route', mapX: 0.66, mapY: 0.54, description: 'Golden coastal arch linking Route 16 and Route 15.'),
        RegionLandmark(name: 'Route 4', shortLabel: 'Rt 4', type: 'Route', mapX: 0.51, mapY: 0.68, description: 'Sandstorm construction highway linking Castelia City to Nimbasa City.'),
        RegionLandmark(name: 'Route 6 & 7', shortLabel: 'Rt 6-7', type: 'Route', mapX: 0.19, mapY: 0.45, description: 'Mountain valley roads flanking Chargestone Cave.'),
        RegionLandmark(name: 'Route 19 & 20', shortLabel: 'Rt 19-20', type: 'Route', mapX: 0.11, mapY: 0.74, description: 'Southwestern trails connecting Aspertia City and Floccesy Town to Virbank.'),
      ],
    ),

    // ----------------------------------------------------
    // 6. KALOS
    // ----------------------------------------------------
    RegionMapEntry(
      id: 'kalos',
      name: 'Kalos',
      generation: 'Gen VI',
      games: 'X / Y',
      themeColor: Color(0xFFEC407A),
      description:
          'A star-shaped realm inspired by France, celebrated for high fashion, fairy mythology, Prism Tower, and Mega Evolution.',
      professor: 'Prof. Sycamore',
      league: 'Kalos Pokémon League',
      starters: 'Chespin, Fennekin, Froakie',
      assetPath: 'assets/images/maps/kalos.webp',
      fallbackUrl:
          'https://static.wikia.nocookie.net/pokemon/images/f/f1/Kalos.jpg/revision/latest',
      imageAspectRatio: 2038.0 / 1335.0,
      landmarks: [
        RegionLandmark(
          name: 'Vaniville Town',
          shortLabel: 'Vaniville',
          type: 'Town',
          mapX: 0.675,
          mapY: 0.77,
          description: 'A quaint French-style hometown where Rhyhorn sleeps in the front yard.',
          howToAccess: 'Southern tip of Kalos; connects north to Route 1.',
        ),
        RegionLandmark(
          name: 'Aquacorde Town',
          shortLabel: 'Aquacorde',
          type: 'Town',
          mapX: 0.67,
          mapY: 0.70,
          description: 'Riverside café town where trainers choose Chespin, Fennekin, or Froakie.',
          howToAccess: 'Just north of Vaniville Town across Route 1.',
        ),
        RegionLandmark(
          name: 'Santalune City',
          shortLabel: 'Santalune',
          type: 'City',
          mapX: 0.625,
          mapY: 0.54,
          description: 'A traditional town with outdoor cafes and a Roselia fountain.',
          howToAccess: 'North from Aquacorde through Route 2, Santalune Forest, and Route 3.',
          gymBadge: 'Bug Badge (Bug-type • Leader Viola)',
          notableEncounters: 'Roller Skates from skater outside gym',
        ),
        RegionLandmark(
          name: 'Lumiose City',
          shortLabel: 'Lumiose City',
          type: 'City',
          mapX: 0.535,
          mapY: 0.34,
          description: 'The grand City of Light at the center of Kalos, radiating outward from Prism Tower.',
          howToAccess: 'North from Route 4 or entered from Routes 5, 13, 14, and 16.',
          gymBadge: 'Voltage Badge (Electric-type • Leader Clemont inside Prism Tower)',
          notableEncounters: 'Prof. Sycamore lab (Kanto Starter + Mega Stone), Looker Bureau',
        ),
        RegionLandmark(
          name: 'Camphrier Town',
          shortLabel: 'Camphrier',
          type: 'Town',
          mapX: 0.435,
          mapY: 0.55,
          description: 'Historic château town sitting beside Route 7 and Parfum Palace.',
          howToAccess: 'West of Lumiose via Route 5.',
        ),
        RegionLandmark(
          name: 'Parfum Palace',
          shortLabel: 'Parfum Palace',
          type: 'Landmark',
          mapX: 0.34,
          mapY: 0.46,
          description: 'Lavish royal estate and gardens housing the Poké Flute.',
          howToAccess: 'North of Route 6 from Camphrier Town.',
        ),
        RegionLandmark(
          name: 'Ambrette Town',
          shortLabel: 'Ambrette',
          type: 'Town',
          mapX: 0.255,
          mapY: 0.70,
          description: 'Coastal fossil-research village overlooking the southern bay.',
          howToAccess: 'South of Cyllage City along cliffside Route 8.',
        ),
        RegionLandmark(
          name: 'Cyllage City',
          shortLabel: 'Cyllage',
          type: 'City',
          mapX: 0.215,
          mapY: 0.56,
          description: 'A coastal town with a bicycle racing hill track and beachside boutique.',
          howToAccess: 'North from Ambrette Town along Route 8.',
          gymBadge: 'Cliff Badge (Rock-type • Leader Grant)',
          notableEncounters: 'Bicycle shop, Jaw Fossil (Tyrunt) / Sail Fossil (Amaura)',
        ),
        RegionLandmark(
          name: 'Geosenge Town',
          shortLabel: 'Geosenge',
          type: 'Town',
          mapX: 0.125,
          mapY: 0.50,
          description: 'Mysterious town ringed by ancient standing stones hiding Team Flare\'s Ultimate Weapon.',
          howToAccess: 'West from Cyllage along Route 10.',
        ),
        RegionLandmark(
          name: 'Shalour City',
          shortLabel: 'Shalour',
          type: 'City',
          mapX: 0.16,
          mapY: 0.36,
          description: 'A seaside city famous for the Tower of Mastery, where the secrets of Mega Evolution reside.',
          howToAccess: 'North from Geosenge through Route 11 and Reflection Cave.',
          gymBadge: 'Rumble Badge (Fighting-type • Leader Korrina)',
          notableEncounters: 'Mega Ring & Lucario (with Lucarionite) from Korrina atop the Tower of Mastery',
        ),
        RegionLandmark(
          name: 'Coumarine City',
          shortLabel: 'Coumarine',
          type: 'City',
          mapX: 0.36,
          mapY: 0.27,
          description: 'A two-tiered coastal city divided into seaside port and cliffside town by a monorail.',
          howToAccess: 'East from Shalour City across Route 12.',
          gymBadge: 'Plant Badge (Grass-type • Leader Ramos)',
          notableEncounters: 'Good Rod, Lucky Egg, Silk Scarf',
        ),
        RegionLandmark(
          name: 'Laverre City',
          shortLabel: 'Laverre',
          type: 'City',
          mapX: 0.53,
          mapY: 0.11,
          description: 'A storybook autumn city built around an ancient 1,500-year-old tree housing the Fairy Gym.',
          howToAccess: 'North from Lumiose City through spooky Route 14.',
          gymBadge: 'Fairy Badge (Fairy-type • Leader Valerie)',
          notableEncounters: 'Gengarite, Poké Ball Factory to the north',
        ),
        RegionLandmark(
          name: 'Dendemille Town',
          shortLabel: 'Dendemille',
          type: 'Town',
          mapX: 0.715,
          mapY: 0.27,
          description: 'Alpine windmill town lying below Frost Cavern.',
          howToAccess: 'East from Laverre City along Route 15.',
        ),
        RegionLandmark(
          name: 'Anistar City',
          shortLabel: 'Anistar',
          type: 'City',
          mapX: 0.87,
          mapY: 0.38,
          description: 'A cosmic city built around a colossal crystalline sundial from outer space.',
          howToAccess: 'East through Route 17 (Mamoswine mountain pass).',
          gymBadge: 'Psychic Badge (Psychic-type • Leader Olympia)',
          notableEncounters: 'Mega Ring upgrade at sundial',
        ),
        RegionLandmark(
          name: 'Couriway Town',
          shortLabel: 'Couriway',
          type: 'Town',
          mapX: 0.915,
          mapY: 0.46,
          description: 'Scenic waterfall canyon town with a grand railway station.',
          howToAccess: 'South of Anistar via Route 18.',
        ),
        RegionLandmark(
          name: 'Snowbelle City',
          shortLabel: 'Snowbelle',
          type: 'City',
          mapX: 0.84,
          mapY: 0.54,
          description: 'A perpetually snowy mountain city that never melts. Gateway to Pokémon Village.',
          howToAccess: 'Southwest through Route 19 swamp boardwalk.',
          gymBadge: 'Iceberg Badge (Ice-type • Leader Wulfric)',
          notableEncounters: 'Wulfric in Pokémon Village, Mewtwo (Unknown Dungeon post-game)',
        ),
        RegionLandmark(
          name: 'Kalos Pokémon League',
          shortLabel: 'Pokémon League',
          type: 'League',
          mapX: 0.775,
          mapY: 0.40,
          description: 'Grand Gothic cathedral fortress hosting the Elite Four and Champion Diantha.',
          howToAccess: 'North from Snowbelle through Route 21 & Victory Road, or north from Route 22.',
        ),
        RegionLandmark(name: 'Route 4', shortLabel: 'Rt 4', type: 'Route', mapX: 0.58, mapY: 0.44, description: 'Palace-style trimmed garden boulevard entering Lumiose City.'),
        RegionLandmark(name: 'Route 5 & 7', shortLabel: 'Rt 5-7', type: 'Route', mapX: 0.48, mapY: 0.50, description: 'Skatepark hill and Battle Chateau river path west of Lumiose.'),
        RegionLandmark(name: 'Route 13', shortLabel: 'Rt 13', type: 'Route', mapX: 0.43, mapY: 0.28, description: 'Windy desert badlands powering Kalos Power Plant.'),
        RegionLandmark(name: 'Route 15 & 16', shortLabel: 'Rt 15-16', type: 'Route', mapX: 0.64, mapY: 0.24, description: 'Autumn riverside paths connecting Laverre and Lumiose toward Dendemille.'),
        RegionLandmark(name: 'Route 20 & Pokémon Village', shortLabel: 'Pokémon Village', type: 'Route', mapX: 0.81, mapY: 0.67, description: 'Misty Winding Woods trail leading to hidden Pokémon Village & Unknown Dungeon.'),
      ],
    ),

    // ----------------------------------------------------
    // 7. ALOLA
    // ----------------------------------------------------
    RegionMapEntry(
      id: 'alola',
      name: 'Alola',
      generation: 'Gen VII',
      games: 'Sun / Moon • Ultra Sun / Ultra Moon',
      themeColor: Color(0xFFFF7043),
      description:
          'A sun-drenched archipelago comprising four natural islands and an artificial marine paradise. Known for the Island Challenge, Totem trials, and Z-Crystals.',
      professor: 'Prof. Kukui',
      league: 'Mount Lanakila League',
      starters: 'Rowlet, Litten, Popplio',
      assetPath: 'assets/images/maps/alola.webp',
      fallbackUrl:
          'https://static.wikia.nocookie.net/pokemon/images/6/6c/Alola.png/revision/latest',
      imageAspectRatio: 974.0 / 687.0,
      landmarks: [
        RegionLandmark(
          name: 'Hau\'oli City',
          shortLabel: 'Hau\'oli City',
          type: 'City',
          mapX: 0.27,
          mapY: 0.34,
          description: 'Vibrant tourist metropolis and port harbor on Melemele Island.',
          howToAccess: 'Southwestern Melemele along Route 1.',
        ),
        RegionLandmark(
          name: 'Iki Town',
          shortLabel: 'Iki Town',
          type: 'Town',
          mapX: 0.31,
          mapY: 0.225,
          description: 'Starting festival town of Melemele Island guarded by Kahuna Hala & Tapu Koko.',
          howToAccess: 'Inland Melemele Island north of Route 1.',
          notableEncounters: 'Starter Pokémon ceremony, Tapu Koko (Ruins of Conflict)',
        ),
        RegionLandmark(
          name: 'Route 1 & 2 (Melemele)',
          shortLabel: 'Rt 1-2',
          type: 'Route',
          mapX: 0.24,
          mapY: 0.275,
          description: 'Tropical starter routes linking Iki Town, Hau\'oli City, and Verdant Cavern.',
        ),
        RegionLandmark(
          name: 'Heahea City',
          shortLabel: 'Heahea City',
          type: 'City',
          mapX: 0.565,
          mapY: 0.35,
          description: 'Western port city on Akala Island connecting to Aether Paradise & Route 4.',
          howToAccess: 'Arrive by ferry from Melemele Island.',
        ),
        RegionLandmark(
          name: 'Paniola Town',
          shortLabel: 'Paniola',
          type: 'Town',
          mapX: 0.59,
          mapY: 0.285,
          description: 'Western ranch town on Akala hosting Pokémon Nursery and Miltank pastures.',
          howToAccess: 'Northeast of Heahea City along Route 4.',
        ),
        RegionLandmark(
          name: 'Brooklet Hill & Lush Jungle',
          shortLabel: 'Lush Jungle',
          type: 'Landmark',
          mapX: 0.675,
          mapY: 0.275,
          description: 'Humid trial grounds of Captains Lana and Mallow on Akala Island.',
          howToAccess: 'Routes 5 and 8 on Akala Island.',
        ),
        RegionLandmark(
          name: 'Wela Volcano Park',
          shortLabel: 'Wela Volcano',
          type: 'Landmark',
          mapX: 0.635,
          mapY: 0.20,
          description: 'Fiery volcanic trail hosting Captain Kiawe\'s Fire trial.',
          howToAccess: 'North of Route 7 on Akala Island.',
          notableEncounters: 'Totem Salazzle / Alolan Marowak, Kangaskhan, Magby',
        ),
        RegionLandmark(
          name: 'Konikoni City',
          shortLabel: 'Konikoni',
          type: 'City',
          mapX: 0.595,
          mapY: 0.45,
          description: 'Southern spice & jewelry harbor on Akala, home to Kahuna Olivia.',
          howToAccess: 'South of Route 9 across Diglett\'s Tunnel.',
        ),
        RegionLandmark(
          name: 'Route 4–8 (Akala)',
          shortLabel: 'Rt 4-8',
          type: 'Route',
          mapX: 0.64,
          mapY: 0.315,
          description: 'Coastal and ranchland routes looping around Akala Island.',
        ),
        RegionLandmark(
          name: 'Aether Paradise',
          shortLabel: 'Aether Paradise',
          type: 'Facility',
          mapX: 0.44,
          mapY: 0.46,
          description: 'A colossal floating artificial island sanctuary built in the center of Alola.',
          howToAccess: 'Visited via ferry from Heahea City.',
          notableEncounters: 'Type: Null gift, Ultra Recon Squad, Nihilego portal',
        ),
        RegionLandmark(
          name: 'Malie City',
          shortLabel: 'Malie City',
          type: 'City',
          mapX: 0.87,
          mapY: 0.55,
          description: 'Johto-styled port city on Ula\'ula Island featuring Malie Garden and Library.',
          howToAccess: 'Ferry harbor on northeastern Ula\'ula Island.',
        ),
        RegionLandmark(
          name: 'Po Town',
          shortLabel: 'Po Town',
          type: 'Town',
          mapX: 0.735,
          mapY: 0.465,
          description: 'Walled rain-soaked town occupied as Team Skull\'s headquarters.',
          howToAccess: 'North through Route 17 from Tapu Village.',
        ),
        RegionLandmark(
          name: 'Mount Hokulani',
          shortLabel: 'Mt. Hokulani',
          type: 'Landmark',
          mapX: 0.785,
          mapY: 0.525,
          description: 'Star-gazing observatory peak hosting Sophocles\' Electric trial.',
          howToAccess: 'Bus ascent from Route 10 on Ula\'ula Island.',
          notableEncounters: 'Minior, Beldum, Cleffa, Ditto',
        ),
        RegionLandmark(
          name: 'Tapu Village',
          shortLabel: 'Tapu Village',
          type: 'Town',
          mapX: 0.73,
          mapY: 0.635,
          description: 'Snowy-coastal crossroads beside the abandoned Thrifty Megamart & Mount Lanakila.',
          howToAccess: 'West of Ula\'ula Meadow along Route 14.',
        ),
        RegionLandmark(
          name: 'Mount Lanakila',
          shortLabel: 'Mt. Lanakila (League)',
          type: 'League',
          mapX: 0.805,
          mapY: 0.615,
          description: 'The highest frozen mountain in Alola, home to the Alola Pokémon League.',
          howToAccess: 'North from Tapu Village via Route 14 and the mountain elevator.',
          notableEncounters: 'Necrozma (USUM summit), Elite Four Kahili, Olivia, Acerola, Molayne',
        ),
        RegionLandmark(
          name: 'Route 10–17 (Ula\'ula)',
          shortLabel: 'Rt 10-17',
          type: 'Route',
          mapX: 0.865,
          mapY: 0.665,
          description: 'Rugged volcanic & seaside trails circling Ula\'ula Island.',
        ),
        RegionLandmark(
          name: 'Seafolk Village',
          shortLabel: 'Seafolk Village',
          type: 'Town',
          mapX: 0.16,
          mapY: 0.64,
          description: 'Houseboat harbor town on Poni Island shaped like iconic Pokémon boats.',
          howToAccess: 'Ferry dock on southwestern Poni Island.',
        ),
        RegionLandmark(
          name: 'Vast Poni Canyon',
          shortLabel: 'Poni Canyon',
          type: 'Cave',
          mapX: 0.085,
          mapY: 0.49,
          description: 'Grand red-rock canyon trail leading up to Poni\'s ancient Dragon trial.',
          howToAccess: 'North from Ancient Poni Path.',
        ),
        RegionLandmark(
          name: 'Altar of the Sunne / Moone',
          shortLabel: 'Sunne/Moone Altar',
          type: 'Landmark',
          mapX: 0.095,
          mapY: 0.425,
          description: 'Ancient stone altar opening Ultra Wormholes on Poni Island.',
          howToAccess: 'Exit north at the top of Vast Poni Canyon.',
          notableEncounters: 'Solgaleo / Lunala',
        ),
        RegionLandmark(
          name: 'Exeggutor Island',
          shortLabel: 'Exeggutor Isle',
          type: 'Island',
          mapX: 0.045,
          mapY: 0.70,
          description: 'Tiny wild island overrun by Alolan Exeggutor and Pinsir.',
          howToAccess: 'Boat ride from Seafolk Village.',
        ),
      ],
    ),

    // ----------------------------------------------------
    // 8. GALAR
    // ----------------------------------------------------
    RegionMapEntry(
      id: 'galar',
      name: 'Galar',
      generation: 'Gen VIII',
      games: 'Sword / Shield',
      themeColor: Color(0xFF29B6F6),
      description:
          'A long vertical kingdom based on Great Britain. Features expansive Wild Areas, giant battle stadiums, the Isle of Armor, and the Crown Tundra.',
      professor: 'Prof. Magnolia',
      league: 'Wyndon Stadium Championship',
      starters: 'Grookey, Scorbunny, Sobble',
      assetPath: 'assets/images/maps/galar.webp',
      fallbackUrl:
          'https://static.wikia.nocookie.net/pokemon/images/a/a4/Galar_map.png/revision/latest',
      imageAspectRatio: 2886.0 / 5808.0,
      landmarks: [
        RegionLandmark(
          name: 'Postwick',
          shortLabel: 'Postwick',
          type: 'Town',
          mapX: 0.32,
          mapY: 0.675,
          description: 'A rural farming village where the Galar journey begins beside Slumbering Weald.',
          howToAccess: 'Southernmost town in mainland Galar.',
        ),
        RegionLandmark(
          name: 'Slumbering Weald',
          shortLabel: 'Slumbering Weald',
          type: 'Landmark',
          mapX: 0.15,
          mapY: 0.675,
          description: 'Misty enchanted forest housing the ancient shrine of Zacian & Zamazenta.',
          howToAccess: 'Directly west of Postwick.',
          notableEncounters: 'Zacian / Zamazenta',
        ),
        RegionLandmark(
          name: 'Wedgehurst',
          shortLabel: 'Wedgehurst',
          type: 'Town',
          mapX: 0.23,
          mapY: 0.665,
          description: 'Home to Prof. Magnolia\'s Lab and the railway station linking mainland Galar to DLC realms.',
          howToAccess: 'North of Postwick along Route 1.',
        ),
        RegionLandmark(
          name: 'Route 1 & Route 2',
          shortLabel: 'Rt 1 & 2',
          type: 'Route',
          mapX: 0.30,
          mapY: 0.635,
          description: 'Lush starter countryside lanes leading from Postwick and Wedgehurst to the Wild Area.',
        ),
        RegionLandmark(
          name: 'The Wild Area',
          shortLabel: 'The Wild Area',
          type: 'Landmark',
          mapX: 0.26,
          mapY: 0.54,
          description: 'A massive open expanse dividing south and central Galar, teeming with roaming Pokémon and Dynamax Dens.',
          howToAccess: 'Accessible north of Wedgehurst Station.',
          notableEncounters: 'Max Raid Battles, overworld weather spawns',
        ),
        RegionLandmark(
          name: 'Motostoke',
          shortLabel: 'Motostoke',
          type: 'City',
          mapX: 0.25,
          mapY: 0.45,
          description: 'A giant industrial steam-powered metropolis with steam lifts and the Fire Stadium.',
          howToAccess: 'North end of the Wild Area (South); connects west to Route 3.',
          gymBadge: 'Fire Badge (Leader Kabu)',
        ),
        RegionLandmark(
          name: 'Route 3 & 4',
          shortLabel: 'Rt 3-4',
          type: 'Route',
          mapX: 0.11,
          mapY: 0.42,
          description: 'Coal-country path and Galar Mine connecting Motostoke to Turffield.',
        ),
        RegionLandmark(
          name: 'Turffield',
          shortLabel: 'Turffield',
          type: 'Town',
          mapX: 0.15,
          mapY: 0.37,
          description: 'A farming town surrounded by green pastures and ancient hillside chalk geoglyphs.',
          howToAccess: 'Northwest along Route 3 and Galar Mine into Route 4.',
          gymBadge: 'Grass Badge (Leader Milo)',
        ),
        RegionLandmark(
          name: 'Route 5',
          shortLabel: 'Rt 5',
          type: 'Route',
          mapX: 0.24,
          mapY: 0.385,
          description: 'Stone bridge road hosting Pokémon Nursery between Turffield and Hulbury.',
        ),
        RegionLandmark(
          name: 'Hulbury',
          shortLabel: 'Hulbury',
          type: 'City',
          mapX: 0.43,
          mapY: 0.37,
          description: 'A bustling port town famous for Captain Nessa\'s Water Gym and seafood dining.',
          howToAccess: 'East from Turffield along Route 5 across the bridge.',
          gymBadge: 'Water Badge (Leader Nessa)',
        ),
        RegionLandmark(
          name: 'Hammerlocke',
          shortLabel: 'Hammerlocke',
          type: 'City',
          mapX: 0.27,
          mapY: 0.315,
          description: 'A grand castle fortress city housing the vault of Galar history, Energy Plant, and Dragon Gym.',
          howToAccess: 'North across the Wild Area (North).',
          gymBadge: 'Dragon Badge (Leader Raihan)',
        ),
        RegionLandmark(
          name: 'Route 6',
          shortLabel: 'Rt 6',
          type: 'Route',
          mapX: 0.135,
          mapY: 0.315,
          description: 'Sunken desert canyon fossil road connecting Hammerlocke to Stow-on-Side.',
        ),
        RegionLandmark(
          name: 'Stow-on-Side',
          shortLabel: 'Stow-on-Side',
          type: 'Town',
          mapX: 0.13,
          mapY: 0.27,
          description: 'A desert canyon town famous for an ancient mural revealing the legendary statues.',
          howToAccess: 'West through Route 6 from Hammerlocke.',
          gymBadge: 'Fighting Badge (Bea) / Ghost Badge (Allister)',
        ),
        RegionLandmark(
          name: 'Ballonlea & Glimwood Tangle',
          shortLabel: 'Ballonlea',
          type: 'Town',
          mapX: 0.105,
          mapY: 0.21,
          description: 'A fairytale forest village filled with giant glowing bioluminescent mushrooms.',
          howToAccess: 'North from Stow-on-Side through Glimwood Tangle.',
          gymBadge: 'Fairy Badge (Leader Opal)',
        ),
        RegionLandmark(
          name: 'Route 7 & 8',
          shortLabel: 'Rt 7-8',
          type: 'Route',
          mapX: 0.38,
          mapY: 0.31,
          description: 'Stone-paved canyon pass climbing north from Hammerlocke toward Circhester.',
        ),
        RegionLandmark(
          name: 'Circhester',
          shortLabel: 'Circhester',
          type: 'City',
          mapX: 0.44,
          mapY: 0.24,
          description: 'A freezing mountain spa city with Roman thermal baths and snowdrifts.',
          howToAccess: 'East through Route 8 and Steamdrift Way.',
          gymBadge: 'Rock Badge (Gordie) / Ice Badge (Melony)',
        ),
        RegionLandmark(
          name: 'Spikemuth',
          shortLabel: 'Spikemuth',
          type: 'City',
          mapX: 0.50,
          mapY: 0.335,
          description: 'A grungy alleyway port city cut off from Dynamax power, home to Team Yell and Piers.',
          howToAccess: 'South from Route 9 across the water using the Rotom Bike.',
          gymBadge: 'Dark Badge (Leader Piers / Marnie)',
        ),
        RegionLandmark(
          name: 'Route 9 & 10',
          shortLabel: 'Rt 9-10',
          type: 'Route',
          mapX: 0.28,
          mapY: 0.22,
          description: 'Windy coastal bay and snowy highland tracks climbing into Wyndon.',
        ),
        RegionLandmark(
          name: 'Wyndon',
          shortLabel: 'Wyndon (League)',
          type: 'League',
          mapX: 0.275,
          mapY: 0.105,
          description: 'The grand capital of Galar featuring Rose Tower, the Monorail, and Wyndon Stadium.',
          howToAccess: 'North along snowy Route 10 from Route 9.',
          notableEncounters: 'Champion Cup, Leon battle, Eternatus at Energy Plant',
        ),
        RegionLandmark(
          name: 'Isle of Armor',
          shortLabel: 'Isle of Armor',
          type: 'Island',
          mapX: 0.77,
          mapY: 0.36,
          description: 'A sprawling eastern coastal training island housing Mustard\'s Master Dojo and the Towers of Two Fists.',
          howToAccess: 'Board the Flying Taxi or train from Wedgehurst Station using the Armor Pass.',
          notableEncounters: 'Kubfu / Urshifu, Galarian Slowpoke, Max Soup (Gigantamax)',
        ),
        RegionLandmark(
          name: 'The Crown Tundra',
          shortLabel: 'Crown Tundra',
          type: 'Landmark',
          mapX: 0.28,
          mapY: 0.80,
          description: 'A frozen southern kingdom of glaciers, ancient ruins, and the sacred Freezington village.',
          howToAccess: 'Take the train from Wedgehurst Station using the Crown Pass.',
          notableEncounters: 'Calyrex, Glastrier / Spectrier, Galarian Legendary Birds, Dynamax Adventures',
        ),
      ],
    ),

    // ----------------------------------------------------
    // 9. HISUI
    // ----------------------------------------------------
    RegionMapEntry(
      id: 'hisui',
      name: 'Hisui',
      generation: 'Legends',
      games: 'Pokémon Legends: Arceus',
      themeColor: Color(0xFF8D6E63),
      description:
          'Ancient Sinnoh before towns and roads existed. Wild, untamed lands where trainers craft ancient Poké Balls from Apricorns and iron.',
      professor: 'Prof. Laventon',
      league: 'Galaxy Expedition Team',
      starters: 'Rowlet, Cyndaquil, Oshawott',
      assetPath: 'assets/images/maps/hisui.webp',
      fallbackUrl:
          'https://static.wikia.nocookie.net/pokemon/images/6/6b/Legends_Arceus_Hisui_Map.png/revision/latest',
      imageAspectRatio: 2048.0 / 1137.0,
      landmarks: [
        RegionLandmark(
          name: 'Jubilife Village',
          shortLabel: 'Jubilife Village',
          type: 'Town',
          mapX: 0.23,
          mapY: 0.56,
          description: 'The pioneering settlement of immigrants and headquarters of the Galaxy Expedition Team.',
          howToAccess: 'Central hub on the southwestern coast; gateway to all survey expeditions.',
        ),
        RegionLandmark(
          name: 'Obsidian Fieldlands',
          shortLabel: 'Obsidian Fieldlands',
          type: 'Landmark',
          mapX: 0.43,
          mapY: 0.63,
          description: 'Vast meadows, forests, and winding rivers where Lord of the Woods Kleavor roams.',
          howToAccess: 'First region east of Jubilife Village.',
          notableEncounters: 'Noble Kleavor, Alpha Rapidash, Lake Verity (Mesprit)',
        ),
        RegionLandmark(
          name: 'Lake Verity',
          shortLabel: 'Lake Verity',
          type: 'Landmark',
          mapX: 0.30,
          mapY: 0.74,
          description: 'Sacred western lake cavern home to Mesprit.',
        ),
        RegionLandmark(
          name: 'Crimson Mirelands',
          shortLabel: 'Crimson Mirelands',
          type: 'Landmark',
          mapX: 0.76,
          mapY: 0.47,
          description: 'Sprawling peat bogs, marshes, and flower fields guarded by Lady of the Ridge Lilligant.',
          howToAccess: 'Second territory southeast of Mount Coronet.',
          notableEncounters: 'Noble Lilligant, Lake Valor (Azelf), Ursaluna mount',
        ),
        RegionLandmark(
          name: 'Lake Valor',
          shortLabel: 'Lake Valor',
          type: 'Landmark',
          mapX: 0.68,
          mapY: 0.39,
          description: 'Misty southeastern crater lake guarding Azelf.',
        ),
        RegionLandmark(
          name: 'Cobalt Coastlands',
          shortLabel: 'Cobalt Coastlands',
          type: 'Landmark',
          mapX: 0.75,
          mapY: 0.23,
          description: 'Azure ocean waves, white sand beaches, and shipwreck ruins guarded by Lord of the Isles Arcanine.',
          howToAccess: 'Northeastern oceanic territory.',
          notableEncounters: 'Noble Arcanine, Basculegion water mount',
        ),
        RegionLandmark(
          name: 'Firespit Island',
          shortLabel: 'Firespit Island',
          type: 'Island',
          mapX: 0.73,
          mapY: 0.13,
          description: 'Volcanic offshore island where Heatran and Noble Arcanine reside.',
          howToAccess: 'Surf northeast across Cobalt Coastlands with Basculegion.',
        ),
        RegionLandmark(
          name: 'Coronet Highlands',
          shortLabel: 'Coronet Highlands',
          type: 'Landmark',
          mapX: 0.50,
          mapY: 0.38,
          description: 'Craggy peaks, ancient ruins, and quarries guarded by Lord of the Hollow Electrode.',
          howToAccess: 'Central mountain territory around Mount Coronet.',
          notableEncounters: 'Noble Electrode, Sneasler climbing mount, Celestica Ruins',
        ),
        RegionLandmark(
          name: 'Alabaster Icelands',
          shortLabel: 'Alabaster Icelands',
          type: 'Landmark',
          mapX: 0.31,
          mapY: 0.25,
          description: 'Perpetually frozen glaciers and snowfields guarded by Lord of the Tundra Avalugg.',
          howToAccess: 'Northernmost arctic territory.',
          notableEncounters: 'Noble Avalugg, Braviary glide mount',
        ),
        RegionLandmark(
          name: 'Lake Acuity & Snowpoint Temple',
          shortLabel: 'Lake Acuity / Temple',
          type: 'Landmark',
          mapX: 0.21,
          mapY: 0.16,
          description: 'Northern icy lake (Uxie) and ancient multi-floor Snowpoint Temple (Regigigas).',
        ),
        RegionLandmark(
          name: 'Temple of Sinnoh (Spear Pillar)',
          shortLabel: 'Temple of Sinnoh',
          type: 'League',
          mapX: 0.48,
          mapY: 0.22,
          description: 'The sacred altar crowning the summit of Mount Coronet beneath the space-time rift.',
          howToAccess: 'Scale the highest cliffs of Coronet Highlands.',
          notableEncounters: 'Dialga (Origin Forme), Palkia (Origin Forme), Arceus',
        ),
      ],
    ),

    // ----------------------------------------------------
    // 10. PALDEA
    // ----------------------------------------------------
    RegionMapEntry(
      id: 'paldea',
      name: 'Paldea',
      generation: 'Gen IX',
      games: 'Scarlet / Violet',
      themeColor: Color(0xFFFF5252),
      description:
          'A vast, borderless open world centered around the colossal Great Crater of Paldea. Celebrates the Terastal phenomenon and the three quest paths.',
      professor: 'Prof. Sada / Prof. Turo',
      league: 'Paldea Pokémon League (Mesagoza)',
      starters: 'Sprigatito, Fuecoco, Quaxly',
      assetPath: 'assets/images/maps/paldea.webp',
      fallbackUrl:
          'https://static.wikia.nocookie.net/pokemon/images/9/99/Paldea_map.png/revision/latest',
      imageAspectRatio: 1.0,
      landmarks: [
        RegionLandmark(
          name: 'Cabo Poco & Poco Path',
          shortLabel: 'Cabo Poco',
          type: 'Town',
          mapX: 0.485,
          mapY: 0.83,
          description: 'Starting seaside villa & lighthouse trail where Scarlet / Violet begins.',
          howToAccess: 'Southern coast directly south of Los Platos and Mesagoza.',
        ),
        RegionLandmark(
          name: 'Los Platos',
          shortLabel: 'Los Platos',
          type: 'Town',
          mapX: 0.47,
          mapY: 0.775,
          description: 'Peaceful southern crossroads town featuring your first Pokémon Center.',
          howToAccess: 'North of Poco Path along South Province Area One.',
        ),
        RegionLandmark(
          name: 'Mesagoza',
          shortLabel: 'Mesagoza',
          type: 'City',
          mapX: 0.47,
          mapY: 0.70,
          description: 'The monumental central city housing Naranja / Uva Academy.',
          howToAccess: 'Central crossroads directly north of Los Platos.',
        ),
        RegionLandmark(
          name: 'Paldea Pokémon League',
          shortLabel: 'Pokémon League',
          type: 'League',
          mapX: 0.40,
          mapY: 0.64,
          description: 'Grand hillside tournament headquarters testing Victory Road Champions.',
          howToAccess: 'Leave Mesagoza via the West Gate and climb north-west.',
        ),
        RegionLandmark(
          name: 'The Great Crater (Area Zero)',
          shortLabel: 'Area Zero',
          type: 'Landmark',
          mapX: 0.485,
          mapY: 0.56,
          description: 'A deep, mystical crater abyss at the exact center of Paldea filled with crystalline Terastal energy.',
          howToAccess: 'Accessible via the Zero Gate northwest of Mesagoza in the endgame.',
          notableEncounters: 'Paradox Pokémon (Scarlet / Violet), Terapagos, Koraidon / Miraidon',
        ),
        RegionLandmark(
          name: 'Cortondo',
          shortLabel: 'Cortondo',
          type: 'Town',
          mapX: 0.33,
          mapY: 0.73,
          description: 'A quaint southern town known for olive orchards and the Olive Roll gym trial.',
          howToAccess: 'West of Mesagoza along South Province Area Two.',
          gymBadge: 'Bug Gym (Leader Katy)',
        ),
        RegionLandmark(
          name: 'Alfornada',
          shortLabel: 'Alfornada',
          type: 'Town',
          mapX: 0.22,
          mapY: 0.81,
          description: 'An ancient clifftop pottery town in southwestern Paldea famous for Emotional Calisthenics.',
          howToAccess: 'Scale the high cliffs of South Province Area Six.',
          gymBadge: 'Psychic Gym (Leader Tulip)',
        ),
        RegionLandmark(
          name: 'Artazon',
          shortLabel: 'Artazon',
          type: 'Town',
          mapX: 0.695,
          mapY: 0.70,
          description: 'A floral town famous for whimsical sculptures, Sunflora collections, and the Brassius hedge maze.',
          howToAccess: 'East of Mesagoza along South Province Area Three.',
          gymBadge: 'Grass Gym (Leader Brassius)',
        ),
        RegionLandmark(
          name: 'Levincia',
          shortLabel: 'Levincia',
          type: 'City',
          mapX: 0.78,
          mapY: 0.57,
          description: 'A dazzling modern coastal city with glowing neon skyscrapers and streamer Iono\'s TV studio.',
          howToAccess: 'East coast of Paldea bordering East Province Area Two.',
          gymBadge: 'Electric Gym (Leader Iono)',
        ),
        RegionLandmark(
          name: 'Zapapico',
          shortLabel: 'Zapapico',
          type: 'Town',
          mapX: 0.61,
          mapY: 0.53,
          description: 'Eastern mining town famous for Charcadet Armors (Auspicious / Malicious).',
          howToAccess: 'East Province Area Three quarry beside the central crater wall.',
        ),
        RegionLandmark(
          name: 'Cascarrafa',
          shortLabel: 'Cascarrafa',
          type: 'City',
          mapX: 0.31,
          mapY: 0.52,
          description: 'A desert oasis city with multi-tiered waterfall elevators, famous for Chef Kofu\'s water gym.',
          howToAccess: 'West of the Asado Desert in West Province Area Two.',
          gymBadge: 'Water Gym (Leader Kofu)',
        ),
        RegionLandmark(
          name: 'Asado Desert',
          shortLabel: 'Asado Desert',
          type: 'Route',
          mapX: 0.215,
          mapY: 0.545,
          description: 'Vast western sand dunes home to Quaking Earth Titan Great Tusk / Iron Treads.',
        ),
        RegionLandmark(
          name: 'Porto Marinada',
          shortLabel: 'Porto Marinada',
          type: 'Town',
          mapX: 0.16,
          mapY: 0.48,
          description: 'A bustling coastal harbor market celebrated for open-air fish and rare item auctions.',
          howToAccess: 'West across the Asado Desert to the western shore.',
          notableEncounters: 'Daily Item Auctions (Evolution items, Apriballs, Form items)',
        ),
        RegionLandmark(
          name: 'Medali',
          shortLabel: 'Medali',
          type: 'Town',
          mapX: 0.405,
          mapY: 0.46,
          description: 'A traditional inland culinary town famous for the Treasure Eatery and Gym Leader Larry.',
          howToAccess: 'North of Cascarrafa in West Province Area Three.',
          gymBadge: 'Normal Gym (Leader Larry)',
          notableEncounters: 'Tera Type changing chef at the Treasure Eatery',
        ),
        RegionLandmark(
          name: 'Casseroya Lake',
          shortLabel: 'Casseroya Lake',
          type: 'Landmark',
          mapX: 0.29,
          mapY: 0.30,
          description: 'Massive northwestern lake dotted with islands and the False Dragon Titan.',
        ),
        RegionLandmark(
          name: 'Glaseado Mountain',
          shortLabel: 'Glaseado Mtn',
          type: 'Landmark',
          mapX: 0.485,
          mapY: 0.34,
          description: 'The highest frozen peak in Paldea hosting Grusha\'s Ice Gym.',
          howToAccess: 'Northern mountain range in central Paldea.',
          gymBadge: 'Ice Gym (Leader Grusha)',
          notableEncounters: 'Cetoddle, Frigibax, Arctibax, Baxcalibur',
        ),
        RegionLandmark(
          name: 'Montenevera',
          shortLabel: 'Montenevera',
          type: 'Town',
          mapX: 0.555,
          mapY: 0.31,
          description: 'A snow-draped mountain town with an outdoor stage where Ghost rapper Ryme holds concerts.',
          howToAccess: 'Climb the southern slopes of Glaseado Mountain.',
          gymBadge: 'Ghost Gym (Leader Ryme)',
        ),
        RegionLandmark(
          name: 'Tagtree Thicket',
          shortLabel: 'Tagtree Thicket',
          type: 'Route',
          mapX: 0.63,
          mapY: 0.43,
          description: 'Graffiti-painted woodland northeast of the crater (Team Star Poison Crew).',
        ),
        RegionLandmark(
          name: 'South / West / East / North Provinces',
          shortLabel: 'North Province',
          type: 'Route',
          mapX: 0.45,
          mapY: 0.21,
          description: 'Northern cliffside & bamboo trails leading to Team Star Fairy Crew & Shrine seals.',
        ),
      ],
    ),
  ];

  @override
  void initState() {
    super.initState();
    _transformationController = TransformationController();
    _selectedRegionIndex = 0;
    if (widget.initialRegionId != null) {
      final found = _regions.indexWhere(
          (r) => r.id.toLowerCase() == widget.initialRegionId!.toLowerCase());
      if (found != -1) {
        _selectedRegionIndex = found;
      }
    }
  }

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  void _onSelectRegion(int index) {
    if (_selectedRegionIndex == index) return;
    setState(() {
      _selectedRegionIndex = index;
      _selectedLandmark = null;
    });
    _resetZoom();
  }

  void _resetZoom() {
    _transformationController.value = Matrix4.identity();
  }

  void _zoomBy(double factor) {
    final matrix = _transformationController.value;
    final currentScale = matrix.getMaxScaleOnAxis();
    final newScale = (currentScale * factor).clamp(0.7, 8.0);
    if ((newScale - currentScale).abs() < 0.0001) return;

    final RenderBox? box = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    final viewportWidth = (box != null && box.hasSize) ? box.size.width : 360.0;
    final viewportHeight = (box != null && box.hasSize) ? box.size.height : 560.0;
    final center = Offset(viewportWidth / 2, viewportHeight / 2);
    final sceneCenter = _transformationController.toScene(center);

    final newDx = center.dx - (sceneCenter.dx * newScale);
    final newDy = center.dy - (sceneCenter.dy * newScale);

    _transformationController.value = Matrix4.identity()
      ..translateByDouble(newDx, newDy, 0.0, 1.0)
      ..scaleByDouble(newScale, newScale, 1.0, 1.0);
  }

  void _handleDoubleTap(Size mapSize) {
    final currentScale = _transformationController.value.getMaxScaleOnAxis();
    if (currentScale > 1.25) {
      _resetZoom();
    } else {
      final RenderBox? box = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
      final viewportSize = (box != null && box.hasSize) ? box.size : const Size(360, 560);
      final mapLeft = (viewportSize.width - mapSize.width) / 2;
      final mapTop = (viewportSize.height - mapSize.height) / 2;

      final localOnMap = _doubleTapDetails?.localPosition ?? Offset(mapSize.width / 2, mapSize.height / 2);
      final sceneFocal = Offset(mapLeft + localOnMap.dx, mapTop + localOnMap.dy);
      final tapScreenPos = MatrixUtils.transformPoint(_transformationController.value, sceneFocal);

      const targetScale = 2.6;
      final newDx = tapScreenPos.dx - (sceneFocal.dx * targetScale);
      final newDy = tapScreenPos.dy - (sceneFocal.dy * targetScale);
      _transformationController.value = Matrix4.identity()
        ..translateByDouble(newDx, newDy, 0.0, 1.0)
        ..scaleByDouble(targetScale, targetScale, 1.0, 1.0);
    }
  }

  void _focusOnLandmark(RegionLandmark landmark) {
    setState(() {
      _selectedLandmark = landmark;
      if (_labelMode == 2) _labelMode = 0;
    });
    if (landmark.mapX == null || landmark.mapY == null || _renderedMapSize.isEmpty) {
      return;
    }

    final RenderBox? box = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    final viewportSize = (box != null && box.hasSize) ? box.size : const Size(360, 560);

    // Map widget is centered inside the viewport (initial scale 1.0 fits inside viewportSize)
    final double mapLeft = (viewportSize.width - _renderedMapSize.width) / 2;
    final double mapTop = (viewportSize.height - _renderedMapSize.height) / 2;

    final double sceneX = mapLeft + (landmark.mapX! * _renderedMapSize.width);
    final double sceneY = mapTop + (landmark.mapY! * _renderedMapSize.height);

    const double targetScale = 2.4;
    final double dx = (viewportSize.width / 2) - (sceneX * targetScale);
    final double dy = (viewportSize.height / 2) - (sceneY * targetScale);

    _transformationController.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0.0, 1.0)
      ..scaleByDouble(targetScale, targetScale, 1.0, 1.0);
  }

  /// Opens the interactive Landmark & Location Guide with search, category filtering, and directions.
  void _showLandmarksSheet(RegionMapEntry region) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF141422),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return _LandmarksSheetWidget(
          region: region,
          onLocateOnMap: (landmark) {
            Navigator.pop(ctx);
            _focusOnLandmark(landmark);
          },
        );
      },
    );
  }

  Widget _buildMapImage(RegionMapEntry region) {
    return Image.asset(
      region.assetPath,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      errorBuilder: (context, error, stackTrace) {
        // Fallback to fast CDN if local asset is somehow missing
        return CachedNetworkImage(
          imageUrl: region.fallbackUrl,
          httpHeaders: kIsWeb ? null : _fandomHeaders,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          placeholder: (ctx, url) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 44,
                  height: 44,
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(region.themeColor),
                    strokeWidth: 3,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Loading high-res ${region.name} labeled map...',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
          errorWidget: (ctx, url, err) => Center(
            child: Container(
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E2E),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white12),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.broken_image_rounded,
                      color: Colors.orangeAccent, size: 36),
                  const SizedBox(height: 12),
                  Text(
                    'Could not load ${region.name} map',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => setState(() {}),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: region.themeColor,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final region = _regions[_selectedRegionIndex];

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      appBar: _isFullscreen
          ? null
          : AppBar(
              backgroundColor: const Color(0xFF131320),
              elevation: 0,
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: region.themeColor.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.map_rounded,
                        color: region.themeColor, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${region.name} Map',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              actions: [
                // Quick info button to open location guide
                TextButton.icon(
                  onPressed: () => _showLandmarksSheet(region),
                  icon: Icon(Icons.explore_rounded,
                      color: region.themeColor, size: 18),
                  label: Text(
                    'Landmark Guide',
                    style: TextStyle(
                        color: region.themeColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ),
      body: SafeArea(
        top: _isFullscreen,
        bottom: true,
        child: Stack(
        children: [
          Column(
            children: [
              // 1. Region Selector Ribbon (hidden in fullscreen)
              if (!_isFullscreen) ...[
                Container(
                  color: const Color(0xFF131320),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: _regions.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final r = entry.value;
                        final isSelected = idx == _selectedRegionIndex;

                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: InkWell(
                            onTap: () => _onSelectRegion(idx),
                            borderRadius: BorderRadius.circular(20),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 6),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? r.themeColor.withValues(alpha: 0.25)
                                    : const Color(0xFF1E1E2E),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isSelected ? r.themeColor : Colors.white10,
                                  width: isSelected ? 1.6 : 0.8,
                                ),
                                boxShadow: isSelected
                                    ? [
                                        BoxShadow(
                                          color: r.themeColor
                                              .withValues(alpha: 0.35),
                                          blurRadius: 8,
                                          spreadRadius: 1,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isSelected) ...[
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: r.themeColor,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Text(
                                    r.name,
                                    style: TextStyle(
                                      color: isSelected
                                          ? Colors.white
                                          : Colors.white60,
                                      fontSize: 13,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],

              // 2. High-Resolution Labeled Map View with InteractiveViewer + Crisp Overlays
              Expanded(
                child: LayoutBuilder(
                  key: _viewportKey,
                  builder: (context, viewportConstraints) {
                    return InteractiveViewer(
                      transformationController: _transformationController,
                      minScale: 0.7,
                      maxScale: 8.0,
                      boundaryMargin: const EdgeInsets.all(500),
                      clipBehavior: Clip.hardEdge,
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: region.imageAspectRatio,
                          child: LayoutBuilder(
                            builder: (context, mapConstraints) {
                              final mapSize = Size(
                                mapConstraints.maxWidth,
                                mapConstraints.maxHeight,
                              );
                              _renderedMapSize = mapSize;
                              final pinnedLandmarks = region.landmarks
                                  .where((l) => l.mapX != null && l.mapY != null)
                                  .toList();

                              return Container(
                                decoration: BoxDecoration(
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.7),
                                      blurRadius: 24,
                                      spreadRadius: 6,
                                    ),
                                  ],
                                ),
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Positioned.fill(
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          if (_selectedLandmark != null) {
                                            setState(() => _selectedLandmark = null);
                                          }
                                        },
                                        onDoubleTapDown: (details) =>
                                            _doubleTapDetails = details,
                                        onDoubleTap: () => _handleDoubleTap(mapSize),
                                        child: _buildMapImage(region),
                                      ),
                                    ),
                                      if (!region.hasBakedLabels &&
                                          _labelMode != 2 &&
                                          pinnedLandmarks.isNotEmpty)
                                        Positioned.fill(
                                          child: ValueListenableBuilder<Matrix4>(
                                            valueListenable: _transformationController,
                                            builder: (context, matrix, _) {
                                              final currentZoom = matrix.getMaxScaleOnAxis();
                                              final badgeScale =
                                                  (1.0 / math.pow(currentZoom, 0.65))
                                                      .clamp(0.24, 1.05);

                                              return Stack(
                                                clipBehavior: Clip.none,
                                                children: pinnedLandmarks.where((l) {
                                                  if (_labelMode == 1 && l.type == 'Route') {
                                                    return false;
                                                  }
                                                  return true;
                                                }).map((landmark) {
                                                  final isRoute = landmark.type == 'Route';
                                                  final isLeague = landmark.type == 'League';
                                                  final isTownOrCity =
                                                      landmark.type == 'City' ||
                                                      landmark.type == 'Town';
                                                  final isSelected =
                                                      _selectedLandmark == landmark;

                                                  final Color accentColor = isLeague
                                                      ? const Color(0xFFFFD600)
                                                      : isRoute
                                                          ? const Color(0xFF81D4FA)
                                                          : isTownOrCity
                                                              ? region.themeColor
                                                              : const Color(0xFFCE93D8);

                                                  final px = landmark.mapX! * mapSize.width;
                                                  final py = landmark.mapY! * mapSize.height;
                                                  final label =
                                                      landmark.shortLabel ?? landmark.name;

                                                  return Positioned(
                                                    left: px,
                                                    top: py,
                                                    child: FractionalTranslation(
                                                      translation: const Offset(-0.5, -0.5),
                                                      child: Transform.scale(
                                                        scale: badgeScale,
                                                        alignment: Alignment.center,
                                                        child: GestureDetector(
                                                          onTap: () {
                                                            setState(() {
                                                              _selectedLandmark = landmark;
                                                            });
                                                          },
                                                          child: Container(
                                                            padding: EdgeInsets.symmetric(
                                                              horizontal: isRoute ? 4.5 : 6,
                                                              vertical: isRoute ? 1.5 : 2.5,
                                                            ),
                                                            decoration: BoxDecoration(
                                                              color: isSelected
                                                                  ? accentColor
                                                                  : const Color(0xFF0E101C)
                                                                      .withValues(alpha: 0.88),
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                      isRoute ? 4 : 7),
                                                              border: Border.all(
                                                                color: isSelected
                                                                    ? Colors.white
                                                                    : accentColor.withValues(
                                                                        alpha: 0.85),
                                                                width: isSelected ? 1.5 : 0.9,
                                                              ),
                                                              boxShadow: [
                                                                BoxShadow(
                                                                  color: Colors.black
                                                                      .withValues(alpha: 0.65),
                                                                  blurRadius: 3,
                                                                  offset: const Offset(0, 1),
                                                                ),
                                                              ],
                                                            ),
                                                            child: Row(
                                                              mainAxisSize: MainAxisSize.min,
                                                              children: [
                                                                if (!isRoute) ...[
                                                                  Container(
                                                                    width: 5,
                                                                    height: 5,
                                                                    decoration: BoxDecoration(
                                                                      color: isSelected
                                                                          ? Colors.black
                                                                          : accentColor,
                                                                      shape: BoxShape.circle,
                                                                    ),
                                                                  ),
                                                                  const SizedBox(width: 4),
                                                                ],
                                                                Text(
                                                                  label,
                                                                  style: TextStyle(
                                                                    color: isSelected
                                                                        ? Colors.black
                                                                        : (isRoute
                                                                            ? const Color(
                                                                                0xFFE1F5FE)
                                                                            : Colors.white),
                                                                    fontSize:
                                                                        isRoute ? 8.5 : 9.5,
                                                                    fontWeight: isRoute
                                                                        ? FontWeight.w600
                                                                        : FontWeight.w700,
                                                                    letterSpacing: 0.1,
                                                                    height: 1.1,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                                }).toList(),
                                              );
                                            },
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                    );
                  },
                ),
              ),
            ],
          ),

          // 3. Floating Region & Games Badge (Top Left, hidden in fullscreen)
          if (!_isFullscreen)
            Positioned(
              top: 56,
              left: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF161626).withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white12),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.4),
                        blurRadius: 6),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: region.themeColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${region.name} • ${region.generation}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // 3b. Floating Label Visibility Toggle (Top Right, for overlay-labeled regions)
          if (!region.hasBakedLabels)
            Positioned(
              top: _isFullscreen ? 12 : 56,
              right: 14,
              child: InkWell(
                onTap: () {
                  setState(() {
                    _labelMode = (_labelMode + 1) % 3;
                    if (_labelMode == 2) _selectedLandmark = null;
                  });
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF161626).withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _labelMode == 2
                          ? Colors.white12
                          : region.themeColor.withValues(alpha: 0.6),
                    ),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.4),
                          blurRadius: 6),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _labelMode == 2
                            ? Icons.label_off_outlined
                            : Icons.label_rounded,
                        size: 14,
                        color: _labelMode == 2 ? Colors.white60 : region.themeColor,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _labelMode == 0
                            ? 'Towns & Routes'
                            : (_labelMode == 1 ? 'Towns Only' : 'Labels Off'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // 3c. Selected Landmark Quick Info Card
          if (_selectedLandmark != null)
            Positioned(
              bottom: 72,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF181828).withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: region.themeColor.withValues(alpha: 0.65)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.55),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: region.themeColor.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: region.themeColor.withValues(alpha: 0.6)),
                          ),
                          child: Text(
                            _selectedLandmark!.type,
                            style: TextStyle(
                              color: region.themeColor,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _selectedLandmark!.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18, color: Colors.white60),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                          onPressed: () => setState(() => _selectedLandmark = null),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _selectedLandmark!.description,
                      style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.3),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (_selectedLandmark!.gymBadge != null) ...[
                      const SizedBox(height: 5),
                      Text(
                        '★ ${_selectedLandmark!.gymBadge!}',
                        style: const TextStyle(
                          color: Color(0xFFFFD600),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

          // 4. Floating Zoom & Fullscreen Controls (Bottom Right)
          Positioned(
            bottom: 20,
            right: 16,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E2E).withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.4),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.add_rounded,
                        size: 19, color: Colors.white),
                    tooltip: 'Zoom in',
                    constraints:
                        const BoxConstraints(minWidth: 38, minHeight: 38),
                    padding: EdgeInsets.zero,
                    onPressed: () => _zoomBy(1.35),
                  ),
                  Container(height: 18, width: 1, color: Colors.white12),
                  IconButton(
                    icon: const Icon(Icons.remove_rounded,
                        size: 19, color: Colors.white),
                    tooltip: 'Zoom out',
                    constraints:
                        const BoxConstraints(minWidth: 38, minHeight: 38),
                    padding: EdgeInsets.zero,
                    onPressed: () => _zoomBy(0.74),
                  ),
                  Container(height: 18, width: 1, color: Colors.white12),
                  IconButton(
                    icon: Icon(Icons.fit_screen_rounded,
                        size: 19, color: region.themeColor),
                    tooltip: 'Reset view',
                    constraints:
                        const BoxConstraints(minWidth: 38, minHeight: 38),
                    padding: EdgeInsets.zero,
                    onPressed: _resetZoom,
                  ),
                  Container(height: 18, width: 1, color: Colors.white12),
                  IconButton(
                    icon: Icon(
                      _isFullscreen
                          ? Icons.fullscreen_exit_rounded
                          : Icons.fullscreen_rounded,
                      size: 19,
                      color: Colors.white70,
                    ),
                    tooltip: _isFullscreen ? 'Exit fullscreen' : 'Fullscreen',
                    constraints:
                        const BoxConstraints(minWidth: 38, minHeight: 38),
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      setState(() {
                        _isFullscreen = !_isFullscreen;
                      });
                    },
                  ),
                ],
              ),
            ),
          ),

          // 5. Floating Landmark & Route Navigator Button (Bottom Left)
          Positioned(
            bottom: 20,
            left: 16,
            child: InkWell(
              onTap: () => _showLandmarksSheet(region),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E2E).withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: region.themeColor.withValues(alpha: 0.6)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.4),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.explore_outlined,
                        color: region.themeColor, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      '${region.landmarks.length} Routes & Places',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }
}

/// A comprehensive interactive bottom sheet that lets users search and inspect all routes,
/// towns, and special landmarks for the selected region.
class _LandmarksSheetWidget extends StatefulWidget {
  final RegionMapEntry region;
  final void Function(RegionLandmark landmark)? onLocateOnMap;

  const _LandmarksSheetWidget({
    required this.region,
    this.onLocateOnMap,
  });

  @override
  State<_LandmarksSheetWidget> createState() => _LandmarksSheetWidgetState();
}

class _LandmarksSheetWidgetState extends State<_LandmarksSheetWidget> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<RegionLandmark> _getFilteredLandmarks() {
    final query = _searchController.text.trim().toLowerCase();
    return widget.region.landmarks.where((l) {
      // 1. Filter by category
      if (_selectedFilter == 'Cities & Towns') {
        if (l.type != 'City' && l.type != 'Town') return false;
      } else if (_selectedFilter == 'Routes') {
        if (l.type != 'Route' && !l.name.toLowerCase().contains('route')) {
          return false;
        }
      } else if (_selectedFilter == 'Special Places') {
        if (l.type == 'City' || l.type == 'Town') return false;
      }

      // 2. Search query match
      if (query.isNotEmpty) {
        final matchesName = l.name.toLowerCase().contains(query);
        final matchesCode = (l.code ?? '').toLowerCase().contains(query);
        final matchesDesc = l.description.toLowerCase().contains(query);
        final matchesAccess = (l.howToAccess ?? '').toLowerCase().contains(query);
        final matchesEncounters = (l.notableEncounters ?? '').toLowerCase().contains(query);
        if (!matchesName &&
            !matchesCode &&
            !matchesDesc &&
            !matchesAccess &&
            !matchesEncounters) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final region = widget.region;
    final filtered = _getFilteredLandmarks();

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.35,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            // Drag handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: region.themeColor.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.explore_rounded,
                        color: region.themeColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${region.name} Location & Route Guide',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${region.landmarks.length} key locations • ${region.league}',
                          style: const TextStyle(
                              color: Colors.white60, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white60),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Search Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search routes, towns, Fullmoon Island, Fuego...',
                  hintStyle:
                      const TextStyle(color: Colors.white38, fontSize: 13),
                  prefixIcon:
                      const Icon(Icons.search_rounded, color: Colors.white54, size: 18),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded,
                              color: Colors.white54, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: const Color(0xFF1E1E2E),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),

            // Category Filter Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  'All',
                  'Special Places',
                  'Cities & Towns',
                  'Routes',
                ].map((category) {
                  final isSelected = _selectedFilter == category;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        category,
                        style: TextStyle(
                          color: isSelected ? Colors.white : Colors.white70,
                          fontSize: 11,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: region.themeColor.withValues(alpha: 0.35),
                      backgroundColor: const Color(0xFF1E1E2E),
                      side: BorderSide(
                        color: isSelected ? region.themeColor : Colors.white12,
                      ),
                      onSelected: (val) {
                        setState(() {
                          _selectedFilter = category;
                        });
                      },
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 6),
            const Divider(color: Colors.white12, height: 1),

            // Landmarks and Locations List
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.search_off_rounded,
                              color: Colors.white38, size: 40),
                          const SizedBox(height: 8),
                          Text(
                            'No locations matching "${_searchController.text}"',
                            style: const TextStyle(
                                color: Colors.white60, fontSize: 13),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      controller: scrollController,
                      padding: EdgeInsets.fromLTRB(
                        16,
                        16,
                        16,
                        16 + MediaQuery.paddingOf(context).bottom,
                      ),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final l = filtered[index];
                        final isLeague = l.type == 'League';
                        final isIsland = l.type == 'Island';

                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1A1A2A),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isLeague
                                  ? const Color(0xFFFFD600).withValues(alpha: 0.6)
                                  : (isIsland
                                      ? region.themeColor.withValues(alpha: 0.4)
                                      : Colors.white10),
                              width: isLeague ? 1.4 : 1.0,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Top Title Row
                              Row(
                                children: [
                                  // Code Badge if present (e.g. 'P', 'L', '12')
                                  if (l.code != null) ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: region.themeColor,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        l.code!,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],

                                  Expanded(
                                    child: Text(
                                      l.name,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),

                                  // Locate on Map button if coordinates are mapped
                                  if (l.mapX != null &&
                                      l.mapY != null &&
                                      widget.onLocateOnMap != null) ...[
                                    IconButton(
                                      icon: Icon(Icons.my_location_rounded,
                                          size: 18, color: region.themeColor),
                                      tooltip: 'Show on Map',
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                          minWidth: 32, minHeight: 32),
                                      onPressed: () => widget.onLocateOnMap!(l),
                                    ),
                                    const SizedBox(width: 4),
                                  ],

                                  // Type Badge
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.black38,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: isLeague
                                            ? const Color(0xFFFFD600)
                                            : region.themeColor
                                                .withValues(alpha: 0.5),
                                      ),
                                    ),
                                    child: Text(
                                      l.type,
                                      style: TextStyle(
                                        color: isLeague
                                            ? const Color(0xFFFFD600)
                                            : region.themeColor,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 6),
                              Text(
                                l.description,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12.5,
                                  height: 1.35,
                                ),
                              ),

                              // How to Access directions
                              if (l.howToAccess != null) ...[
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.04),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.08)),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Icon(Icons.directions_rounded,
                                          size: 15, color: region.themeColor),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          l.howToAccess!,
                                          style: const TextStyle(
                                            color: Colors.white60,
                                            fontSize: 11.5,
                                            height: 1.3,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],

                              // Notable Encounters
                              if (l.notableEncounters != null) ...[
                                const SizedBox(height: 6),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.catching_pokemon,
                                        size: 14, color: Color(0xFF81C784)),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Encounters: ${l.notableEncounters!}',
                                        style: const TextStyle(
                                          color: Color(0xFFC8E6C9),
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],

                              // Gym Badge info
                              if (l.gymBadge != null) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(Icons.stars_rounded,
                                        color: Color(0xFFFFD600), size: 14),
                                    const SizedBox(width: 6),
                                    Text(
                                      l.gymBadge!,
                                      style: const TextStyle(
                                        color: Color(0xFFFFD600),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
