import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../services/update_service.dart';
import '../services/fakemon_storage_service.dart';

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

    // 1. Try local downloaded file for EXACT pokemonId
    if (!kIsWeb) {
      final localFile = UpdateService.getLocalImageSync(pokemonId);
      if (localFile != null) {
        return Image.file(
          localFile,
          width: width,
          height: height,
          fit: fit,
          cacheWidth: useArtwork ? null : 150,
          cacheHeight: useArtwork ? null : 150,
          errorBuilder: (context, error, stackTrace) => _buildNetworkOrAsset(context, pokemonId),
        );
      }
    }

    // 2. Try network or bundled asset for EXACT pokemonId
    return _buildNetworkOrAsset(context, pokemonId);
  }

  Widget _buildNetworkOrAsset(BuildContext context, int id) {
    final imgUrl = 'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/$id.png';

    return CachedNetworkImage(
      imageUrl: imgUrl,
      width: width,
      height: height,
      fit: fit,
      memCacheWidth: useArtwork ? null : 150,
      memCacheHeight: useArtwork ? null : 150,
      placeholder: (context, url) => _buildPlaceholder(),
      errorWidget: (context, url, error) {
        // Try local asset for exact id
        return Image.asset(
          'assets/images/pokemon/$id.png',
          width: width,
          height: height,
          fit: fit,
          cacheWidth: useArtwork ? null : 150,
          cacheHeight: useArtwork ? null : 150,
          errorBuilder: (context, error, stackTrace) {
            // NEVER EVER show the wrong image! Show a giant red ! icon so issues are immediately spottable.
            return _buildErrorExclamation();
          },
        );
      },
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
