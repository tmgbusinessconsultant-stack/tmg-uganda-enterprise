import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart' as mui;

/// Standardized test wrapper providing Material, Scaffold, and both Flutter &
/// package:material_ui localization delegates so embeddable widgets and full
/// screens render reliably in widget tests.
Widget wrapTestableWidget(
  Widget child, {
  bool wrapInScaffold = true,
  ThemeData? theme,
}) {
  return MaterialApp(
    theme: theme ?? ThemeData.light(useMaterial3: true),
    localizationsDelegates: const [
      DefaultMaterialLocalizations.delegate,
      DefaultWidgetsLocalizations.delegate,
      mui.DefaultMaterialLocalizations.delegate,
    ],
    home: wrapInScaffold ? Scaffold(body: child) : child,
  );
}
