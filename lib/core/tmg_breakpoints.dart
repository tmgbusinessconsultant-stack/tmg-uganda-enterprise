import 'package:flutter/widgets.dart';

/// M3 window size classes.
abstract final class TmgBreakpoints {
  static bool isCompact(BuildContext c) => MediaQuery.sizeOf(c).width < 600;
  static bool isMedium(BuildContext c) {
    final w = MediaQuery.sizeOf(c).width;
    return w >= 600 && w < 840;
  }

  static bool isExpanded(BuildContext c) => MediaQuery.sizeOf(c).width >= 840;
  static double pageMargin(BuildContext c) => isCompact(c) ? 16 : 24;
  static int gridColumns(BuildContext c) {
    final w = MediaQuery.sizeOf(c).width;
    return w < 600
        ? 2
        : w < 840
        ? 3
        : w < 1200
        ? 4
        : 5;
  }
}
