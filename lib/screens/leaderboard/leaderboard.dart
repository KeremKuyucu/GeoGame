import 'package:flutter/material.dart';

import 'package:geogame/widgets/leaderboard_widgets.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/screens/leaderboard/leaderboard_controller.dart';
import 'package:geogame/theme/app_theme.dart';
import 'package:geogame/widgets/page_scaffold.dart';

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

  Future<void> _refresh() async {
    await _controller.fetchLeaderboard();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final bool hasOwnRank = !_controller.isLoading &&
        _controller.users.isNotEmpty &&
        _controller.currentUserRank != null;

    return PageScaffold(
      icon: Icons.emoji_events_rounded,
      title: context.l10n.leaderboardTitle,
      onRefresh: _refresh,
      body: Stack(
        children: [
          Positioned.fill(child: _buildContent(context, hasOwnRank)),
          if (hasOwnRank)
            Positioned(
              left: 16,
              right: 16,
              // Yüzen gezinme çubuğunun hemen üstü.
              bottom: MediaQuery.paddingOf(context).bottom + 8,
              child: LeaderboardOwnRankBar(controller: _controller),
            ),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context, bool hasOwnRank) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color muted = isDark ? Colors.grey.shade400 : Colors.grey.shade700;
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final double topInset = kToolbarHeight + padding.top;

    if (_controller.isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.accent(isDark)),
            const SizedBox(height: 18),
            Text(
              context.l10n.commonLoading,
              style: TextStyle(
                fontSize: AppFont.sm,
                fontWeight: FontWeight.w600,
                color: muted,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.accent(isDark),
      backgroundColor: isDark ? AppColors.ink : Colors.white,
      edgeOffset: topInset,
      displacement: 32,
      onRefresh: _refresh,
      child: _controller.isOffline && _controller.users.isEmpty
          ? LeaderboardOfflineView(onRetry: _refresh)
          : _controller.users.isEmpty
              ? const LeaderboardEmptyState()
              : CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    // AppBar boşluğu
                    SliverToBoxAdapter(child: SizedBox(height: topInset + 8)),

                    // Şampiyonluk Podyumu (İlk 3 sıra)
                    if (_controller.hasPodium)
                      SliverToBoxAdapter(
                        child: RepaintBoundary(
                          child: LeaderboardPodium(controller: _controller),
                        ),
                      ),

                    // Liste Başlığı (Zirvedekiler)
                    if (_controller.listUserCount > 0)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  context.l10n.leaderboardTopPlayers,
                                  style: TextStyle(
                                    fontFamily: AppFont.heading,
                                    fontSize: AppFont.lg,
                                    fontWeight: FontWeight.w800,
                                    color:
                                        isDark ? Colors.white : AppColors.ink,
                                  ),
                                ),
                              ),
                              Text(
                                context.l10n.leaderboardPlayerCount(
                                    _controller.users.length),
                                style: TextStyle(
                                  fontSize: AppFont.xs,
                                  fontWeight: FontWeight.w700,
                                  color: muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // 4. sıra ve sonrası oyuncu kartları
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        4,
                        16,
                        // Son kart, sabit satırın ve gezinme çubuğunun altında
                        // kalmasın.
                        padding.bottom +
                            (hasOwnRank ? LeaderboardOwnRankBar.height : 0) +
                            20,
                      ),
                      sliver: SliverList.builder(
                        itemCount: _controller.listUserCount,
                        itemBuilder: (context, index) => LeaderboardUserCard(
                          controller: _controller,
                          index: _controller.getActualIndex(index),
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
