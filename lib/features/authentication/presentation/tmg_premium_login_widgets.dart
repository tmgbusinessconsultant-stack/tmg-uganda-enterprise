// F8 family: docs/families/F8.md
// Premium login presentation widgets. Visual standard: approved mockup.
// Functional standard: F8 (M3+GOV.UK+WCAG) + F4 forms. No auth logic here.
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../widgets/tmg_brand_logo.dart';
import '../../../config/app_release_config.dart';
import '../../../widgets/tmg_legal_sheet.dart';

class TmgAuthTokens {
  static const navy = Color(0xFF0A1F44);
  static const navy2 = Color(0xFF12305E);
  static const gold = Color(0xFFC9A227);
  static const goldLight = Color(0xFFE3C565);
  static const fieldBorder = Color(0xFFCBD5E1);
  static const radiusCard = 24.0;
  static const radiusField = 14.0;
  static const fieldHeight = 56.0; // F4/F8
  static const primaryHeight = 56.0; // F8
}

class TmgAuthHeader extends StatelessWidget {
  final VoidCallback? onLongPress;
  const TmgAuthHeader({super.key, this.onLongPress});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: onLongPress,
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [TmgAuthTokens.navy, TmgAuthTokens.navy2],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _GoldWavePainter())),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 42),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const TmgGlobeEmblem(size: 52),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RichText(
                              text: const TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'TMG ',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  TextSpan(
                                    text: 'Enterprise',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  TextSpan(
                                    text: '®',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Text(
                              'One Platform. Every Business.',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Finance  \u2022  Operations  \u2022  Marketplace  \u2022  Partners',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: .2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoldWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 3; i++) {
      final p = Paint()
        ..color = TmgAuthTokens.gold.withValues(alpha: .55 - i * .16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 - i * .5;
      final y = size.height - 6 - i * 9.0;
      final path = Path()
        ..moveTo(size.width * .38, y)
        ..cubicTo(
          size.width * .62,
          y - 34,
          size.width * .78,
          y + 8,
          size.width + 10,
          y - 42,
        );
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class TmgSkylineFooter extends StatelessWidget {
  final String version;
  const TmgSkylineFooter({super.key, required this.version});
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 38,
          width: double.infinity,
          child: CustomPaint(painter: _SkylinePainter()),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: TmgAuthTokens.fieldBorder),
          ),
          child: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.shield_outlined,
                  size: 15,
                  color: TmgAuthTokens.navy,
                ),
                SizedBox(width: 6),
                Text(
                  'Secure  •  Verified  •  Global',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: TmgAuthTokens.navy,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          version,
          style: const TextStyle(fontSize: 11, color: TmgColors.textSecondary),
        ),
        const SizedBox(height: 2),
        const Text(
          TmgBrand.domain,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: TmgColors.textSecondary,
          ),
        ),
        const TmgLegalLinks(),
      ],
    );
  }
}

class _SkylinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = const Color(0xFFDCE6F2);
    final dark = Paint()..color = const Color(0xFFB9CBE2);
    final win = Paint()..color = const Color(0xFF8FA9C9);
    final base = size.height;
    final buildings = <List<double>>[
      [0, .42, .07],
      [.06, .62, .06],
      [.12, .36, .08],
      [.20, .78, .05],
      [.25, .50, .07],
      [.33, .92, .045],
      [.38, .58, .07],
      [.46, .40, .08],
      [.54, .70, .05],
      [.60, .46, .07],
      [.68, .84, .045],
      [.73, .54, .07],
      [.81, .38, .08],
      [.89, .64, .05],
      [.94, .44, .06],
    ];
    for (var i = 0; i < buildings.length; i++) {
      final b = buildings[i];
      final r = Rect.fromLTWH(
        b[0] * size.width,
        base - b[1] * size.height,
        b[2] * size.width,
        b[1] * size.height,
      );
      canvas.drawRect(r, i.isEven ? fill : dark);
      for (var wy = r.top + 7; wy < base - 6; wy += 11) {
        for (var wx = r.left + 5; wx < r.right - 4; wx += 9) {
          canvas.drawRect(Rect.fromLTWH(wx, wy, 3.5, 5), win);
        }
      }
    }
    canvas.drawRect(Rect.fromLTWH(0, base - 2, size.width, 2), dark);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class TmgGoogleMark extends StatelessWidget {
  const TmgGoogleMark({super.key});
  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/brand/google_g.png',
    width: 20,
    height: 20,
    semanticLabel: 'Google',
  );
}

class TmgMicrosoftMark extends StatelessWidget {
  const TmgMicrosoftMark({super.key});
  @override
  Widget build(BuildContext context) {
    Widget sq(Color c) => Container(width: 9, height: 9, color: c);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            sq(const Color(0xFFF25022)),
            const SizedBox(width: 2),
            sq(const Color(0xFF7FBA00)),
          ],
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            sq(const Color(0xFF00A4EF)),
            const SizedBox(width: 2),
            sq(const Color(0xFFFFB900)),
          ],
        ),
      ],
    );
  }
}

class TmgAuthTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const TmgAuthTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
          decoration: BoxDecoration(
            border: Border.all(color: TmgAuthTokens.fieldBorder),
            borderRadius: BorderRadius.circular(14),
            color: Colors.white,
          ),
          child: Column(
            children: [
              Icon(icon, size: 22, color: TmgAuthTokens.navy),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: TmgAuthTokens.navy,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TmgOrDivider extends StatelessWidget {
  const TmgOrDivider({super.key});
  @override
  Widget build(BuildContext context) => const Row(
    children: [
      Expanded(child: Divider(color: TmgAuthTokens.fieldBorder)),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: 12),
        child: Text(
          'Or continue with',
          style: TextStyle(
            fontSize: 12,
            color: TmgColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      Expanded(child: Divider(color: TmgAuthTokens.fieldBorder)),
    ],
  );
}
