String formatPokemonName(String name) {
  if (name.isEmpty) return name;
  String lower = name.toLowerCase();
  
  // Handle Mega and Primal
  String megaPrimalPrefix = '';
  String megaPrimalSuffix = '';
  if (lower.contains('-mega-')) {
    megaPrimalPrefix = 'Mega';
    final parts = lower.split('-mega-');
    lower = parts[0];
    if (parts.length > 1) {
      megaPrimalSuffix = parts[1];
    }
  } else if (lower.endsWith('-mega')) {
    megaPrimalPrefix = 'Mega';
    lower = lower.substring(0, lower.length - 5);
  } else if (lower.endsWith('-primal')) {
    megaPrimalPrefix = 'Primal';
    lower = lower.substring(0, lower.length - 7);
  }
  
  String region = '';
  String baseName = lower;
  
  if (lower.endsWith('-alola')) {
    region = 'Alolan';
    baseName = lower.substring(0, lower.length - 6);
  } else if (lower.endsWith('-galar')) {
    region = 'Galarian';
    baseName = lower.substring(0, lower.length - 6);
  } else if (lower.endsWith('-hisui')) {
    region = 'Hisuian';
    baseName = lower.substring(0, lower.length - 6);
  } else if (lower.endsWith('-paldea')) {
    region = 'Paldean';
    baseName = lower.substring(0, lower.length - 7);
  } else if (lower.endsWith('-origin')) {
    region = 'Origin';
    baseName = lower.substring(0, lower.length - 7);
  }
  
  final formattedBase = baseName.split('-').map((w) {
    if (w.isEmpty) return '';
    return w[0].toUpperCase() + w.substring(1);
  }).join(' ');
  
  String result = formattedBase;
  if (region.isNotEmpty) {
    result = '$region $result';
  }
  
  if (megaPrimalPrefix.isNotEmpty) {
    if (megaPrimalSuffix.isNotEmpty) {
      result = '$megaPrimalPrefix $result ${megaPrimalSuffix.toUpperCase()}';
    } else {
      result = '$megaPrimalPrefix $result';
    }
  }
  
  return result;
}

String formatGeneralName(String name) {
  if (name.isEmpty) return name;
  return name
      .split('-')
      .map((w) => w.isEmpty ? '' : w[0].toUpperCase() + w.substring(1))
      .join(' ');
}

/// Normalizes a Pokémon display or raw name into a consistent lowercase slug
/// for cross-referencing official entries and custom Fakemon.
String normalizePokemonSlug(String name) {
  return name
      .toLowerCase()
      .trim()
      .replaceAll(RegExp(r'\s+'), '-')
      .replaceAll('.', '')
      .replaceAll("'", '');
}
