import 'package:flutter/widgets.dart';
import 'package:geogame/l10n/generated/app_localizations.dart';
import 'package:geogame/services/localization_service.dart';

export 'package:geogame/l10n/generated/app_localizations.dart';

/// BuildContext üzerinden `context.l10n` ile resmi Flutter [AppLocalizations]
/// örneğine kısa ve güvenli erişim.
extension BuildContextL10n on BuildContext {
  AppLocalizations get l10n =>
      AppLocalizations.of(this) ?? Localization.current;
}

/// [AppLocalizations] üzerinde ek çeviri yardımcıları.
extension AppLocalizationsX on AppLocalizations {
  /// Pusula yön anahtarını (`north`, `north_east` vb.) yerelleştirilmiş metne çevirir.
  String directionName(String sector) {
    return switch (sector) {
      'north' => directionsNorth,
      'north_east' => directionsNorthEast,
      'east' => directionsEast,
      'south_east' => directionsSouthEast,
      'south' => directionsSouth,
      'south_west' => directionsSouthWest,
      'west' => directionsWest,
      'north_west' => directionsNorthWest,
      _ => sector,
    };
  }
}
