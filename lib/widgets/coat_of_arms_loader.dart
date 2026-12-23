// lib/widgets/coat_of_arms_loader.dart

import 'package:flutter/material.dart';

/// Arma (Coat of Arms) görsellerini yükleyen yardımcı widget.
/// Önce yerel `assets/coat_of_arms/<iso2>.webp` dosyasından yükler,
/// bulunamazsa veya hata oluşursa ağ URL'sine (fallback) düşer.
class CoatOfArmsLoader {
  static Widget _buildPlaceholder(double height) {
    return SizedBox(
      height: height,
      child: Center(
        child: Icon(
          Icons.shield_outlined,
          size: height * 0.45,
          color: Colors.purple.shade200,
        ),
      ),
    );
  }

  static Widget _buildNetworkImage({
    required String url,
    double? width,
    required double height,
    required BoxFit fit,
  }) {
    if (url.isEmpty) {
      return _buildPlaceholder(height);
    }

    return Image.network(
      url,
      width: width ?? double.infinity,
      height: height,
      fit: fit,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        final total = loadingProgress.expectedTotalBytes;
        final loaded = loadingProgress.cumulativeBytesLoaded;
        return SizedBox(
          height: height,
          child: Center(
            child: CircularProgressIndicator(
              value: total != null ? loaded / total : null,
              strokeWidth: 3,
            ),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) => _buildPlaceholder(height),
    );
  }

  /// Büyük arma görüntüsü widget'ı oluşturur (oyun ekranları için).
  static Widget buildCoatOfArmsImage({
    String iso2 = '',
    required String url,
    double? width,
    double height = 240,
    BoxFit fit = BoxFit.contain,
  }) {
    final normalizedIso2 = iso2.trim().toLowerCase();
    if (normalizedIso2.isNotEmpty) {
      return Image.asset(
        'assets/coat_of_arms/$normalizedIso2.webp',
        width: width ?? double.infinity,
        height: height,
        fit: fit,
        errorBuilder: (context, error, stackTrace) => _buildNetworkImage(
          url: url,
          width: width,
          height: height,
          fit: fit,
        ),
      );
    }

    return _buildNetworkImage(
      url: url,
      width: width,
      height: height,
      fit: fit,
    );
  }
}

/// Yeniden kullanılabilir küçük/orta boy arma widget'ı.
class CoatOfArmsWidget extends StatelessWidget {
  final String iso2;
  final String url;
  final double size;

  const CoatOfArmsWidget({
    super.key,
    this.iso2 = '',
    required this.url,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    final normalizedIso2 = iso2.trim().toLowerCase();
    if (normalizedIso2.isNotEmpty) {
      return Image.asset(
        'assets/coat_of_arms/$normalizedIso2.webp',
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => _buildNetwork(context),
      );
    }
    return _buildNetwork(context);
  }

  Widget _buildNetwork(BuildContext context) {
    if (url.isEmpty) {
      return Icon(Icons.shield_outlined, size: size * 0.7);
    }

    return Image.network(
      url,
      width: size,
      height: size,
      fit: BoxFit.contain,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return SizedBox(
          width: size,
          height: size,
          child: const Center(
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) =>
          Icon(Icons.shield_outlined, size: size * 0.7),
    );
  }
}
