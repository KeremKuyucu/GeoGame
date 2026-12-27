import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/services/game_log_service.dart';
import 'package:geogame/services/localization_service.dart';
import 'package:geogame/widgets/profile_view_widget.dart';
import 'package:geogame/theme/app_theme.dart';

/// Leaderboard için veri ve iş mantığı controller'ı
class LeaderboardController {
  final SupabaseClient _supabase = Supabase.instance.client;

  static List<Map<String, dynamic>>? _cachedUsers;

  /// İlk 100'ün dışında kalan oyuncunun kendi satırı.
  static Map<String, dynamic>? _cachedOwnEntry;

  @visibleForTesting
  static set debugOwnEntry(Map<String, dynamic>? entry) =>
      _cachedOwnEntry = entry;

  @visibleForTesting
  static set debugUsers(List<Map<String, dynamic>>? users) =>
      _cachedUsers = users;

  List<Map<String, dynamic>> users =
      _cachedUsers != null ? List.from(_cachedUsers!) : [];
  bool isLoading = _cachedUsers == null;
  bool isOffline = false;
  String? errorMessage;

  /// Leaderboard verisini Supabase'den çeker
  Future<void> fetchLeaderboard() async {
    if (users.isEmpty) {
      isLoading = true;
    }
    errorMessage = null;
    isOffline = false;

    await GameLogService.syncBeforeReading();

    try {
      final response = await _supabase
          .from('leaderboard_v2')
          .select()
          .order('rank', ascending: true)
          .limit(100)
          .timeout(const Duration(seconds: 10));

      if ((response as List).isEmpty) {
        users = [];
        _cachedUsers = [];
        isLoading = false;
        return;
      }

      users = _parseLeaderboardData(response);
      _cachedUsers = users;
      await _fetchOwnEntry();
      isLoading = false;
    } catch (e) {
      debugPrint('❌ Leaderboard Error: $e');
      isOffline = true;
      errorMessage = Localization.current.leaderboardLoadError;
      isLoading = false;
    }
  }

  /// Oyuncu ilk 100'de değilse kendi satırını ayrıca çeker.
  /// Başarısız olursa sıralama yine gösterilir, eldeki satır korunur.
  Future<void> _fetchOwnEntry() async {
    final uid = currentUserId;
    if (uid == null || uid.isEmpty || users.any((u) => u['uid'] == uid)) {
      _cachedOwnEntry = null;
      return;
    }
    try {
      final response = await _supabase
          .from('leaderboard_v2')
          .select()
          .eq('uid', uid)
          .limit(1)
          .timeout(const Duration(seconds: 10));
      _cachedOwnEntry = _parseLeaderboardData(response).firstOrNull;
    } catch (e) {
      debugPrint('❌ Own Rank Error: $e');
    }
  }

  /// Ham veriyi parse eder
  List<Map<String, dynamic>> _parseLeaderboardData(List<dynamic> rawList) {
    return rawList.map((row) {
      final Map<String, dynamic> modesData = row['modes'] ?? {};

      final Map<String, dynamic> userMap = {
        'rank': _toInt(row['rank']),
        'uid': row['uid']?.toString() ?? '',
        'name': (row['full_name'] != null && row['full_name'].toString().trim().isNotEmpty)
            ? row['full_name'].toString()
            : Localization.current.leaderboardPlayer,
        'avatar_url': row['avatar_url']?.toString() ?? '',
        'total_score': _toInt(row['total_score']),
      };

      int calcTotalCorrect = 0;
      int calcTotalWrong = 0;

      for (var type in GameType.values) {
        final String mode = type.key;
        final modeStat = modesData[mode] ?? {};

        final score = _toInt(modeStat['score']);
        final correct = _toInt(modeStat['correct']);
        final wrong = _toInt(modeStat['wrong']);

        userMap['score_$mode'] = score;
        userMap['${mode}_correct'] = correct;
        userMap['${mode}_wrong'] = wrong;

        calcTotalCorrect += correct;
        calcTotalWrong += wrong;
      }

      userMap['total_correct'] = calcTotalCorrect;
      userMap['total_wrong'] = calcTotalWrong;

      return userMap;
    }).toList();
  }

  int _toInt(dynamic value) {
    return (value is num)
        ? value.toInt()
        : (int.tryParse(value?.toString() ?? '0') ?? 0);
  }

  /// Sıralamaya göre renk döndürür
  Color getRankColor(int index) {
    switch (index) {
      case 0:
        return const Color(0xFFFFD700);
      case 1:
        return const Color(0xFFC0C0C0);
      case 2:
        return const Color(0xFFCD7F32);
      default:
        return Colors.blueAccent.withValues(alpha: 0.1);
    }
  }

  /// Sıralama podyum gradient renkleri
  List<Color> getRankGradient(int index) {
    switch (index) {
      case 0:
        return const [Color(0xFFFFE082), AppColors.gold, Color(0xFFFF8F00)];
      case 1:
        return const [Color(0xFFFFFFFF), Color(0xFFCFD8DC), Color(0xFF90A4AE)];
      case 2:
        return const [Color(0xFFFFD180), Color(0xFFD78C53), Color(0xFFA1887F)];
      default:
        return const [Color(0xFF8C52FF), Color(0xFF5CE1E6)];
    }
  }

  /// Sıralama podyum ışıltı rengi
  Color getRankGlowColor(int index) {
    switch (index) {
      case 0:
        return AppColors.gold.withValues(alpha: 0.5);
      case 1:
        return const Color(0xFFB0BEC5).withValues(alpha: 0.4);
      case 2:
        return const Color(0xFFCD7F32).withValues(alpha: 0.4);
      default:
        return Colors.transparent;
    }
  }

  /// Giriş yapmış kullanıcının UID'si
  String? get currentUserId => _supabase.auth.currentUser?.id;

  /// Belirtilen kullanıcının oturum açmış kullanıcı olup olmadığını kontrol eder
  bool isCurrentUser(Map<String, dynamic> user) {
    final uid = currentUserId;
    if (uid == null || uid.isEmpty) return false;
    return user['uid'] == uid;
  }

  /// Oturum açmış kullanıcının sırası (1 tabanlı). Sıralamada yoksa null.
  int? get currentUserRank {
    final int index = users.indexWhere(isCurrentUser);
    if (index >= 0) return index + 1;
    final entry = currentUserEntry;
    return entry == null ? null : _toInt(entry['rank']);
  }

  /// Oturum açmış kullanıcının satırı; ilk 100'ün dışında da olabilir.
  Map<String, dynamic>? get currentUserEntry {
    for (final u in users) {
      if (isCurrentUser(u)) return u;
    }
    final own = _cachedOwnEntry;
    return own != null && isCurrentUser(own) ? own : null;
  }

  /// Sıralama yazı rengi
  Color getRankTextColor(int index) {
    if (index < 3) return Colors.white;
    return Colors.blueAccent;
  }

  /// Podium için üst 3 kullanıcı var mı?
  bool get hasPodium => users.length >= 3;

  /// Liste için kullanıcı sayısı (podium hariç)
  int get listUserCount => hasPodium ? users.length - 3 : users.length;

  /// Liste indeksini gerçek indekse çevirir
  int getActualIndex(int listIndex) => hasPodium ? listIndex + 3 : listIndex;

  /// Profil sayfasına yönlendirir
  void navigateToProfile(BuildContext context, Map<String, dynamic> user) {
    final String name = (user['name']?.toString().trim().isNotEmpty ?? false)
        ? user['name'].toString()
        : context.l10n.leaderboardPlayer;
    final String avatarUrl = user['avatar_url']?.toString() ?? '';
    final int totalScore = _toInt(user['total_score']);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return Scaffold(
            extendBodyBehindAppBar: true,
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              title: Text(
                name,
                style: TextStyle(
                  fontFamily: AppFont.heading,
                  fontWeight: FontWeight.w900,
                  color: isDark ? Colors.white : AppColors.ink,
                ),
              ),
              centerTitle: true,
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              scrolledUnderElevation: 0,
              elevation: 0,
            ),
            body: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: AppColors.page(isDark),
                ),
              ),
              child: ProfileViewWidget(
                name: name,
                avatarUrl: avatarUrl,
                totalScore: totalScore,
                stats: user,
                isOwnProfile: false,
              ),
            ),
          );
        },
      ),
    );
  }
}
