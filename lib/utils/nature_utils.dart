import '../models/pokemon.dart';

class NatureUtils {
  static const Map<String, String> natureStatOptions = {
    'attack': 'Attack',
    'defense': 'Defense',
    'special-attack': 'Sp. Atk',
    'special-defense': 'Sp. Def',
    'speed': 'Speed',
  };

  static const Map<String, String> statLabels = {
    'hp': 'HP',
    'attack': 'ATK',
    'defense': 'DEF',
    'special-attack': 'SpA',
    'special-defense': 'SpD',
    'speed': 'SPD',
  };

  static String getNatureDescription(String? natureName) {
    if (natureName == null) return 'Neutral Nature. Grows all base stats at standard rates.';
    final mods = getNatureMultipliers(natureName);

    String? boostedStat;
    String? loweredStat;

    mods.forEach((statKey, val) {
      if (statKey != 'hp') {
        if (val > 1.0) boostedStat = statLabels[statKey];
        if (val < 1.0) loweredStat = statLabels[statKey];
      }
    });

    if (boostedStat != null && loweredStat != null) {
      return '$natureName Nature: Boosts $boostedStat (+10%) and Lowers $loweredStat (-10%).';
    }
    return '$natureName Nature: Neutral. All stats grow at standard rates.';
  }

  static Map<String, String> getStatsFromNature(String natureName) {
    final lower = natureName.toLowerCase().trim();
    
    // Default to Hardy (neutral Attack)
    String boost = 'attack';
    String nerf = 'attack';
    
    switch (lower) {
      case 'adamant': boost = 'attack'; nerf = 'special-attack'; break;
      case 'bold': boost = 'defense'; nerf = 'attack'; break;
      case 'brave': boost = 'attack'; nerf = 'speed'; break;
      case 'calm': boost = 'special-defense'; nerf = 'attack'; break;
      case 'careful': boost = 'special-defense'; nerf = 'special-attack'; break;
      case 'gentle': boost = 'special-defense'; nerf = 'defense'; break;
      case 'hasty': boost = 'speed'; nerf = 'defense'; break;
      case 'impish': boost = 'defense'; nerf = 'special-attack'; break;
      case 'jolly': boost = 'speed'; nerf = 'special-attack'; break;
      case 'lax': boost = 'defense'; nerf = 'special-defense'; break;
      case 'lonely': boost = 'attack'; nerf = 'defense'; break;
      case 'mild': boost = 'special-attack'; nerf = 'defense'; break;
      case 'modest': boost = 'special-attack'; nerf = 'attack'; break;
      case 'naive': boost = 'speed'; nerf = 'special-defense'; break;
      case 'naughty': boost = 'attack'; nerf = 'special-defense'; break;
      case 'quiet': boost = 'special-attack'; nerf = 'speed'; break;
      case 'rash': boost = 'special-attack'; nerf = 'special-defense'; break;
      case 'relaxed': boost = 'defense'; nerf = 'speed'; break;
      case 'sassy': boost = 'special-defense'; nerf = 'speed'; break;
      case 'timid': boost = 'speed'; nerf = 'attack'; break;
      
      // Neutral natures:
      case 'hardy': boost = 'attack'; nerf = 'attack'; break;
      case 'docile': boost = 'defense'; nerf = 'defense'; break;
      case 'serious': boost = 'speed'; nerf = 'speed'; break;
      case 'bashful': boost = 'special-attack'; nerf = 'special-attack'; break;
      case 'quirky': boost = 'special-defense'; nerf = 'special-defense'; break;
    }
    
    return {'boost': boost, 'nerf': nerf};
  }

  static String getNatureFromStats(String boost, String nerf) {
    if (boost == 'attack') {
      if (nerf == 'attack') return 'Hardy';
      if (nerf == 'defense') return 'Lonely';
      if (nerf == 'speed') return 'Brave';
      if (nerf == 'special-attack') return 'Adamant';
      if (nerf == 'special-defense') return 'Naughty';
    }
    if (boost == 'defense') {
      if (nerf == 'attack') return 'Bold';
      if (nerf == 'defense') return 'Docile';
      if (nerf == 'speed') return 'Relaxed';
      if (nerf == 'special-attack') return 'Impish';
      if (nerf == 'special-defense') return 'Lax';
    }
    if (boost == 'speed') {
      if (nerf == 'attack') return 'Timid';
      if (nerf == 'defense') return 'Hasty';
      if (nerf == 'speed') return 'Serious';
      if (nerf == 'special-attack') return 'Jolly';
      if (nerf == 'special-defense') return 'Naive';
    }
    if (boost == 'special-attack') {
      if (nerf == 'attack') return 'Modest';
      if (nerf == 'defense') return 'Mild';
      if (nerf == 'speed') return 'Quiet';
      if (nerf == 'special-attack') return 'Bashful';
      if (nerf == 'special-defense') return 'Rash';
    }
    if (boost == 'special-defense') {
      if (nerf == 'attack') return 'Calm';
      if (nerf == 'defense') return 'Gentle';
      if (nerf == 'speed') return 'Sassy';
      if (nerf == 'special-attack') return 'Careful';
      if (nerf == 'special-defense') return 'Quirky';
    }
    return 'Hardy';
  }

  static Map<String, double> getNatureMultipliers(String? natureName) {
    final modifiers = {
      'hp': 1.0,
      'attack': 1.0,
      'defense': 1.0,
      'special-attack': 1.0,
      'special-defense': 1.0,
      'speed': 1.0,
    };
    if (natureName == null) return modifiers;

    final lower = natureName.toLowerCase();
    switch (lower) {
      case 'adamant':
        modifiers['attack'] = 1.1;
        modifiers['special-attack'] = 0.9;
        break;
      case 'bold':
        modifiers['defense'] = 1.1;
        modifiers['attack'] = 0.9;
        break;
      case 'brave':
        modifiers['attack'] = 1.1;
        modifiers['speed'] = 0.9;
        break;
      case 'calm':
        modifiers['special-defense'] = 1.1;
        modifiers['attack'] = 0.9;
        break;
      case 'careful':
        modifiers['special-defense'] = 1.1;
        modifiers['special-attack'] = 0.9;
        break;
      case 'gentle':
        modifiers['special-defense'] = 1.1;
        modifiers['defense'] = 0.9;
        break;
      case 'hasty':
        modifiers['speed'] = 1.1;
        modifiers['defense'] = 0.9;
        break;
      case 'impish':
        modifiers['defense'] = 1.1;
        modifiers['special-attack'] = 0.9;
        break;
      case 'jolly':
        modifiers['speed'] = 1.1;
        modifiers['special-attack'] = 0.9;
        break;
      case 'lax':
        modifiers['defense'] = 1.1;
        modifiers['special-defense'] = 0.9;
        break;
      case 'lonely':
        modifiers['attack'] = 1.1;
        modifiers['defense'] = 0.9;
        break;
      case 'mild':
        modifiers['special-attack'] = 1.1;
        modifiers['defense'] = 0.9;
        break;
      case 'modest':
        modifiers['special-attack'] = 1.1;
        modifiers['attack'] = 0.9;
        break;
      case 'naive':
        modifiers['speed'] = 1.1;
        modifiers['special-defense'] = 0.9;
        break;
      case 'naughty':
        modifiers['attack'] = 1.1;
        modifiers['special-defense'] = 0.9;
        break;
      case 'quiet':
        modifiers['special-attack'] = 1.1;
        modifiers['speed'] = 0.9;
        break;
      case 'rash':
        modifiers['special-attack'] = 1.1;
        modifiers['special-defense'] = 0.9;
        break;
      case 'relaxed':
        modifiers['defense'] = 1.1;
        modifiers['speed'] = 0.9;
        break;
      case 'sassy':
        modifiers['special-defense'] = 1.1;
        modifiers['speed'] = 0.9;
        break;
      case 'timid':
        modifiers['speed'] = 1.1;
        modifiers['attack'] = 0.9;
        break;
    }
    return modifiers;
  }

  static Map<String, double> getAbilityAndItemMultipliers(
    Pokemon pokemon,
    String? ability,
    String? item,
  ) {
    final multipliers = {
      'hp': 1.0,
      'attack': 1.0,
      'defense': 1.0,
      'special-attack': 1.0,
      'special-defense': 1.0,
      'speed': 1.0,
    };

    final lowerAbility = ability?.toLowerCase() ?? '';
    final lowerItem = item?.toLowerCase().replaceAll(' ', '-') ?? '';

    if (lowerAbility == 'huge-power' || lowerAbility == 'pure-power') {
      multipliers['attack'] = multipliers['attack']! * 2.0;
    }
    if (lowerAbility == 'chlorophyll' || lowerAbility == 'swift-swim' ||
        lowerAbility == 'sand-rush' || lowerAbility == 'slush-rush') {
      multipliers['speed'] = multipliers['speed']! * 2.0;
    }
    if (lowerAbility == 'solar-power') {
      multipliers['special-attack'] = multipliers['special-attack']! * 1.5;
    }

    if (lowerItem == 'choice-band') multipliers['attack'] = multipliers['attack']! * 1.5;
    if (lowerItem == 'choice-specs') multipliers['special-attack'] = multipliers['special-attack']! * 1.5;
    if (lowerItem == 'choice-scarf') multipliers['speed'] = multipliers['speed']! * 1.5;
    if (lowerItem == 'assault-vest') multipliers['special-defense'] = multipliers['special-defense']! * 1.5;
    if (lowerItem == 'eviolite') {
      multipliers['defense'] = multipliers['defense']! * 1.5;
      multipliers['special-defense'] = multipliers['special-defense']! * 1.5;
    }

    final lowerPokeName = pokemon.name.toLowerCase();
    if (lowerItem == 'light-ball' && lowerPokeName.contains('pikachu')) {
      multipliers['attack'] = multipliers['attack']! * 2.0;
      multipliers['special-attack'] = multipliers['special-attack']! * 2.0;
    }
    if (lowerItem == 'thick-club' &&
        (lowerPokeName.contains('cubone') || lowerPokeName.contains('marowak'))) {
      multipliers['attack'] = multipliers['attack']! * 2.0;
    }
    if (lowerItem == 'deep-sea-tooth' && lowerPokeName.contains('clamperl')) {
      multipliers['special-attack'] = multipliers['special-attack']! * 2.0;
    }
    if (lowerItem == 'deep-sea-scale' && lowerPokeName.contains('clamperl')) {
      multipliers['special-defense'] = multipliers['special-defense']! * 2.0;
    }

    return multipliers;
  }
}
