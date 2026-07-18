import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../services/update_service.dart';
import '../services/poke_api_service.dart';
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
        if (kIsWeb) {
          return Image.network(
            customMon.artworkUrl,
            width: width,
            height: height,
            fit: fit,
            errorBuilder: _buildFallback,
          );
        } else if (customMon.artworkUrl.startsWith('http://') || customMon.artworkUrl.startsWith('https://')) {
          return CachedNetworkImage(
            imageUrl: customMon.artworkUrl,
            width: width,
            height: height,
            fit: fit,
            memCacheWidth: null,
            memCacheHeight: null,
            placeholder: (context, url) => SizedBox(
              width: width,
              height: height,
              child: const Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
            errorWidget: (context, url, error) => _buildFallback(context, error, null),
          );
        } else {
          final file = File(customMon.artworkUrl);
          if (file.existsSync()) {
            return Image.file(
              file,
              width: width,
              height: height,
              fit: fit,
              cacheWidth: null,
              cacheHeight: null,
              errorBuilder: _buildFallback,
            );
          }
        }
      }
      return _buildFallback(context, 'No custom image available', null);
    }

    final speciesId = PokeApiService.getSpeciesIdForVariety(pokemonId);

    final localFile = UpdateService.getLocalImageSync(pokemonId);
    if (localFile != null) {
      return Image.file(
        localFile,
        width: width,
        height: height,
        fit: fit,
        cacheWidth: (!kIsWeb && !useArtwork) ? 150 : null,
        cacheHeight: (!kIsWeb && !useArtwork) ? 150 : null,
        errorBuilder: (context, error, stackTrace) => _buildNativeFallback(context, speciesId),
      );
    }
    return _buildNativeFallback(context, speciesId);
  }

  Widget _buildNativeFallback(BuildContext context, int speciesId) {
    if (speciesId != pokemonId) {
      final localFile = UpdateService.getLocalImageSync(speciesId);
      if (localFile != null) {
        return Image.file(
          localFile,
          width: width,
          height: height,
          fit: fit,
          cacheWidth: (!kIsWeb && !useArtwork) ? 150 : null,
          cacheHeight: (!kIsWeb && !useArtwork) ? 150 : null,
          errorBuilder: (context, error, stackTrace) => _buildNetworkFallback(context, speciesId),
        );
      }
    }
    return _buildNetworkFallback(context, speciesId);
  }

  Widget _buildNetworkFallback(BuildContext context, int speciesId) {
    final imgUrl = 'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/$pokemonId.png';
    final fallbackUrl = 'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/$speciesId.png';

    return CachedNetworkImage(
      imageUrl: imgUrl,
      width: width,
      height: height,
      fit: fit,
      memCacheWidth: (!kIsWeb && !useArtwork) ? 150 : null,
      memCacheHeight: (!kIsWeb && !useArtwork) ? 150 : null,
      placeholder: (context, url) => SizedBox(
        width: width,
        height: height,
        child: const Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
      errorWidget: (context, url, error) {
        if (speciesId != pokemonId) {
          return CachedNetworkImage(
            imageUrl: fallbackUrl,
            width: width,
            height: height,
            fit: fit,
            memCacheWidth: (!kIsWeb && !useArtwork) ? 150 : null,
            memCacheHeight: (!kIsWeb && !useArtwork) ? 150 : null,
            placeholder: (context, url) => SizedBox(
              width: width,
              height: height,
              child: const Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
            errorWidget: (context, url, error) => Image.asset(
              'assets/images/pokemon/$pokemonId.png',
              width: width,
              height: height,
              fit: fit,
              cacheWidth: (!kIsWeb && !useArtwork) ? 150 : null,
              cacheHeight: (!kIsWeb && !useArtwork) ? 150 : null,
              errorBuilder: (context, error, stackTrace) => Image.asset(
                'assets/images/pokemon/$speciesId.png',
                width: width,
                height: height,
                fit: fit,
                cacheWidth: (!kIsWeb && !useArtwork) ? 150 : null,
                cacheHeight: (!kIsWeb && !useArtwork) ? 150 : null,
                errorBuilder: _buildFallback,
              ),
            ),
          );
        }
        return Image.asset(
          'assets/images/pokemon/$pokemonId.png',
          width: width,
          height: height,
          fit: fit,
          cacheWidth: (!kIsWeb && !useArtwork) ? 150 : null,
          cacheHeight: (!kIsWeb && !useArtwork) ? 150 : null,
          errorBuilder: _buildFallback,
        );
      },
    );
  }

  Widget _buildFallback(BuildContext context, Object error, StackTrace? stackTrace) {
    return Icon(
      Icons.catching_pokemon,
      size: (width ?? 60) * 0.7,
      color: Colors.grey[700],
    );
  }
}
