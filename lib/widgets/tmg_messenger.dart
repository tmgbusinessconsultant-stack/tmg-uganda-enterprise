import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Standard messaging: success=green check, error=red (longer, retry action),
/// warning=gold, info=navy. Always clears queue first (no stacking).
class TmgMessenger {
  static void _show(
    BuildContext c,
    String msg,
    Color bg,
    IconData icon, {
    Duration d = const Duration(seconds: 4),
    SnackBarAction? action,
  }) {
    final m = ScaffoldMessenger.of(c)..clearSnackBars();
    m.showSnackBar(
      SnackBar(
        backgroundColor: bg,
        duration: d,
        action: action,
        showCloseIcon: true,
        closeIconColor: Colors.white,
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(msg)),
          ],
        ),
      ),
    );
  }

  static void success(BuildContext c, String msg) =>
      _show(c, msg, TmgColors.statusGreen, Icons.check_circle);
  static void undo(BuildContext c, String msg, VoidCallback onUndo) => _show(
    c,
    msg,
    TmgColors.primaryNavy,
    Icons.undo,
    d: const Duration(seconds: 6),
    action: SnackBarAction(
      label: 'Undo',
      textColor: Colors.white,
      onPressed: onUndo,
    ),
  );
  static void info(BuildContext c, String msg) =>
      _show(c, msg, TmgColors.primaryNavy, Icons.info);
  static void warning(BuildContext c, String msg) =>
      _show(c, msg, TmgColors.accentGold, Icons.warning_amber);
  static void error(BuildContext c, String msg, {VoidCallback? onRetry}) =>
      _show(
        c,
        msg,
        TmgColors.statusRed,
        Icons.error,
        d: const Duration(seconds: 6),
        action: onRetry == null
            ? null
            : SnackBarAction(
                label: 'Retry',
                textColor: Colors.white,
                onPressed: onRetry,
              ),
      );
}

/// Standard confirm: Cancel left, primary right, red if destructive.
Future<bool> showTmgConfirm(
  BuildContext c, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool destructive = false,
}) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Text(message)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: destructive
              ? ElevatedButton.styleFrom(
                  backgroundColor: TmgColors.statusRed,
                  foregroundColor: Colors.white,
                )
              : null,
          onPressed: () => Navigator.pop(d, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return r ?? false;
}
