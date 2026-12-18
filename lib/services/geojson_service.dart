// lib/services/geojson_service.dart

import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:geogame/models/countries.dart';

/// GeoJSON dosyalarını yükleme ve Flutter Path'e dönüştürme işlemlerini
/// yöneten servis. Tüm oyunlarda ortak olarak kullanılır.
class GeoJsonService {
  static final Map<String, Path> _normalPathCache = {};
  static final Map<String, Path> _simplifiedPathCache = {};

  /// Önbelleği temizler (isteğe bağlı bellek yönetimi).
  static void clearCache() {
    _normalPathCache.clear();
    _simplifiedPathCache.clear();
  }

  /// GeoJSON dosyasını okuyup Flutter Path nesnesine çevirir.
  /// Önce bellekteki önbellekten, sonra assets'ten, en son network'ten yükler.
  static Future<Path?> loadCountryPath(String isoCode) async {
    final isoKey = isoCode.toLowerCase();
    if (_normalPathCache.containsKey(isoKey)) {
      return _normalPathCache[isoKey];
    }

    final path = Path();

    // 1. Yerelden dene
    try {
      final jsonString = await rootBundle.loadString(
        'assets/geojson/$isoKey.geojson',
      );
      final Map<String, dynamic> jsonData = jsonDecode(jsonString);
      _parseGeoJsonToPath(jsonData, path);
      _normalPathCache[isoKey] = path;
      return path;
    } catch (e) {
      debugPrint('Local GeoJSON upload error ($isoCode): $e');
    }

    // 2. Network fallback
    try {
      final Uri url = Uri.parse(
        'https://raw.githubusercontent.com/mledoze/countries/master/data/${isoCode.toLowerCase()}.geo.json',
      );
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final Map<String, dynamic> jsonData = jsonDecode(response.body);
        _parseGeoJsonToPath(jsonData, path);
        return path;
      } else {
        debugPrint('GeoJSON network error: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('GeoJSON Network Error ($isoCode): $e');
    }

    return null;
  }

  /// Birden fazla ülke path'ini paralel olarak yükler.
  /// Verilen ISO kodları için path'leri Map olarak döner.
  static Future<Map<String, Path>> loadCountryPaths(
      List<String> isoCodes) async {
    final results = await Future.wait(
      isoCodes.map((iso) => loadCountryPath(iso)),
    );

    final Map<String, Path> pathMap = {};
    for (int i = 0; i < isoCodes.length; i++) {
      if (results[i] != null) {
        pathMap[isoCodes[i]] = results[i]!;
      }
    }
    return pathMap;
  }

  /// GeoJSON yapısını ayrıştırır ve Path nesnesine ekler.
  static void _parseGeoJsonToPath(Map<String, dynamic> json, Path path,
      {bool simplify = false}) {
    if (json.isEmpty || json['type'] == null) return;

    if (!simplify) {
      _parseGeoJsonExact(json, path);
      return;
    }

    // Simplify modunda önce tüm poligon halkalarını topla; böylece mikro ülkelerin
    // ana halkası asla atlanmaz, büyük ülkelerdeki çok küçük gürültü adacıkları elenir.
    final List<List<dynamic>> allRings = [];
    _collectRings(json, allRings);
    if (allRings.isEmpty) return;

    double maxSpan = -1.0;
    int mainRingIndex = 0;
    final List<double> ringSpans = List<double>.filled(allRings.length, 0.0);

    for (int i = 0; i < allRings.length; i++) {
      final span = _computeRingSpan(allRings[i]);
      ringSpans[i] = span;
      if (span > maxSpan) {
        maxSpan = span;
        mainRingIndex = i;
      }
    }

    const double minSecondarySpan = 0.20;
    const double baseTolerance = 0.14;
    const double baseTolSq = baseTolerance * baseTolerance;
    const double smallRingTolSq = (baseTolerance * 0.2) * (baseTolerance * 0.2);

    for (int i = 0; i < allRings.length; i++) {
      final ring = allRings[i];
      if (ring.length < 3) continue;

      final bool isMainRing = i == mainRingIndex;
      final double span = ringSpans[i];
      if (!isMainRing && span < minSecondarySpan) continue;

      final double tolSq = span < 1.0 ? smallRingTolSq : baseTolSq;
      _addRingSimplified(path, ring, tolSq);
    }
  }

  static void _parseGeoJsonExact(Map<String, dynamic> json, Path path) {
    final String? type = json['type'] as String?;
    switch (type) {
      case 'FeatureCollection':
        final features = json['features'] as List<dynamic>? ?? [];
        for (var feature in features) {
          if (feature is Map<String, dynamic>) {
            _parseGeoJsonExact(feature, path);
          }
        }
        break;
      case 'Feature':
        final geometry = json['geometry'] as Map<String, dynamic>?;
        if (geometry != null) {
          _parseGeoJsonExact(geometry, path);
        }
        break;
      case 'Polygon':
        final coordinates = json['coordinates'] as List<dynamic>? ?? [];
        _addPolygonToPath(path, coordinates);
        break;
      case 'MultiPolygon':
        final polygons = json['coordinates'] as List<dynamic>? ?? [];
        for (var polygon in polygons) {
          _addPolygonToPath(path, polygon as List<dynamic>);
        }
        break;
      default:
        debugPrint('Unknown GeoJSON type: $type');
    }
  }

  static void _collectRings(
      Map<String, dynamic> json, List<List<dynamic>> outRings) {
    final String? type = json['type'] as String?;
    switch (type) {
      case 'FeatureCollection':
        final features = json['features'] as List<dynamic>? ?? [];
        for (var feature in features) {
          if (feature is Map<String, dynamic>) {
            _collectRings(feature, outRings);
          }
        }
        break;
      case 'Feature':
        final geometry = json['geometry'] as Map<String, dynamic>?;
        if (geometry != null) {
          _collectRings(geometry, outRings);
        }
        break;
      case 'Polygon':
        final coordinates = json['coordinates'] as List<dynamic>? ?? [];
        for (var ring in coordinates) {
          if (ring is List<dynamic> && ring.isNotEmpty) {
            outRings.add(ring);
          }
        }
        break;
      case 'MultiPolygon':
        final polygons = json['coordinates'] as List<dynamic>? ?? [];
        for (var polygon in polygons) {
          if (polygon is List<dynamic>) {
            for (var ring in polygon) {
              if (ring is List<dynamic> && ring.isNotEmpty) {
                outRings.add(ring);
              }
            }
          }
        }
        break;
    }
  }

  static double _computeRingSpan(List<dynamic> ring) {
    if (ring.isEmpty) return 0.0;
    double minX = double.infinity;
    double maxX = double.negativeInfinity;
    double minY = double.infinity;
    double maxY = double.negativeInfinity;
    for (int i = 0; i < ring.length; i++) {
      final pt = ring[i] as List<dynamic>;
      final double x = (pt[0] as num).toDouble();
      final double y = (pt[1] as num).toDouble();
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
    final double dx = maxX - minX;
    final double dy = maxY - minY;
    return dx > dy ? dx : dy;
  }

  /// Radyal mesafe tabanlı hızlı O(n) basitleştirme ile halkayı Path'e ekler.
  static void _addRingSimplified(Path path, List<dynamic> ring, double tolSq) {
    final start = ring[0] as List<dynamic>;
    double lastX = (start[0] as num).toDouble();
    double lastY = (start[1] as num).toDouble();
    path.moveTo(lastX, -lastY);

    final int lastIdx = ring.length - 1;
    for (int i = 1; i < lastIdx; i++) {
      final point = ring[i] as List<dynamic>;
      final double x = (point[0] as num).toDouble();
      final double y = (point[1] as num).toDouble();
      final double dx = x - lastX;
      final double dy = y - lastY;
      if (dx * dx + dy * dy >= tolSq) {
        path.lineTo(x, -y);
        lastX = x;
        lastY = y;
      }
    }

    final end = ring[lastIdx] as List<dynamic>;
    path.lineTo((end[0] as num).toDouble(), -(end[1] as num).toDouble());
    path.close();
  }

  /// Koordinat listesini tam çözünürlükte Path'e ekler.
  static void _addPolygonToPath(Path path, List polygonCoords) {
    for (var ring in polygonCoords) {
      if (ring.isEmpty) continue;

      final start = ring[0] as List<dynamic>;
      final startX = (start[0] as num).toDouble();
      final startY = -(start[1] as num).toDouble(); // Y ekseni ters çevrildi
      path.moveTo(startX, startY);

      for (int i = 1; i < ring.length; i++) {
        final point = ring[i] as List<dynamic>;
        final x = (point[0] as num).toDouble();
        final y = -(point[1] as num).toDouble();
        path.lineTo(x, y);
      }
      path.close();
    }
  }

  /// GeoJSON Path'ini basitleştirilmiş modda yükler.
  /// Border Path oyunu gibi çok fazla ülke çizilecek durumlarda kullanılır.
  static Future<Path?> loadCountryPathSimplified(String isoCode) async {
    final isoKey = isoCode.toLowerCase();
    if (_simplifiedPathCache.containsKey(isoKey)) {
      return _simplifiedPathCache[isoKey];
    }

    final path = Path();

    // 1. Yerelden dene
    try {
      final String jsonString = await rootBundle.loadString(
        'assets/geojson/$isoKey.geojson',
      );
      final Map<String, dynamic> jsonData = jsonDecode(jsonString);
      _parseGeoJsonToPath(jsonData, path, simplify: true);
      _simplifiedPathCache[isoKey] = path;
      return path;
    } catch (e) {
      debugPrint('Local GeoJSON upload error ($isoCode): $e');
    }

    // 2. Network fallback
    try {
      final Uri url = Uri.parse(
        'https://raw.githubusercontent.com/mledoze/countries/master/data/${isoCode.toLowerCase()}.geo.json',
      );
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final Map<String, dynamic> jsonData = jsonDecode(response.body);
        _parseGeoJsonToPath(jsonData, path);
        return path;
      }
    } catch (e) {
      debugPrint('GeoJSON Network Error ($isoCode): $e');
    }

    return null;
  }

  /// Tüm dünya haritasını tek dosyadan yükler (Simplified).
  /// Country.all listesini kullanarak tüm ülkeleri tek tek yükler.
  static Future<Map<String, Path>> loadWorldMapSimplified() async {
    final Map<String, Path> result = {};

    // Country.all içindeki kayıtlı ülkeler üzerinden gidiyoruz
    if (Country.all.isEmpty) {
      debugPrint('Warning: Country.all is empty during map load.');
      return result;
    }

    final futures = Country.all.map((country) async {
      try {
        final iso = country.iso3;
        final isoKey = iso.toLowerCase();

        if (_simplifiedPathCache.containsKey(isoKey)) {
          return MapEntry(iso, _simplifiedPathCache[isoKey]!);
        }

        final pathStr = 'assets/geojson/$isoKey.geojson';
        final String jsonString = await rootBundle.loadString(pathStr);
        final Map<String, dynamic> json = jsonDecode(jsonString);

        final Path p = Path();
        _parseGeoJsonToPath(json, p, simplify: true);
        _simplifiedPathCache[isoKey] = p;

        return MapEntry(iso, p);
      } catch (e) {
        // debugPrint("Error loading $iso: $e");
        return null;
      }
    });

    final entries = await Future.wait(futures);
    for (var entry in entries) {
      if (entry != null) {
        result[entry.key] = entry.value;
      }
    }
    return result;
  }
}
