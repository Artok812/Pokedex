import 'dart:convert';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

const List<String> kOfficialHiveBoxes = [
  'pokedex_pokemon',
  'pokedex_species',
  'pokedex_evolution_chains',
  'pokedex_abilities',
  'pokedex_moves_detail',
  'pokedex_items_detail',
  'pokedex_metadata',
];

const String kDefaultDownloadUrl =
    'https://github.com/Artok812/Pokedex/releases/latest/download/pokedex_hive.zip';

/// Packages only the official `pokedex_*.hive` files from `assets/hive/`
/// into `release_assets/pokedex_hive.zip` alongside `release_assets/version.json`.
///
/// Usage:
///   dart run scripts/package_hive_snapshot.dart
///   dart run scripts/package_hive_snapshot.dart --version 2027.01.01
Future<void> main(List<String> args) async {
  final hiveDir = Directory('assets/hive');
  if (!await hiveDir.exists()) {
    stderr.writeln('Error: assets/hive does not exist. Run compile_hive_db.dart first.');
    exit(1);
  }

  // Optional --version override
  String? customVersion;
  for (int i = 0; i < args.length; i++) {
    if (args[i] == '--version' && i + 1 < args.length) {
      customVersion = args[i + 1].trim();
    }
  }

  final now = DateTime.now().toUtc();
  final version = customVersion?.isNotEmpty == true
      ? customVersion!
      : '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  final build = int.parse(
    '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}${now.hour.toString().padLeft(2, '0')}',
  );

  final outDir = Directory('release_assets');
  if (!await outDir.exists()) {
    await outDir.create(recursive: true);
  }

  final zipPath = p.join(outDir.path, 'pokedex_hive.zip');
  final zipFile = File(zipPath);
  if (await zipFile.exists()) {
    await zipFile.delete();
  }

  final encoder = ZipFileEncoder();
  encoder.create(zipPath);

  int included = 0;
  for (final boxName in kOfficialHiveBoxes) {
    final file = File(p.join(hiveDir.path, '$boxName.hive'));
    if (!await file.exists()) {
      stderr.writeln('Warning: missing ${file.path}, skipping.');
      continue;
    }
    await encoder.addFile(file, '$boxName.hive');
    included++;
    stdout.writeln('  + $boxName.hive (${await file.length()} bytes)');
  }
  await encoder.close();

  if (included == 0) {
    stderr.writeln('Error: no official Hive box files found in assets/hive/.');
    exit(1);
  }

  final zipBytes = await zipFile.readAsBytes();
  final digest = sha256.convert(zipBytes).toString();
  final manifest = {
    'version': version,
    'build': build,
    'archive': 'pokedex_hive.zip',
    'download_url': kDefaultDownloadUrl,
    'sha256': digest,
    'size_bytes': zipBytes.length,
    'boxes': included,
    'generated_at': now.toIso8601String(),
  };

  final versionFile = File(p.join(outDir.path, 'version.json'));
  await versionFile.writeAsString(
    const JsonEncoder.withIndent('  ').convert(manifest),
  );

  final sizeMb = (zipBytes.length / (1024 * 1024)).toStringAsFixed(2);
  stdout.writeln('');
  stdout.writeln('Created release_assets/pokedex_hive.zip ($sizeMb MB, $included boxes)');
  stdout.writeln('Created release_assets/version.json (version: $version, build: $build)');
  stdout.writeln('SHA-256: $digest');
  stdout.writeln('');
  stdout.writeln('Upload both files to a GitHub Release on Artok812/Pokedex.');
}
