import 'package:material_ui/material_ui.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/l10n/l10n.dart';

/// Oyun kartı widget'ı
class GameCard extends StatelessWidget {
  final GameMetadata metadata;
  final bool isGrid;
  final VoidCallback onTap;

  const GameCard({
    super.key,
    required this.metadata,
    required this.isGrid,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final String title = metadata.title(l10n);
    final String desc = metadata.description(l10n);
    final double screenWidth = MediaQuery.of(context).size.width;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: _buildCardDecoration(),
        child: Stack(
          children: [
            _buildBackgroundImage(),
            _buildGradientOverlay(),
            _buildCardContent(title, desc, screenWidth),
          ],
        ),
      ),
    );
  }

  /// Kart dekorasyonu
  BoxDecoration _buildCardDecoration() {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(25),
      boxShadow: [
        BoxShadow(
          color: metadata.color.withValues(alpha: 0.4),
          blurRadius: 20,
          offset: const Offset(0, 10),
        ),
      ],
    );
  }

  /// Arka plan görseli
  Widget _buildBackgroundImage() {
    return Positioned.fill(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: Image.asset(
          metadata.img,
          fit: BoxFit.cover,
        ),
      ),
    );
  }

  /// Gradient overlay
  Widget _buildGradientOverlay() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.9)],
          stops: const [0.4, 1.0],
        ),
      ),
    );
  }

  /// Kart içeriği
  Widget _buildCardContent(String title, String desc, double screenWidth) {
    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTitle(title),
                if (!isGrid || screenWidth > 1000) ...[
                  const SizedBox(height: 4),
                  _buildDescription(desc),
                ]
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Ana başlık
  Widget _buildTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        color: Colors.white,
        fontSize: isGrid ? 32 : 26,
        fontWeight: FontWeight.w800,
      ),
    );
  }

  /// Açıklama metni
  Widget _buildDescription(String desc) {
    return Text(
      desc,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: Colors.grey[300], fontSize: 14),
    );
  }
}
