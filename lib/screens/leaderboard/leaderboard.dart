import 'package:flutter/material.dart';

import 'package:geogame/widgets/leaderboard_widgets.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/screens/leaderboard/leaderboard_controller.dart';
import 'package:geogame/theme/app_theme.dart';

class Leaderboard extends StatefulWidget {
  const Leaderboard({super.key});

  @override
  State<Leaderboard> createState() => _LeaderboardState();
}

class _LeaderboardState extends State<Leaderboard> {
  final LeaderboardController _controller = LeaderboardController();

  @override
  void initState() {
    super.initState();
    _controller.fetchLeaderboard().then((_) {
      if (!mounted) return;
      setState(() {});
      if (_controller.errorMessage != null && !_controller.isOffline) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_controller.errorMessage!),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final double topInset = kToolbarHeight + MediaQuery.of(context).padding.top;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.gold, AppColors.pink],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(AppRadius.md),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.gold.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Icons.emoji_events_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              context.l10n.leaderboardTitle.toUpperCase(),
              style: TextStyle(
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
                color: isDark ? Colors.white : AppColors.ink,
                fontSize: AppFont.lg,
              ),
            ),
          ],
        ),
        automaticallyImplyLeading: false,
        centerTitle: true,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 14),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.05),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.black.withValues(alpha: 0.06),
              ),
            ),
            child: IconButton(
              icon: const Icon(Icons.refresh_rounded, size: 20),
              tooltip: context.l10n.commonRefresh,
              onPressed: () => _controller.fetchLeaderboard().then((_) {
                if (mounted) setState(() {});
              }),
            ),
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: _controller.getBackgroundColors(isDark),
          ),
        ),
        child: _controller.isLoading
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: (isDark ? AppColors.primary : Colors.pink)
                            .withValues(alpha: 0.15),
                      ),
                      child: const CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor: AlwaysStoppedAnimation<Color>(AppColors.pink),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      context.l10n.commonLoading,
                      style: TextStyle(
                        fontSize: AppFont.sm,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              )
            : RefreshIndicator(
                color: AppColors.pink,
                backgroundColor: isDark ? AppColors.ink : Colors.white,
                edgeOffset: topInset,
                displacement: 32,
                onRefresh: () async {
                  await _controller.fetchLeaderboard();
                  if (mounted) setState(() {});
                },
                child: _controller.isOffline && _controller.users.isEmpty
                    ? LeaderboardOfflineView(
                        onRetry: () => _controller.fetchLeaderboard().then((_) {
                          if (mounted) setState(() {});
                        }),
                      )
                    : _controller.users.isEmpty
                        ? const LeaderboardEmptyState()
                        : CustomScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            slivers: [
                              // AppBar boşluğu
                              SliverToBoxAdapter(
                                child: SizedBox(
                                  height: topInset + 8,
                                ),
                              ),

                              // Şampiyonluk Podyumu (İlk 3 sıra)
                              if (_controller.hasPodium)
                                SliverToBoxAdapter(
                                  child: RepaintBoundary(
                                    child: LeaderboardPodium(
                                        controller: _controller),
                                  ),
                                ),

                              // Liste Başlığı (Zirvedekiler)
                              if (_controller.listUserCount > 0)
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        22, 14, 22, 10),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: BoxDecoration(
                                            color: AppColors.violet
                                                .withValues(alpha: 0.15),
                                            borderRadius:
                                                BorderRadius.circular(AppRadius.sm),
                                          ),
                                          child: const Icon(
                                            Icons.format_list_numbered_rounded,
                                            size: 16,
                                            color: Color(0xFF9E7BFF),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          context.l10n.leaderboardTopPlayers,
                                          style: TextStyle(
                                            fontSize: AppFont.sm,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.5,
                                            color: isDark
                                                ? Colors.grey.shade300
                                                : Colors.grey.shade800,
                                          ),
                                        ),
                                        const Spacer(),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: isDark
                                                ? Colors.white.withValues(alpha: 0.08)
                                                : Colors.black.withValues(alpha: 0.05),
                                            borderRadius:
                                                BorderRadius.circular(AppRadius.md),
                                          ),
                                          child: Text(
                                            context.l10n.leaderboardPlayerCount(
                                                _controller.users.length),
                                            style: TextStyle(
                                              fontSize: AppFont.xs,
                                              fontWeight: FontWeight.w700,
                                              color: isDark
                                                  ? Colors.grey.shade400
                                                  : Colors.grey.shade600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),

                              // 4. sıra ve sonrası oyuncu kartları
                              SliverPadding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  4,
                                  16,
                                  100,
                                ),
                                sliver: SliverList(
                                  delegate: SliverChildBuilderDelegate(
                                    (context, index) {
                                      final listIndex =
                                          _controller.getActualIndex(index);
                                      if (listIndex >=
                                          _controller.users.length) {
                                        return null;
                                      }
                                      return LeaderboardUserCard(
                                        controller: _controller,
                                        index: listIndex,
                                      );
                                    },
                                    childCount: _controller.listUserCount,
                                  ),
                                ),
                              ),
                            ],
                          ),
              ),
      ),
    );
  }
}
