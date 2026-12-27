import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/auth_service.dart';
import 'package:geogame/services/game_log_service.dart';

/// Profiles için veri ve iş mantığı controller'ı
class ProfilesController {
  final SupabaseClient _supabase = Supabase.instance.client;

  static Map<String, dynamic>? _cachedUserStats;
  static String? _cachedUserId;

  @visibleForTesting
  static void debugSetStats(Map<String, dynamic> stats) {
    _cache(stats, AuthService.currentUserId);
  }

  /// Önbellek değişince artar; lobi kartları bunu dinler.
  static final ValueNotifier<int> statsRevision = ValueNotifier<int>(0);

  static void _cache(Map<String, dynamic>? stats, String? userId) {
    _cachedUserStats = stats;
    _cachedUserId = userId;
    statsRevision.value++;
  }

  /// Oturumdaki oyuncunun bu moddaki başarı yüzdesi.
  /// Veri yoksa ya da mod hiç oynanmadıysa null.
  static double? accuracyOf(GameType type) {
    final stats = _cachedUserStats;
    if (stats == null || _cachedUserId != AuthService.currentUserId) {
      return null;
    }
    final correct = (stats['${type.key}_correct'] as num?) ?? 0;
    final total = correct + ((stats['${type.key}_wrong'] as num?) ?? 0);
    return total > 0 ? correct / total * 100 : null;
  }

  Map<String, dynamic>? userStats;
  bool isLoading = true;
  bool isOffline = false;
  String? errorMessage;

  ProfilesController() {
    final currentId = AuthService.currentUserId;
    if (_cachedUserStats != null && _cachedUserId == currentId) {
      userStats = Map<String, dynamic>.from(_cachedUserStats!);
      isLoading = false;
    }
  }

  /// Kullanıcı giriş yapmış mı?
  bool get isAuthenticated => AuthService.isAuthenticated;

  /// Kullanıcı adı
  String get userName => AuthService.user.name;

  /// Kullanıcı avatar URL'si
  String get userAvatar => AuthService.user.avatarUrl;

  /// Toplam skor
  int get totalScore {
    if (userStats == null) return 0;
    return (userStats!['total_score'] as num?)?.toInt() ?? 0;
  }

  /// Toplam doğru cevap
  int get totalCorrect {
    if (userStats == null) return 0;
    return (userStats!['total_correct'] as num?)?.toInt() ?? 0;
  }

  /// Toplam yanlış cevap
  int get totalWrong {
    if (userStats == null) return 0;
    return (userStats!['total_wrong'] as num?)?.toInt() ?? 0;
  }

  /// Toplam soru sayısı
  int get totalQuestions => totalCorrect + totalWrong;

  /// Genel başarı oranı (%)
  double get overallAccuracy =>
      totalQuestions > 0 ? (totalCorrect / totalQuestions) * 100 : 0.0;

  /// Ülke bazlı istatistikler
  Map<String, dynamic> get countryStats {
    if (userStats == null) return {};
    final raw = userStats!['country_stats'];
    return raw is Map ? Map<String, dynamic>.from(raw) : {};
  }

  /// Stats verisini döndürür (null ise boş map)
  Map<String, dynamic> get statsData => userStats ?? {};

  /// Kullanıcı profil verilerini Supabase'den çeker
  Future<void> fetchUserProfile() async {
    final String? currentId = AuthService.currentUserId;

    if (userStats == null) {
      isLoading = true;
    }
    errorMessage = null;
    isOffline = false;

    if (currentId == null) {
      isLoading = false;
      return;
    }

    await GameLogService.syncBeforeReading();

    try {
      // leaderboard_v2 yerine doğrudan kullanıcıya özel view
      final data = await _supabase
          .from('user_profile_detail')
          .select()
          .eq('uid', currentId)
          .maybeSingle()
          .timeout(const Duration(seconds: 10));

      if (data != null) {
        userStats = _parseProfileData(data);
        _cache(userStats, currentId);
      } else {
        userStats = null;
        _cache(null, null);
      }
      isLoading = false;
    } catch (e) {
      debugPrint('❌ Profil yükleme hatası: $e');
      if (userStats == null) {
        isOffline = true;
        errorMessage = 'Hata: $e';
      }
      isLoading = false;
    }
  }

  Map<String, dynamic> _parseProfileData(Map<String, dynamic> rawData) {
    final Map<String, dynamic> result = Map.from(rawData);

    // 1. Modes verisini çözümle (Map ya da String JSON)
    Map<String, dynamic> modesData = {};
    final rawModes = rawData['modes'];
    if (rawModes is Map) {
      modesData = Map<String, dynamic>.from(rawModes);
    } else if (rawModes is String && rawModes.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawModes);
        if (decoded is Map) {
          modesData = Map<String, dynamic>.from(decoded);
        }
      } catch (e) {
        debugPrint('⚠️ Modes jsonDecode hatası: $e');
      }
    }

    // 2. Country Stats verisini çözümle (Map ya da String JSON)
    Map<String, dynamic> countryStatsData = {};
    final rawCountryStats = rawData['country_stats'];
    if (rawCountryStats is Map) {
      countryStatsData = Map<String, dynamic>.from(rawCountryStats);
    } else if (rawCountryStats is String && rawCountryStats.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawCountryStats);
        if (decoded is Map) {
          countryStatsData = Map<String, dynamic>.from(decoded);
        }
      } catch (e) {
        debugPrint('⚠️ Country stats jsonDecode hatası: $e');
      }
    }

    result['modes'] = modesData;
    result['country_stats'] = countryStatsData;

    for (var type in GameType.values) {
      final String mode = type.key;
      final dynamic rawModeStat = modesData[mode];
      final modeStat = rawModeStat is Map ? Map<String, dynamic>.from(rawModeStat) : {};

      result['score_$mode'] = modeStat['score'] ?? 0;
      result['${mode}_correct'] = modeStat['correct'] ?? 0;
      result['${mode}_wrong'] = modeStat['wrong'] ?? 0;
    }
    return result;
  }

  /// Auth sayfasına yönlendirir
  void navigateToAuth(BuildContext context) {
    Navigator.pushNamed(context, '/auth');
  }
}
