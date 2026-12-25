import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import '../../models/pokemon.dart';
import '../../utils/app_colors.dart';

class PokemonImageViewerDialog extends StatefulWidget {
  final Pokemon pokemon;
  final Widget imageWidget;
  final bool isShinyAvailable;
  final String normalUrl;
  final String shinyUrl;
  final List<String> allImages;
  final List<String> fakeShinyImages;
  final bool includeOfficialShiny;
  final int officialShinyIndex;
  final Widget Function(String) buildImageWidget;

  const PokemonImageViewerDialog({
    super.key,
    required this.pokemon,
    required this.imageWidget,
    required this.isShinyAvailable,
    required this.normalUrl,
    required this.shinyUrl,
    required this.allImages,
    this.fakeShinyImages = const [],
    this.includeOfficialShiny = true,
    this.officialShinyIndex = 0,
    required this.buildImageWidget,
  });

  @override
  State<PokemonImageViewerDialog> createState() =>
      _PokemonImageViewerDialogState();
}

class _ViewerSlide {
  final String label;
  final String source;
  final bool isOfficialShiny;
  final bool isFakeShiny;
  final bool isNormal;

  const _ViewerSlide({
    required this.label,
    required this.source,
    this.isOfficialShiny = false,
    this.isFakeShiny = false,
    this.isNormal = false,
  });
}

class _PokemonImageViewerDialogState extends State<PokemonImageViewerDialog> {
  String _activeArt = 'normal';
  int _currentImageIndex = 0;
  bool _isDownloading = false;
  late PageController _dialogPageController;

  bool get _hasFakeShinyMode =>
      !widget.pokemon.isCustom &&
      (widget.fakeShinyImages.isNotEmpty || !widget.includeOfficialShiny);

  List<_ViewerSlide> get _fakeShinySlides {
    final slides = <_ViewerSlide>[
      _ViewerSlide(
        label: 'NORMAL',
        source: widget.normalUrl,
        isNormal: true,
      ),
    ];

    final shinySlides = <_ViewerSlide>[];
    for (int i = 0; i < widget.fakeShinyImages.length; i++) {
      shinySlides.add(
        _ViewerSlide(
          label: widget.fakeShinyImages.length == 1
              ? '✨ FAKE SHINY'
              : '✨ FAKE SHINY ${i + 1}',
          source: widget.fakeShinyImages[i],
          isFakeShiny: true,
        ),
      );
    }

    if (widget.includeOfficialShiny) {
      final insertAt = widget.officialShinyIndex.clamp(0, shinySlides.length);
      shinySlides.insert(
        insertAt,
        _ViewerSlide(
          label: '✨ OFFICIAL SHINY',
          source: widget.shinyUrl,
          isOfficialShiny: true,
        ),
      );
    }

    slides.addAll(shinySlides);
    return slides;
  }

  @override
  void initState() {
    super.initState();
    _dialogPageController = PageController(initialPage: 0);
  }

  @override
  void dispose() {
    _dialogPageController.dispose();
    super.dispose();
  }

  String _currentImageSource() {
    if (_hasFakeShinyMode) {
      final slides = _fakeShinySlides;
      if (slides.isNotEmpty) {
        final idx = _currentImageIndex.clamp(0, slides.length - 1);
        return slides[idx].source;
      }
      return widget.normalUrl;
    }
    if (widget.pokemon.isCustom && widget.allImages.isNotEmpty) {
      return widget.allImages[_currentImageIndex];
    }
    if (widget.pokemon.isCustom) {
      return widget.normalUrl;
    }
    return _activeArt == 'shiny' ? widget.shinyUrl : widget.normalUrl;
  }

  String _buildDownloadFileName(String source) {
    final safeName = widget.pokemon.displayName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final baseName = safeName.isEmpty ? 'pokemon_${widget.pokemon.id}' : safeName;

    String ext = '.png';
    if (source.startsWith('http://') || source.startsWith('https://')) {
      final parsedExt = p.extension(Uri.parse(source).path).toLowerCase();
      if (parsedExt.isNotEmpty) ext = parsedExt;
    } else {
      final parsedExt = p.extension(source).toLowerCase();
      if (parsedExt.isNotEmpty) ext = parsedExt;
    }

    if (_hasFakeShinyMode) {
      final slides = _fakeShinySlides;
      final idx = _currentImageIndex.clamp(0, slides.length - 1);
      final slide = slides[idx];
      if (slide.isOfficialShiny) return '${baseName}_shiny$ext';
      if (slide.isFakeShiny) {
        return widget.fakeShinyImages.length > 1
            ? '${baseName}_fake_shiny_$idx$ext'
            : '${baseName}_fake_shiny$ext';
      }
      return '$baseName$ext';
    }
    if (widget.pokemon.isCustom) {
      if (widget.allImages.length > 1) {
        return '${baseName}_${_currentImageIndex + 1}$ext';
      }
      return '$baseName$ext';
    }
    return _activeArt == 'shiny' ? '${baseName}_shiny$ext' : '$baseName$ext';
  }

  Future<void> _downloadCurrentImage() async {
    if (_isDownloading) return;
    final source = _currentImageSource().trim();
    if (source.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No image available to download.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _isDownloading = true);
    try {
      Uint8List bytes;
      if (source.startsWith('http://') || source.startsWith('https://')) {
        final response = await http.get(Uri.parse(source));
        if (response.statusCode != 200) {
          throw Exception('HTTP ${response.statusCode}');
        }
        bytes = response.bodyBytes;
      } else {
        final file = File(source);
        if (!await file.exists()) {
          throw Exception('Image file not found on device.');
        }
        bytes = await file.readAsBytes();
      }

      final fileName = _buildDownloadFileName(source);
      final savedPath = await FilePicker.saveFile(
        dialogTitle: 'Save full-resolution image',
        fileName: fileName,
        type: FileType.image,
        bytes: bytes,
      );

      if (savedPath != null &&
          !kIsWeb &&
          !Platform.isAndroid &&
          !Platform.isIOS) {
        await File(savedPath).writeAsBytes(bytes);
      }

      if (!mounted) return;
      if (savedPath != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Saved full-res image: $fileName'),
              backgroundColor: AppColors.surface,
            ),
          );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Failed to download image: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _isDownloading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget imageWidget;
    if (widget.pokemon.isCustom) {
      imageWidget = widget.imageWidget;
    } else {
      if (_activeArt == 'normal') {
        imageWidget = widget.imageWidget;
      } else {
        imageWidget = CachedNetworkImage(
          imageUrl: widget.shinyUrl,
          fit: BoxFit.contain,
          placeholder:
              (context, url) => const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
          errorWidget:
              (context, url, error) => const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.wifi_off_rounded, color: Colors.white60, size: 64),
                  SizedBox(height: 12),
                  Text(
                    'Could not load shiny artwork',
                    style: TextStyle(color: Colors.white60, fontSize: 14),
                  ),
                ],
              ),
        );
      }
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // Full Screen Interactive Viewer
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.pop(context), // Tap outside to close
              child: Container(
                color: Colors.transparent,
                child: _hasFakeShinyMode
                    ? PageView.builder(
                        controller: _dialogPageController,
                        itemCount: _fakeShinySlides.length,
                        onPageChanged: (idx) {
                          setState(() {
                            _currentImageIndex = idx;
                          });
                        },
                        itemBuilder: (context, index) {
                          final slide = _fakeShinySlides[index];
                          final Widget slideChild;
                          if (slide.isNormal) {
                            slideChild = widget.imageWidget;
                          } else if (slide.isOfficialShiny) {
                            slideChild = CachedNetworkImage(
                              imageUrl: slide.source,
                              fit: BoxFit.contain,
                              placeholder: (context, url) => const Center(
                                child: CircularProgressIndicator(
                                  color: AppColors.primary,
                                ),
                              ),
                              errorWidget: (context, url, error) =>
                                  const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.wifi_off_rounded,
                                    color: Colors.white60,
                                    size: 64,
                                  ),
                                  SizedBox(height: 12),
                                  Text(
                                    'Could not load shiny artwork',
                                    style: TextStyle(
                                      color: Colors.white60,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          } else {
                            slideChild = widget.buildImageWidget(slide.source);
                          }
                          return Center(
                            child: InteractiveViewer(
                              minScale: 1.0,
                              maxScale: 6.0,
                              clipBehavior: Clip.none,
                              child: Hero(
                                tag: index == 0
                                    ? 'pokemon-artwork-${widget.pokemon.id}'
                                    : 'pokemon-artwork-${widget.pokemon.id}-fake-$index',
                                child: slideChild,
                              ),
                            ),
                          );
                        },
                      )
                    : widget.pokemon.isCustom && widget.allImages.isNotEmpty
                        ? PageView.builder(
                          controller: _dialogPageController,
                          itemCount: widget.allImages.length,
                          onPageChanged: (idx) {
                            setState(() {
                              _currentImageIndex = idx;
                            });
                          },
                          itemBuilder: (context, index) {
                            return Center(
                              child: InteractiveViewer(
                                minScale: 1.0,
                                maxScale: 6.0,
                                clipBehavior: Clip.none,
                                child: Hero(
                                  tag:
                                      index == 0
                                          ? 'pokemon-artwork-${widget.pokemon.id}'
                                          : 'pokemon-artwork-${widget.pokemon.id}-$index',
                                  child: widget.buildImageWidget(
                                    widget.allImages[index],
                                  ),
                                ),
                              ),
                            );
                          },
                        )
                        : Center(
                          child: InteractiveViewer(
                            minScale: 1.0,
                            maxScale: 6.0,
                            clipBehavior: Clip.none,
                            child: Hero(
                              tag: 'pokemon-artwork-${widget.pokemon.id}',
                              child: imageWidget,
                            ),
                          ),
                        ),
              ),
            ),
          ),
          // Download & Close buttons at top
          Positioned(
            top: MediaQuery.of(context).padding.top + 16,
            right: 16,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Download full-res image',
                  icon: _isDownloading
                      ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                      : const Icon(
                        Icons.download_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                  onPressed: _isDownloading ? null : _downloadCurrentImage,
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(
                    Icons.close_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          // Bottom Controls (Normal / Shiny toggles, fake shiny slides, or custom image counts)
          Positioned(
            bottom: MediaQuery.of(context).padding.bottom + 24,
            left: 24,
            right: 24,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_hasFakeShinyMode) ...[
                  Builder(builder: (context) {
                    final slides = _fakeShinySlides;
                    final currentIdx =
                        _currentImageIndex.clamp(0, slides.length - 1);
                    final activeSlide = slides[currentIdx];
                    final Color activeAccent = activeSlide.isNormal
                        ? AppColors.primary
                        : activeSlide.isOfficialShiny
                            ? const Color(0xFFFFD600)
                            : const Color(0xFFE040FB);

                    void goTo(int target) {
                      if (target < 0 || target >= slides.length) return;
                      setState(() => _currentImageIndex = target);
                      _dialogPageController.animateToPage(
                        target,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                      );
                    }

                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.chevron_left_rounded),
                                color: currentIdx > 0
                                    ? Colors.white
                                    : Colors.white24,
                                onPressed: currentIdx > 0
                                    ? () => goTo(currentIdx - 1)
                                    : null,
                                visualDensity: VisualDensity.compact,
                              ),
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      activeSlide.label,
                                      textAlign: TextAlign.center,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: activeAccent,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${currentIdx + 1} / ${slides.length}',
                                      style: const TextStyle(
                                        color: Colors.white54,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.chevron_right_rounded),
                                color: currentIdx < slides.length - 1
                                    ? Colors.white
                                    : Colors.white24,
                                onPressed: currentIdx < slides.length - 1
                                    ? () => goTo(currentIdx + 1)
                                    : null,
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 6,
                            runSpacing: 6,
                            children: List.generate(slides.length, (i) {
                              final slide = slides[i];
                              final selected = i == currentIdx;
                              final Color dotColor = slide.isNormal
                                  ? AppColors.primary
                                  : slide.isOfficialShiny
                                      ? const Color(0xFFFFD600)
                                      : const Color(0xFFE040FB);
                              return GestureDetector(
                                onTap: () => goTo(i),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  width: selected ? 24 : 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? dotColor
                                        : dotColor.withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                    );
                  }),
                ] else if (widget.isShinyAvailable) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      height: 54,
                      padding: const EdgeInsets.all(4),
                      color: Colors.black.withValues(alpha: 0.6),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                setState(() {
                                  _activeArt = 'normal';
                                });
                              },
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color:
                                      _activeArt == 'normal'
                                          ? AppColors.primary
                                          : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  'NORMAL FORM',
                                  style: TextStyle(
                                    color:
                                        _activeArt == 'normal'
                                            ? Colors.black
                                            : Colors.white70,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                setState(() {
                                  _activeArt = 'shiny';
                                });
                              },
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color:
                                      _activeArt == 'shiny'
                                          ? const Color(0xFFFFD600)
                                          : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '✨ SHINY FORM',
                                  style: TextStyle(
                                    color:
                                        _activeArt == 'shiny'
                                            ? Colors.black
                                            : Colors.white70,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ] else ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                      color: Colors.black.withValues(alpha: 0.6),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.auto_awesome_rounded,
                                color: Colors.blueAccent,
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                widget.allImages.length > 1
                                    ? 'Image ${_currentImageIndex + 1} of ${widget.allImages.length}'
                                    : 'Custom Imagination Pokémon',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          if (widget.allImages.length > 1) ...[
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(
                                widget.allImages.length,
                                (index) => Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color:
                                        _currentImageIndex == index
                                            ? Colors.white
                                            : Colors.white24,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
