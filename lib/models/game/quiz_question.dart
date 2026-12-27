import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game_metadata.dart';

/// "Büyük mü Küçük mü?" sorusunun ölçütü.
enum CompareMetric {
  population,
  area;

  num valueOf(Country country) => switch (this) {
        population => country.population,
        area => country.area,
      };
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
