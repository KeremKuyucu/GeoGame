import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game_metadata.dart';

/// "Büyük mü Küçük mü?" sorusunun ölçütü.
enum CompareMetric {
  population,
  area,

  /// Kara komşusu sayısı.
  neighbors,

  /// Kilometrekareye düşen kişi.
  density,

  /// Ülke merkezinin enlemi; büyük olan daha kuzeydedir.
  north;

  num valueOf(Country country) => switch (this) {
        population => country.population,
        area => country.area,
        neighbors => country.borders.length,
        density =>
          country.area > 0 ? country.population / country.area : 0,
        north => country.latitude,
      };

  /// Bu ölçütte [country] sorulabilir mi? Enlem eksi olabilir; ötekilerde 0
  /// "veri yok" ya da (komşuda) cevabı belli eden ada demektir.
  bool canAsk(Country country) => this == north || valueOf(country) > 0;

  /// İki değer sorulacak kadar ayrık mı? [relaxed] ise üst sınır aranmaz.
  bool isFairPair(num a, num b, {bool relaxed = false}) {
    // Komşu sayısında ve enlemde oran anlamsızdır, fark alınır. Bir komşuluk
    // farkı tartışmalı sınırlar yüzünden yetmez.
    final (gap, min, max) = switch (this) {
      neighbors => ((a - b).abs(), 2, 8),
      north => ((a - b).abs(), 8, 40),
      population || area || density => (
          a > b ? a / b : b / a,
          minRatio,
          maxRatio
        ),
    };
    return gap >= min && (relaxed || gap <= max);
  }

  /// Oranla kıyaslanan ölçütlerde değerler bundan yakın olamaz; veri birkaç
  /// yıl eskise de doğru cevap değişmesin.
  static const double minRatio = 1.2;

  /// Bundan uzak çiftler (Çin ile Tuvalu gibi) mecbur kalmadıkça sorulmaz.
  static const double maxRatio = 8;
}

/// Şıkları hazır bir soru.
class QuizQuestion {
  final GameType type;

  /// Sorulan ülke: bayrağın sahibi ya da komşuları aranan ülke.
  final Country subject;
  final List<Country> options;
  final int correctIndex;

  /// Yalnızca [GameType.higherlower] sorularında doludur.
  final CompareMetric? metric;

  const QuizQuestion({
    required this.type,
    required this.subject,
    required this.options,
    required this.correctIndex,
    this.metric,
  });

  Country get answer => options[correctIndex];
}
