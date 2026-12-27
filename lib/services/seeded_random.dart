/// 0 ile [max] arasında (max hariç) tam sayı veren kaynak.
/// `Random().nextInt` de [SeededRandom.nextInt] de bu imzaya uyar.
typedef NextInt = int Function(int max);

/// Aynı metinden her cihazda ve her Dart sürümünde aynı sırayı üreten sayı
/// üreteci (mulberry32). Dart'ın `Random(seed)` sırası sürümler arasında
/// değişebildiği için günlük yarış bunu kullanır.
///
/// Çarpma 16 bitlik parçalarla yapılır; web'de tam sayılar 53 bitle sınırlıdır.
class SeededRandom {
  static const int _mask = 0xFFFFFFFF;

  int _state;

  SeededRandom(String seed) : _state = _hash(seed);

  /// FNV-1a.
  static int _hash(String text) {
    var hash = 0x811C9DC5;
    for (final unit in text.codeUnits) {
      hash = _multiply(hash ^ unit, 0x01000193);
    }
    return hash;
  }

  static int _multiply(int a, int b) {
    final aHigh = (a >>> 16) & 0xFFFF, aLow = a & 0xFFFF;
    final bHigh = (b >>> 16) & 0xFFFF, bLow = b & 0xFFFF;
    final middle = (aHigh * bLow + aLow * bHigh) & 0xFFFF;
    return (aLow * bLow + middle * 0x10000) & _mask;
  }

  int _next() {
    _state = (_state + 0x6D2B79F5) & _mask;
    var t = _multiply(_state ^ (_state >>> 15), _state | 1);
    t ^= (t + _multiply(t ^ (t >>> 7), t | 61)) & _mask;
    return (t ^ (t >>> 14)) & _mask;
  }

  int nextInt(int max) => _next() * max ~/ 0x100000000;
}

/// `List.shuffle` yerine kullanılan karıştırma; onun adımları da Dart
/// sürümüne bağlıdır.
extension StableShuffle<T> on Iterable<T> {
  List<T> shuffledWith(NextInt nextInt) {
    final list = toList();
    for (var i = list.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final item = list[i];
      list[i] = list[j];
      list[j] = item;
    }
    return list;
  }
}
