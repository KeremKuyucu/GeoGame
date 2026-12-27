import 'dart:math';
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' as vector;

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/game_session.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/services/geojson_service.dart';
import 'package:geogame/services/game_log_service.dart';
import 'package:geogame/services/haptic_service.dart';
import 'package:geogame/screens/settings/settings_controller.dart';

class FindMapGameController {
  bool isLoading = true;

  // Harita verileri
  Map<String, Path> countryPaths = {};

  // UI tarafından erişilecek aktif ülke listesi
  List<Country> countries = [];

  // Küçük ülkeler için özel liste (Marker çizimi için)
  List<Country> smallCountries = [];

  // Küçük ülkelerin HAM merkez noktaları (Transform edilmemiş)
  Map<String, Offset> smallCountryCenters = {};

  Country? targetCountry;

  // Hit test optimizasyonu için bounds cache'i
  final Map<String, Rect> _pathBounds = {};

  // Sabitler
  static const double _smallCountryAreaThreshold = 2000.0;

  // UI Yardımcıları
  Color get backgroundColor => SettingsController.settings.darkTheme
      ? const Color(0xFF1E2746)
      : Colors.blue.shade50;
  Color get cardBg =>
      SettingsController.settings.darkTheme
          ? const Color(0xFF1A2F44)
          : Colors.white;
  Color get textColor =>
      SettingsController.settings.darkTheme ? Colors.white : Colors.black87;

  bool get isDark => SettingsController.settings.darkTheme;
  int get correctAnswers => GameSession.current.correctCount;
  int get wrongAnswers => GameSession.current.wrongCount;

  Future<void> initializeGame() async {
    try {
      isLoading = true;
      GameService.initializeGame(GameType.findmap);

      // 1. Path'leri yükle
      countryPaths = await GeoJsonService.loadWorldMapSimplified();

      // 2. Verileri hazırla (Bounds ve Küçük Ülke Analizi)
      _prepareData();

      startNewRound();
    } catch (e) {
      debugPrint('Game initialization error: $e');
    } finally {
      isLoading = false;
    }
  }

  void _prepareData() {
    _pathBounds.clear();
    countries.clear();
    smallCountries.clear();
    smallCountryCenters.clear();
    transformedPaths.clear();
    transformedPathBounds.clear();
    transformedSmallCountryCenters.clear();
    combinedWorldPath = Path();
    _lastMapSize = null;

    for (var entry in countryPaths.entries) {
      final iso = entry.key;
      final path = entry.value;

      // Bounds cache
      final bounds = path.getBounds();
      _pathBounds[iso] = bounds;

      // Ülke modelini bul ve listeye ekle
      try {
        final country = Country.all.firstWhere(
          (c) => c.iso3 == iso,
        );
        countries.add(country);

        // Küçük ülke kontrolü (Area < 2000)
        // Eğer area verisi null ise varsayılan olarak büyük kabul et (hata önleme)
        if (country.area < _smallCountryAreaThreshold) {
          smallCountries.add(country);
          // Merkez noktasını BİR KEZ hesapla ve sakla.
          // Bu, her karede (frame) hesaplama yapmayı önler.
          smallCountryCenters[iso] = _mainIslandCenter(path);
        }
      } catch (_) {
        // Country.all içinde olmayan bir ISO kodu varsa (örn: disputed territories), atla.
        continue;
      }
    }
  }

  /// En büyük kara parçasının ortası. Bütün adaların ortası, Kiribati gibi
  /// 180. meridyenin iki yanına yayılan ülkelerde başka bir kıtaya düşer.
  static Offset _mainIslandCenter(Path path) {
    var main = Rect.zero;
    for (final metric in path.computeMetrics()) {
      final bounds = metric.extractPath(0, metric.length).getBounds();
      if (bounds.width * bounds.height > main.width * main.height) {
        main = bounds;
      }
    }
    return main.isEmpty ? path.getBounds().center : main.center;
  }

  void startNewRound() {
    if (countryPaths.isEmpty) return;

    // Aktif havuzdan (Ayarlarda seçili kıtalar vs.) bir ülke seç
    final possibleTargets = Country.activePool
        .where((c) => countryPaths.containsKey(c.iso3))
        .toList();
    // Az önce bulunan ülke art arda sorulmasın.
    if (possibleTargets.length > 1) {
      possibleTargets.removeWhere((c) => c.iso3 == targetCountry?.iso3);
    }

    if (possibleTargets.isEmpty) {
      // Fallback
      if (countries.isNotEmpty) {
        targetCountry = countries[Random().nextInt(countries.length)];
      } else {
        targetCountry = null;
      }
    } else {
      targetCountry = possibleTargets[Random().nextInt(possibleTargets.length)];
    }

    GameSession.current.startNewQuestion();
  }

  Matrix4 mapMatrix = Matrix4.identity();
  Map<String, Path> transformedPaths = {};
  Map<String, Rect> transformedPathBounds = {};
  Map<String, Offset> transformedSmallCountryCenters = {};
  Path combinedWorldPath = Path();
  Size? _lastMapSize;

  void prepareMapMatrix(Size size) {
    if (countryPaths.isEmpty) return;
    // Eğer boyut değişmediyse ve daha önce hesaplama yapıldıysa tekrar yapma
    if (_lastMapSize == size && transformedPaths.isNotEmpty) return;

    _lastMapSize = size;
    transformedPaths.clear();
    transformedPathBounds.clear();
    transformedSmallCountryCenters.clear();
    combinedWorldPath = Path();

    Rect? combinedBounds;
    for (final bounds in _pathBounds.values) {
      if (bounds.isEmpty || bounds.width == 0 || bounds.height == 0) continue;
      if (bounds.width > 10000 || bounds.height > 10000) continue;

      combinedBounds = combinedBounds == null
          ? bounds
          : combinedBounds.expandToInclude(bounds);
    }

    if (combinedBounds == null || combinedBounds.isEmpty) return;

    final double scaleX = size.width / combinedBounds.width;
    final double scaleY = size.height / combinedBounds.height;
    final double scale = min(scaleX, scaleY) * 0.95;

    final double centerX = size.width / 2;
    final double centerY = size.height / 2;
    final double dataCenterX = combinedBounds.center.dx;
    final double dataCenterY = combinedBounds.center.dy;

    mapMatrix = Matrix4.identity()
      ..translateByVector3(
        vector.Vector3(centerX, centerY, 0.0),
      )
      ..scaleByVector3(
        vector.Vector3(scale, scale, 1.0),
      )
      ..translateByVector3(
        vector.Vector3(-dataCenterX, -dataCenterY, 0.0),
      );

    // Path'leri ve merkezleri transform et ve cache'le
    for (var entry in countryPaths.entries) {
      final iso = entry.key;
      final path = entry.value;

      // Transform Path
      final transformedPath = path.transform(mapMatrix.storage);
      transformedPaths[iso] = transformedPath;
      transformedPathBounds[iso] = transformedPath.getBounds();
      combinedWorldPath.addPath(transformedPath, Offset.zero);

      // Küçük ülke ise merkezini de transform et
      if (smallCountryCenters.containsKey(iso)) {
        final rawCenter = smallCountryCenters[iso]!;
        final vector.Vector3 pointVec = mapMatrix.perspectiveTransform(
            vector.Vector3(rawCenter.dx, rawCenter.dy, 0));
        transformedSmallCountryCenters[iso] = Offset(pointVec.x, pointVec.y);
      }
    }
  }

  /// Verilen (enlem, boylam) koordinatını harita (mapSize) uzayındaki Offset'e çevirir.
  Offset latLngToMapOffset(double lat, double lng) {
    final vector.Vector3 pointVec = mapMatrix.perspectiveTransform(
      vector.Vector3(lng, -lat, 0.0),
    );
    return Offset(pointVec.x, pointVec.y);
  }

  /// İşareti [point] noktasına en yakın küçük ülke; [radius] içinde yoksa null.
  Country? smallCountryAt(Offset point, double radius) {
    Country? nearest;
    var nearestDistance = radius;
    for (final country in smallCountries) {
      final center = transformedSmallCountryCenters[country.iso3];
      if (center == null) continue;
      final distance = (point - center).distance;
      if (distance <= nearestDistance) {
        nearest = country;
        nearestDistance = distance;
      }
    }
    return nearest;
  }

  /// Tıklanan konumu kontrol eder ve ülkeyi döner (Normal Path Hit Test)
  Country? handleTap(Offset localPosition) {
    try {
      final Matrix4 inverse =
          Matrix4.tryInvert(mapMatrix) ?? Matrix4.identity();
      final vector.Vector3 pointVec = inverse.perspectiveTransform(
          vector.Vector3(localPosition.dx, localPosition.dy, 0));
      final Offset point = Offset(pointVec.x, pointVec.y);

      // Hit test
      for (final entry in countryPaths.entries) {
        final iso = entry.key;
        final path = entry.value;

        // Bounds check optimization
        if (_pathBounds[iso]?.contains(point) == true) {
          if (path.contains(point)) {
            return countries.firstWhere((c) => c.iso3 == iso);
          }
        }
      }
    } catch (e) {
      debugPrint('Hit test error: $e');
    }
    return null;
  }

  Future<void> handleCorrectAnswer({bool hintUsed = false}) async {
    HapticService.correct();
    final target = targetCountry;
    if (target != null) {
      final result = GameSession.current.submitCorrect(
        customScore: hintUsed ? 0 : null,
      );
      // Kayıt beklenirken eski soru ekranda kalıp ikinci kez puan vermesin.
      startNewRound();

      await GameLogService.logQuestion(
        gameType: 'findmap',
        correctAnswer: target.iso3,
        options: [target.iso3],
        result: result,
      );
    }
  }

  void handleWrongAnswer() {
    HapticService.wrong();
    GameSession.current.submitWrong();
  }

  void dispose() {
    // cleanup if needed
  }
}
