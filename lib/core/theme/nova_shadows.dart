import 'package:material_ui/material_ui.dart';

import 'nova_colors.dart';

abstract final class NovaShadow {
  static const List<BoxShadow> none = <BoxShadow>[];

  static const List<BoxShadow> header = <BoxShadow>[
    BoxShadow(color: NovaColors.headerShadow, blurRadius: 8, offset: Offset(0, 1)),
  ];

  static const List<BoxShadow> card = <BoxShadow>[
    BoxShadow(color: NovaColors.cardShadow, blurRadius: 24, offset: Offset(0, 8)),
  ];

  static const List<BoxShadow> button = <BoxShadow>[
    BoxShadow(color: NovaColors.buttonShadow, blurRadius: 24, offset: Offset(0, 8)),
  ];

  static const List<BoxShadow> nav = <BoxShadow>[
    BoxShadow(color: NovaColors.cardShadow, blurRadius: 12, offset: Offset(0, -2)),
  ];
}
