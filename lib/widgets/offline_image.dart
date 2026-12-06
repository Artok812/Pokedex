import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../services/update_service.dart';
import '../services/fakemon_storage_service.dart';
import '../services/poke_api_service.dart';

class OfflineImage extends StatelessWidget {
  final int pokemonId;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final bool useArtwork;

  const OfflineImage({
    super.key,
    required this.pokemonId,
    this.width,
    this.height,
    this.fit,
    this.useArtwork = false,
  });

  @override
  Widget build(BuildContext context) {
    if (pokemonId < 0) {
      final customMon = FakemonStorageService.getFakemon(pokemonId);
      if (customMon != null && customMon.artworkUrl.isNotEmpty) {
        if (customMon.artworkUrl.startsWith('http://') || customMon.artworkUrl.startsWith('https://')) {
          return CachedNetworkImage(
            imageUrl: customMon.artworkUrl,
            width: width,
            height: height,
            fit: fit,
            memCacheWidth: useArtwork ? null : 150,
            memCacheHeight: useArtwork ? null : 150,
            placeholder: (context, url) => _buildPlaceholder(),
            errorWidget: (context, url, error) => _buildErrorExclamation(),
          );
        } else if (!kIsWeb) {
          final file = File(customMon.artworkUrl);
          if (file.existsSync()) {
            return Image.file(
              file,
              width: width,
              height: height,
              fit: fit,
              cacheWidth: useArtwork ? null : 150,
              cacheHeight: useArtwork ? null : 150,
              errorBuilder: (context, error, stackTrace) => _buildErrorExclamation(),
            );
          }
        }
      }
      return _buildErrorExclamation();
    }

    // =========================================================================
    // ARCHITECTURAL DECISION: 100% Offline-First Asset Strategy & Variety Handling
    // -------------------------------------------------------------------------
    // 1. All 1,025 low-resolution sprites are pre-packaged directly in the APK
    //    (assets/images/pokemon/$id.png). For list views, grids, team cards,
    //    and evolution chains (!useArtwork), we load from bundled assets directly
    //    with ZERO network calls, zero latency, and zero internet requirement.
    //
    // 2. High-resolution official artwork (useArtwork == true) and forms/varieties
    //    (id > 10000) are fetched on-demand from the PokéAPI CDN via CachedNetworkImage.
    //    Base Pokémon use their low-res asset as an instant placeholder.
    //    Varieties use their base species sprite as placeholder.
    //    Under NO circumstances may placeholders or errorWidgets recurse into
    //    high-res artwork or asset builders.
    // =========================================================================

    // Varieties (id > 10000) have no bundled asset of their own; load network artwork
    // with the base species low-res sprite as an instantaneous offline placeholder.
    if (pokemonId > 10000) {
      return _buildVarietyArtwork(context, pokemonId);
    }

    if (!useArtwork) {
      return _buildBaseAssetImage(context, pokemonId);
    }

    return _buildBaseHighResArtwork(context, pokemonId);
  }

  /// Builds the local downloaded or bundled sprite for base Pokémon (id <= 10000).
  Widget _buildBaseAssetImage(BuildContext context, int id) {
    if (!kIsWeb) {
      final localFile = UpdateService.getLocalImageSync(id);
      if (localFile != null) {
        return Image.file(
          localFile,
          width: width,
          height: height,
          fit: fit,
          cacheWidth: 150,
          cacheHeight: 150,
          errorBuilder: (context, error, stackTrace) => _buildBundledAsset(context, id),
        );
      }
    }
    return _buildBundledAsset(context, id);
  }

  /// Loads bundled asset for base Pokémon. If missing, falls back to network artwork
  /// WITHOUT cyclic asset placeholder.
  Widget _buildBundledAsset(BuildContext context, int id) {
    return Image.asset(
      'assets/images/pokemon/$id.png',
      width: width,
      height: height,
      fit: fit,
      cacheWidth: 150,
      cacheHeight: 150,
      errorBuilder: (context, error, stackTrace) {
        // Fallback to network with NO asset callback (breaks any possible cycle)
        return _buildDirectNetworkArtwork(context, id);
      },
    );
  }

  /// Builds high-res artwork for base Pokémon (id <= 10000), using the bundled
  /// asset as the instant placeholder and offline fallback.
  Widget _buildBaseHighResArtwork(BuildContext context, int id) {
    final imgUrl =
        'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/$id.png';

    return CachedNetworkImage(
      imageUrl: imgUrl,
      width: width,
      height: height,
      fit: fit,
      memCacheWidth: useArtwork ? null : 150,
      memCacheHeight: useArtwork ? null : 150,
      placeholder: (context, url) => Image.asset(
        'assets/images/pokemon/$id.png',
        width: width,
        height: height,
        fit: fit,
        cacheWidth: 150,
        cacheHeight: 150,
        errorBuilder: (_, __, ___) => _buildPlaceholder(),
      ),
      errorWidget: (context, url, error) => Image.asset(
        'assets/images/pokemon/$id.png',
        width: width,
        height: height,
        fit: fit,
        cacheWidth: 150,
        cacheHeight: 150,
        errorBuilder: (_, __, ___) => _buildErrorExclamation(),
      ),
    );
  }

  /// Builds network artwork for varieties (id > 10000), using the base species
  /// sprite as instant placeholder and offline fallback.
  Widget _buildVarietyArtwork(BuildContext context, int varietyId) {
    final speciesId = PokeApiService.getSpeciesIdForVariety(varietyId);
    final imgUrl =
        'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/$varietyId.png';

    Widget baseSpriteFallback(bool isError) {
      if (speciesId > 0 && speciesId <= 1025) {
        return Image.asset(
          'assets/images/pokemon/$speciesId.png',
          width: width,
          height: height,
          fit: fit,
          cacheWidth: 150,
          cacheHeight: 150,
          errorBuilder: (_, __, ___) => isError ? _buildErrorExclamation() : _buildPlaceholder(),
        );
      }
      return isError ? _buildErrorExclamation() : _buildPlaceholder();
    }

    return CachedNetworkImage(
      imageUrl: imgUrl,
      width: width,
      height: height,
      fit: fit,
      memCacheWidth: useArtwork ? null : 150,
      memCacheHeight: useArtwork ? null : 150,
      placeholder: (context, url) => baseSpriteFallback(false),
      errorWidget: (context, url, error) => baseSpriteFallback(true),
    );
  }

  /// Direct network artwork loader with simple placeholder and error indicators (no asset delegation).
  Widget _buildDirectNetworkArtwork(BuildContext context, int id) {
    final imgUrl =
        'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/$id.png';

    return CachedNetworkImage(
      imageUrl: imgUrl,
      width: width,
      height: height,
      fit: fit,
      memCacheWidth: useArtwork ? null : 150,
      memCacheHeight: useArtwork ? null : 150,
      placeholder: (context, url) => _buildPlaceholder(),
      errorWidget: (context, url, error) => _buildErrorExclamation(),
    );
  }

  Widget _buildPlaceholder() {
    return SizedBox(
      width: width,
      height: height,
      child: const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }

  Widget _buildErrorExclamation() {
    final side = (width != null && height != null)
        ? (width! < height! ? width! : height!)
        : (width ?? height ?? 60.0);
    final iconSize = (side * 0.75).clamp(18.0, 120.0);

    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5), width: 1.5),
      ),
      child: Icon(
        Icons.priority_high_rounded,
        size: iconSize,
        color: Colors.redAccent,
      ),
    );
  }
}
