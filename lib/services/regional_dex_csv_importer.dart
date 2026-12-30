import '../models/pokemon.dart';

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

    // Build lookup of official base Pokémon by National Dex ID.
    final officialById = <int, PokemonListItem>{};
    for (final p in officialPokemonList) {
      if (p.id > 0 && p.id <= 1025) {
        officialById[p.id] = p;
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

      final official = officialById[parsedId];
      if (official == null) {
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
      final rawNorm = _normalizeName(official.name);
      final formattedNorm = _normalizeName(formatPokemonName(official.name));

      if (inputNorm.isEmpty ||
          (inputNorm != rawNorm && inputNorm != formattedNorm)) {
        errors.add(
          CsvImportError(
            rowNumber: rowNumber,
            message:
                'ID $parsedId is "${formatPokemonName(official.name)}", not "$nameText".',
          ),
        );
        continue;
      }

      // Duplicates within the CSV or entries already in the dex are ignored.
      if (!seenInCsv.add(parsedId)) {
        skippedDuplicates++;
        continue;
      }
      if (existingDexIds.contains(parsedId)) {
        skippedAlreadyInDex++;
        continue;
      }

      idsToInsert.add(parsedId);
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
