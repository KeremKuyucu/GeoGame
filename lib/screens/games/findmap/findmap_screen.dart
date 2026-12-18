import 'dart:math';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:vector_math/vector_math_64.dart' as vector;
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/models/countries.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/services/localization_service.dart';
import 'package:geogame/widgets/game_widgets.dart';

import 'package:geogame/screens/games/findmap/findmap_controller.dart';

class FindMapGame extends StatefulWidget {
  const FindMapGame({super.key});

  @override
  State<FindMapGame> createState() => _FindMapGameState();
}

class _FindMapGameState extends State<FindMapGame>
    with TickerProviderStateMixin {
  final FindMapGameController _controller = FindMapGameController();
  final TransformationController _transformController =
      TransformationController();

  final Size mapSize = const Size(2000, 1000);

  // Sürükleme/zoom sırasında tam ekran setState yapmamak için hafif notifier'lar
  final ValueNotifier<double> _scaleNotifier = ValueNotifier<double>(1.0);
  // scale > _vectorDetailScaleThreshold iken görünür harita dikdörtgenini tutar
  // (<= eşik iken null kalır ve statik 4000x2000 GPU texture'ı kullanılır)
  final ValueNotifier<Rect?> _detailViewportNotifier =
      ValueNotifier<Rect?>(null);

  bool _hasInitializedViewport = false;
  bool _isApplyingInitialTransform = false;
  Size? _lastViewportSize;
  double _lastFitScale = 1.0;

  // Statik dünya haritası GPU önbelleği (4000x2000, WebGL MAX_TEXTURE_SIZE <= 4096 güvenli)
  ui.Image? _cachedMapImage;
  bool? _cachedImageDarkTheme;
  bool _isBakingImage = false;
  static const double _cachePixelRatio = 2.0;
  static const double _vectorDetailScaleThreshold = 3.5;

  // Başlangıç odağı: UTC+1 / UTC+2 dilimi (Orta/Doğu Avrupa, Akdeniz, Afrika)
  static const double _initialLat = 20.0;
  static const double _initialLng = 22.5;

  late AnimationController _pulseController;
  late AnimationController _scoreController;
  bool _showHint = false;

  static const double _hitBaseRadius = 20.0; // Tıklama algılama yarıçapı

  @override
  void initState() {
    super.initState();
    _initializeGame();
    _transformController.addListener(_onTransformChanged);

    // İpucu kapalıyken 60 FPS boşuna çalışmasın; sadece _showHint == true iken başlar
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    _scoreController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
  }

  @override
  void dispose() {
    _transformController.removeListener(_onTransformChanged);
    _controller.dispose();
    _transformController.dispose();
    _scaleNotifier.dispose();
    _detailViewportNotifier.dispose();
    _pulseController.dispose();
    _scoreController.dispose();
    _cachedMapImage?.dispose();
    _cachedMapImage = null;
    super.dispose();
  }

  void _onTransformChanged() {
    if (_isApplyingInitialTransform || !mounted) return;
    final Matrix4 m = _transformController.value;
    final double newScale = m.getMaxScaleOnAxis();

    if ((newScale - _scaleNotifier.value).abs() > 0.01) {
      _scaleNotifier.value = newScale;
    }

    if (newScale > _vectorDetailScaleThreshold && _lastViewportSize != null) {
      final double tx = m.storage[12];
      final double ty = m.storage[13];
      final Rect visibleRect = Rect.fromLTRB(
        -tx / newScale,
        -ty / newScale,
        (_lastViewportSize!.width - tx) / newScale,
        (_lastViewportSize!.height - ty) / newScale,
      );
      _detailViewportNotifier.value = visibleRect;
    } else if (_detailViewportNotifier.value != null) {
      _detailViewportNotifier.value = null;
    }
  }

  void _setShowHint(bool show) {
    if (_showHint == show) return;
    _showHint = show;
    if (show) {
      _pulseController.repeat(reverse: true);
    } else {
      _pulseController.stop();
      _pulseController.value = 0.0;
    }
  }

  Future<void> _initializeGame() async {
    await _controller.initializeGame();
    if (!mounted) return;
    _controller.prepareMapMatrix(mapSize);
    setState(() {});
    _ensureBaseMapBaked(SettingsController.settings.darkTheme);
  }

  Future<void> _ensureBaseMapBaked(bool isDark) async {
    if (_controller.transformedPaths.isEmpty) return;
    if (_cachedMapImage != null && _cachedImageDarkTheme == isDark) return;
    if (_isBakingImage) return;

    _isBakingImage = true;
    try {
      final ui.PictureRecorder recorder = ui.PictureRecorder();
      final Canvas canvas = Canvas(recorder);
      canvas.scale(_cachePixelRatio, _cachePixelRatio);
      _paintStaticWorldBase(
        canvas,
        mapSize,
        _controller.combinedWorldPath,
        isDark,
      );
      final ui.Picture picture = recorder.endRecording();
      final int pixelWidth = (mapSize.width * _cachePixelRatio).round();
      final int pixelHeight = (mapSize.height * _cachePixelRatio).round();
      final ui.Image image = await picture.toImage(pixelWidth, pixelHeight);
      picture.dispose();

      if (!mounted) {
        image.dispose();
        return;
      }

      final ui.Image? oldImage = _cachedMapImage;
      setState(() {
        _cachedMapImage = image;
        _cachedImageDarkTheme = isDark;
      });
      oldImage?.dispose();
    } catch (e) {
      debugPrint('Base map image bake fallback to vector: $e');
    } finally {
      _isBakingImage = false;
    }
  }

  Matrix4 _buildInitialViewMatrix(Size viewportSize, double fitScale) {
    final double scale = max(fitScale, 1.0);
    final Offset targetPoint =
        _controller.latLngToMapOffset(_initialLat, _initialLng);

    final double scaledWidth = mapSize.width * scale;
    final double scaledHeight = mapSize.height * scale;

    final double tx = scaledWidth > viewportSize.width
        ? (viewportSize.width / 2 - targetPoint.dx * scale)
            .clamp(viewportSize.width - scaledWidth, 0.0)
        : (viewportSize.width - scaledWidth) / 2;

    final double ty = scaledHeight > viewportSize.height
        ? (viewportSize.height / 2 - targetPoint.dy * scale)
            .clamp(viewportSize.height - scaledHeight, 0.0)
        : (viewportSize.height - scaledHeight) / 2;

    return Matrix4.identity()
      ..translateByVector3(vector.Vector3(tx, ty, 0.0))
      ..scaleByVector3(vector.Vector3(scale, scale, 1.0));
  }

  void _resetToInitialView() {
    final viewportSize = _lastViewportSize;
    if (viewportSize == null) {
      _transformController.value = Matrix4.identity();
      return;
    }
    _transformController.value =
        _buildInitialViewMatrix(viewportSize, _lastFitScale);
  }

  void _onTapLocal(TapUpDetails details) {
    if (_controller.isLoading || _controller.targetCountry == null) return;

    final double currentScale = _scaleNotifier.value;

    // 1. ÖNCE MARKER KONTROLÜ (KÜÇÜK ÜLKELER)
    Country? hitCountry;

    for (var country in _controller.smallCountries) {
      final center = _controller.transformedSmallCountryCenters[country.iso3];
      if (center == null) continue;

      // LocalPosition (2000x1000 space) ile merkez arasındaki mesafe
      final distance = (details.localPosition - center).distance;

      if (distance <= _hitBaseRadius / currentScale) {
        hitCountry = country;
        break;
      }
    }

    // 2. NORMAL HARİTA KONTROLÜ
    // Marker bulunamadıysa ray-casting ile kontrol et
    hitCountry ??= _controller.handleTap(details.localPosition);

    if (hitCountry != null) {
      if (hitCountry.iso3 == _controller.targetCountry!.iso3) {
        _showResultDialog(true, hitCountry);
      } else {
        _showResultDialog(false, hitCountry);
      }
    }
  }

  void _showResultDialog(bool isCorrect, Country clickedCountry) {
    if (isCorrect) {
      _controller.handleCorrectAnswer(hintUsed: _showHint);
      _scoreController.forward(from: 0);
      _setShowHint(false);
    } else {
      _controller.handleWrongAnswer();
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isCorrect ? Icons.check_circle : Icons.cancel,
              color: Colors.white,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                isCorrect
                    ? context.l10n.gameFindmapCorrectFeedback(
                        clickedCountry
                            .getLocalizedName(Localization.currentLanguage),
                      )
                    : context.l10n.gameFindmapWrongFeedback(
                        clickedCountry
                            .getLocalizedName(Localization.currentLanguage),
                      ),
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        backgroundColor:
            isCorrect ? const Color(0xFF4CAF50) : const Color(0xFFE53935),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 2),
      ),
    );

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (_controller.isLoading) {
      return Scaffold(
        backgroundColor: _controller.backgroundColor,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 60,
                height: 60,
                child: CircularProgressIndicator(
                  strokeWidth: 5,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    _controller.isDark ? Colors.tealAccent : Colors.teal,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                context.l10n.gameFindmapLoadingWorld,
                style: TextStyle(
                  fontSize: 18,
                  color: _controller.textColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    _controller.prepareMapMatrix(mapSize);
    final bool isDark = SettingsController.settings.darkTheme;
    if (_cachedImageDarkTheme != isDark && !_isBakingImage) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ensureBaseMapBaked(isDark);
      });
    }

    final String? targetIso =
        _showHint ? _controller.targetCountry?.iso3 : null;
    final Path? targetPath =
        targetIso != null ? _controller.transformedPaths[targetIso] : null;

    return GameScaffold(
      title: context.l10n.gameFindmapTitle,
      backgroundColors: [
        _controller.backgroundColor,
        _controller.backgroundColor
      ],
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth <= 0 || constraints.maxHeight <= 0) {
                  return const SizedBox.shrink();
                }

                final double minScaleX = constraints.maxWidth / mapSize.width;
                final double minScaleY = constraints.maxHeight / mapSize.height;
                final double fitScale =
                    min(minScaleX, minScaleY).clamp(0.1, 20.0);

                _lastViewportSize = constraints.biggest;
                _lastFitScale = fitScale;

                if (!_hasInitializedViewport) {
                  _hasInitializedViewport = true;
                  final initialMatrix =
                      _buildInitialViewMatrix(constraints.biggest, fitScale);
                  _isApplyingInitialTransform = true;
                  _transformController.value = initialMatrix;
                  _scaleNotifier.value = initialMatrix.getMaxScaleOnAxis();
                  _isApplyingInitialTransform = false;
                }

                return InteractiveViewer(
                  transformationController: _transformController,
                  minScale: fitScale,
                  maxScale: 20.0,
                  boundaryMargin: EdgeInsets.all(constraints.maxWidth),
                  constrained: false,
                  child: GestureDetector(
                    onTapUp: _onTapLocal,
                    child: SizedBox(
                      width: mapSize.width,
                      height: mapSize.height,
                      child: Stack(
                        children: [
                          // 1. Statik taban haritası: GPU önbellekli (pan/zoom'da 0 repaint)
                          RepaintBoundary(
                            child: CustomPaint(
                              size: mapSize,
                              isComplex: true,
                              willChange: false,
                              painter: WorldBaseMapPainter(
                                cachedImage: _cachedImageDarkTheme == isDark
                                    ? _cachedMapImage
                                    : null,
                                combinedPath: _controller.combinedWorldPath,
                                paths: _controller.transformedPaths,
                                pathBounds: _controller.transformedPathBounds,
                                isDark: isDark,
                                scaleNotifier: _scaleNotifier,
                                detailViewportNotifier: _detailViewportNotifier,
                              ),
                            ),
                          ),
                          // 2. Hafif dinamik üst katman: küçük ülke noktaları + 1 ipucu ülkesi
                          RepaintBoundary(
                            child: CustomPaint(
                              size: mapSize,
                              isComplex: false,
                              willChange: _showHint,
                              painter: WorldOverlayPainter(
                                smallCountryCenters:
                                    _controller.transformedSmallCountryCenters,
                                targetIso: targetIso,
                                targetPath: targetPath,
                                isDark: isDark,
                                scaleNotifier: _scaleNotifier,
                                pulseAnimation:
                                    _showHint ? _pulseController : null,
                                showHint: _showHint,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: _controller.isDark
                        ? [const Color(0xFF1E3A5F), const Color(0xFF2C5F7F)]
                        : [const Color(0xFF00ACC1), const Color(0xFF00838F)],
                  ),
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.3),
                      blurRadius: 15,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.location_searching,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            context.l10n
                                .gameFindmapFindPrompt('')
                                .replaceAll(':', ''),
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.white70,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _controller.targetCountry?.getLocalizedName(
                                    Localization.currentLanguage) ??
                                '?',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 20,
            left: 20,
            child: ScaleTransition(
              scale: Tween<double>(begin: 1.0, end: 1.1).animate(
                CurvedAnimation(
                    parent: _scoreController, curve: Curves.easeOut),
              ),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: BoxDecoration(
                  color: _controller.cardBg,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildStatItem(
                      Icons.check_circle,
                      _controller.correctAnswers.toString(),
                      const Color(0xFF4CAF50),
                    ),
                    const SizedBox(width: 16),
                    Container(
                      width: 1,
                      height: 30,
                      color: _controller.textColor.withValues(alpha: 0.2),
                    ),
                    const SizedBox(width: 16),
                    _buildStatItem(
                      Icons.cancel,
                      _controller.wrongAnswers.toString(),
                      const Color(0xFFE53935),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 20,
            right: 20,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildActionButton(
                  icon: _showHint
                      ? Icons.visibility_off
                      : Icons.lightbulb_outline,
                  color: const Color(0xFFFFA726),
                  onPressed: () {
                    setState(() {
                      _setShowHint(!_showHint);
                    });
                  },
                  tooltip: _showHint
                      ? context.l10n.gameFindmapHideHint
                      : context.l10n.gameFindmapShowHint,
                ),
                const SizedBox(height: 12),
                _buildActionButton(
                  icon: Icons.center_focus_strong,
                  color: const Color(0xFF00ACC1),
                  onPressed: _resetToInitialView,
                  tooltip: context.l10n.gameFindmapResetView,
                ),
              ],
            ),
          ),
          Positioned(
            top: 100,
            right: 20,
            child: ValueListenableBuilder<double>(
              valueListenable: _scaleNotifier,
              builder: (context, scale, _) {
                if (scale <= 1.5) return const SizedBox.shrink();
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: _controller.cardBg.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.zoom_in,
                        size: 16,
                        color: _controller.textColor,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${scale.toStringAsFixed(1)}x',
                        style: TextStyle(
                          color: _controller.textColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(IconData icon, String value, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: _controller.textColor,
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
    required String tooltip,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: _controller.cardBg,
        elevation: 4,
        shadowColor: Colors.black.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: color.withValues(alpha: 0.3),
                width: 2,
              ),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
        ),
      ),
    );
  }
}

void _paintOceanBackground(Canvas canvas, Size size, bool isDark) {
  final Rect rect = Offset.zero & size;
  final Paint oceanPaint = Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: isDark
          ? [const Color(0xFF0A1929), const Color(0xFF132F4C)]
          : [const Color(0xFFB3E5FC), const Color(0xFF81D4FA)],
    ).createShader(rect);
  canvas.drawRect(rect, oceanPaint);
}

void _paintStaticWorldBase(
  Canvas canvas,
  Size size,
  Path combinedPath,
  bool isDark,
) {
  _paintOceanBackground(canvas, size, isDark);

  final Paint countryPaint = Paint()
    ..style = PaintingStyle.fill
    ..color = isDark ? const Color(0xFF263238) : const Color(0xFFF5F5F5);

  final Paint strokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.75
    ..color = isDark ? Colors.white12 : Colors.black12;

  canvas.drawPath(combinedPath, countryPaint);
  canvas.drawPath(combinedPath, strokePaint);
}

/// Statik dünya haritası katmanı.
/// - Normal/kıta yakınlaştırmasında (scale <= 3.5): 4000x2000 GPU texture'ını tek drawImage ile çizer.
/// - Derin yakınlaştırmada (scale > 3.5): yalnızca ekranda görünen ülkeleri net vektör olarak çizer.
class WorldBaseMapPainter extends CustomPainter {
  final ui.Image? cachedImage;
  final Path combinedPath;
  final Map<String, Path> paths;
  final Map<String, Rect> pathBounds;
  final bool isDark;
  final ValueListenable<double> scaleNotifier;
  final ValueListenable<Rect?> detailViewportNotifier;

  WorldBaseMapPainter({
    required this.cachedImage,
    required this.combinedPath,
    required this.paths,
    required this.pathBounds,
    required this.isDark,
    required this.scaleNotifier,
    required this.detailViewportNotifier,
  }) : super(repaint: detailViewportNotifier);

  @override
  void paint(Canvas canvas, Size size) {
    final Rect? detailViewport = detailViewportNotifier.value;

    // 1. Derin zoom modu: sadece görünür viewport ile kesişen ülkeleri keskin vektör çiz
    if (detailViewport != null) {
      _paintOceanBackground(canvas, size, isDark);

      final double scale = scaleNotifier.value;
      final Paint countryPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = isDark ? const Color(0xFF263238) : const Color(0xFFF5F5F5);
      final Paint strokePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(0.35, 1.0 / scale)
        ..color = isDark ? Colors.white12 : Colors.black12;

      // Hafif kenar payı ile frustum culling
      final Rect paddedViewport = detailViewport.inflate(20.0);
      for (final entry in pathBounds.entries) {
        if (!entry.value.overlaps(paddedViewport)) continue;
        final Path? countryPath = paths[entry.key];
        if (countryPath == null) continue;
        canvas.drawPath(countryPath, countryPaint);
        canvas.drawPath(countryPath, strokePaint);
      }
      return;
    }

    // 2. Normal/orta zoom modu: önceden oluşturulmuş 4000x2000 GPU dokusunu tek seferde çiz
    final ui.Image? img = cachedImage;
    if (img != null) {
      final Rect src =
          Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
      final Rect dst = Offset.zero & size;
      canvas.drawImageRect(
        img,
        src,
        dst,
        Paint()..filterQuality = FilterQuality.medium,
      );
      return;
    }

    // 3. Fallback (doku henüz hazırlanıyorken): tek birleştirilmiş Path (2 draw call)
    _paintStaticWorldBase(canvas, size, combinedPath, isDark);
  }

  @override
  bool shouldRepaint(covariant WorldBaseMapPainter oldDelegate) {
    return oldDelegate.isDark != isDark ||
        oldDelegate.cachedImage != cachedImage ||
        oldDelegate.combinedPath != combinedPath;
  }
}

/// Dinamik üst katman: yalnızca küçük ülke noktaları ve (açıksa) 1 ipucu ülkesi çizilir.
class WorldOverlayPainter extends CustomPainter {
  final Map<String, Offset> smallCountryCenters;
  final String? targetIso;
  final Path? targetPath;
  final bool isDark;
  final ValueListenable<double> scaleNotifier;
  final Animation<double>? pulseAnimation;
  final bool showHint;

  WorldOverlayPainter({
    required this.smallCountryCenters,
    required this.targetIso,
    required this.targetPath,
    required this.isDark,
    required this.scaleNotifier,
    this.pulseAnimation,
    this.showHint = false,
  }) : super(
          repaint: pulseAnimation != null
              ? Listenable.merge([scaleNotifier, pulseAnimation])
              : scaleNotifier,
        );

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = scaleNotifier.value;

    // 1. İpucu aktifse sadece hedef ülkenin vektör vurgusunu çiz
    if (showHint && targetPath != null) {
      final double pulse = pulseAnimation?.value ?? 0.5;
      final Paint hintPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = (isDark ? Colors.amber : Colors.orange)
            .withValues(alpha: 0.3 + pulse * 0.3);

      final Paint hintStrokePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.2, 3.0 / scale)
        ..color = isDark ? Colors.amber : Colors.orange;

      canvas.drawPath(targetPath!, hintPaint);
      canvas.drawPath(targetPath!, hintStrokePaint);
    }

    // 2. Küçük ülkeler için marker çizimi
    final Paint markerPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = (isDark ? Colors.white : Colors.black54).withValues(alpha: 0.6);

    final double markerRadius = max(1.5, 5.0 / scale);
    Offset? targetSmallCenter;

    for (final entry in smallCountryCenters.entries) {
      if (showHint && targetIso != null && entry.key == targetIso) {
        targetSmallCenter = entry.value;
      } else {
        canvas.drawCircle(entry.value, markerRadius, markerPaint);
      }
    }

    // 3. Hedef küçük ülke için yanıp sönen (pulse) sarı marker efekti
    if (targetSmallCenter != null) {
      final double pulse = pulseAnimation?.value ?? 0.5;
      final Color activeYellow =
          isDark ? Colors.amberAccent : Colors.amber.shade700;

      final double auraRadius = markerRadius + (4.0 + pulse * 8.0) / scale;
      final Paint auraPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.5, 2.5 / scale)
        ..color = activeYellow.withValues(
          alpha: (0.9 - pulse * 0.7).clamp(0.0, 1.0),
        );
      canvas.drawCircle(targetSmallCenter, auraRadius, auraPaint);

      final Paint glowPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = activeYellow.withValues(
          alpha: (0.15 + pulse * 0.25).clamp(0.0, 1.0),
        );
      canvas.drawCircle(targetSmallCenter, auraRadius, glowPaint);

      final double activeCenterRadius = markerRadius * (1.2 + pulse * 0.3);
      final Paint activeCenterPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = activeYellow.withValues(
          alpha: (0.85 + pulse * 0.15).clamp(0.0, 1.0),
        );
      canvas.drawCircle(
          targetSmallCenter, activeCenterRadius, activeCenterPaint);

      final Paint activeBorderPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.0, 1.6 / scale)
        ..color = Colors.white.withValues(alpha: 0.95);
      canvas.drawCircle(
          targetSmallCenter, activeCenterRadius, activeBorderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant WorldOverlayPainter oldDelegate) {
    return oldDelegate.isDark != isDark ||
        oldDelegate.targetIso != targetIso ||
        oldDelegate.targetPath != targetPath ||
        oldDelegate.showHint != showHint ||
        oldDelegate.smallCountryCenters != smallCountryCenters;
  }
}
