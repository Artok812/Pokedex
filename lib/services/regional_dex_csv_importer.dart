import '../models/pokemon.dart';
import 'poke_api_service.dart';

class CsvImportError {
  final int rowNumber;
  final String message;

  const CsvImportError({required this.rowNumber, required this.message});

  @override
  String toString() => 'Row $rowNumber: $message';
}

class CsvImportResult {
  final List<int> idsToInsert;
  final int skippedDuplicates;
  final int skippedAlreadyInDex;
  final List<CsvImportError> errors;

  const CsvImportResult({
    required this.idsToInsert,
    required this.skippedDuplicates,
    required this.skippedAlreadyInDex,
    required this.errors,
  });

  bool get isSuccess => errors.isEmpty;
}

class RegionalDexCsvImporter {
  static String _normalizeName(String raw) {
    return raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  /// Parses a single CSV line supporting basic double-quoted fields.
  static List<String> _parseCsvLine(String line) {
    final fields = <String>[];
    final buf = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buf.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == ',' && !inQuotes) {
        fields.add(buf.toString().trim());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    fields.add(buf.toString().trim());
    return fields;
  }

  /// Validates every row strictly. If ANY error exists, [idsToInsert] is empty
  /// so the caller rejects the entire import atomically.
  static CsvImportResult validateAndParse({
    required String csvContent,
    required List<PokemonListItem> officialPokemonList,
    required Set<int> existingDexIds,
  }) {
    // Strip UTF-8 BOM if present.
    var content = csvContent;
    if (content.startsWith('\uFEFF')) {
      content = content.substring(1);
    }

    // Build lookup maps supporting both base National Dex IDs (1..1025) and
    // variety IDs (10001+, including official Mega Evolutions & regional forms).
    final officialById = <int, PokemonListItem>{};
    final officialBySpeciesId = <int, List<PokemonListItem>>{};
    for (final p in officialPokemonList) {
      if (p.id <= 0) continue;
      officialById[p.id] = p;
      final speciesId = PokeApiService.getSpeciesIdForVariety(p.id);
      if (speciesId > 0) {
        officialBySpeciesId.putIfAbsent(speciesId, () => []).add(p);
      }
      officialBySpeciesId.putIfAbsent(p.id, () => []);
      if (!officialBySpeciesId[p.id]!.any((e) => e.id == p.id)) {
        officialBySpeciesId[p.id]!.add(p);
      }
    }

    final lines = content.split(RegExp(r'\r?\n'));
    final errors = <CsvImportError>[];
    final idsToInsert = <int>[];
    final seenInCsv = <int>{};
    int skippedDuplicates = 0;
    int skippedAlreadyInDex = 0;
    bool checkedHeader = false;

    for (int i = 0; i < lines.length; i++) {
      final rowNumber = i + 1;
      final rawLine = lines[i].trim();
      if (rawLine.isEmpty) continue;

      final cols = _parseCsvLine(rawLine);

      // Skip optional header row on the first non-empty line.
      if (!checkedHeader) {
        checkedHeader = true;
        final col0Lower = cols[0].toLowerCase().replaceAll(RegExp(r'[\s_-]'), '');
        if (col0Lower == 'nationaldexid' ||
            col0Lower == 'dexid' ||
            col0Lower == 'id' ||
            col0Lower == 'natid' ||
            col0Lower == 'nationalid') {
          continue;
        }
      }

      if (cols.length != 2) {
        errors.add(
          CsvImportError(
            rowNumber: rowNumber,
            message:
                'Expected 2 columns (national_dex_id, name), found ${cols.length}.',
          ),
        );
        continue;
      }

      final idText = cols[0].trim();
      final nameText = cols[1].trim();
      final parsedId = int.tryParse(idText);

      if (parsedId == null || parsedId <= 0) {
        errors.add(
          CsvImportError(
            rowNumber: rowNumber,
            message: 'Invalid national_dex_id "$idText".',
          ),
        );
        continue;
      }

      final candidates = <PokemonListItem>[];
      final seenCandidateIds = <int>{};
      final direct = officialById[parsedId];
      if (direct != null && seenCandidateIds.add(direct.id)) {
        candidates.add(direct);
      }
      final bySpecies = officialBySpeciesId[parsedId];
      if (bySpecies != null) {
        for (final v in bySpecies) {
          if (seenCandidateIds.add(v.id)) {
            candidates.add(v);
          }
        }
      }

      if (candidates.isEmpty) {
        errors.add(
          CsvImportError(
            rowNumber: rowNumber,
            message:
                'National Dex ID $parsedId does not exist in official Pokémon list.',
          ),
        );
        continue;
      }

      final inputNorm = _normalizeName(nameText);
      PokemonListItem? matched;
      if (inputNorm.isNotEmpty) {
        for (final candidate in candidates) {
          final rawNorm = _normalizeName(candidate.name);
          final formattedNorm = _normalizeName(formatPokemonName(candidate.name));
          if (inputNorm == rawNorm || inputNorm == formattedNorm) {
            matched = candidate;
            break;
          }
        }
      }

      if (matched == null) {
        final expectedLabel = direct != null
            ? formatPokemonName(direct.name)
            : formatPokemonName(candidates.first.name);
        errors.add(
          CsvImportError(
            rowNumber: rowNumber,
            message: candidates.length > 1
                ? 'ID $parsedId has no form named "$nameText" (e.g. "$expectedLabel").'
                : 'ID $parsedId is "$expectedLabel", not "$nameText".',
          ),
        );
        continue;
      }

      final matchedId = matched.id;

      // Duplicates within the CSV or entries already in the dex are ignored.
      if (!seenInCsv.add(matchedId)) {
        skippedDuplicates++;
        continue;
      }
      if (existingDexIds.contains(matchedId)) {
        skippedAlreadyInDex++;
        continue;
      }

      idsToInsert.add(matchedId);
    }

    if (errors.isNotEmpty) {
      return CsvImportResult(
        idsToInsert: const [],
        skippedDuplicates: 0,
        skippedAlreadyInDex: 0,
        errors: errors,
      );
    }

    return CsvImportResult(
      idsToInsert: idsToInsert,
      skippedDuplicates: skippedDuplicates,
      skippedAlreadyInDex: skippedAlreadyInDex,
      errors: const [],
    );
  }
}
