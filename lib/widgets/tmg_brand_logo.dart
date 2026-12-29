import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

enum TmgBrandVariant { consultingDark, consultingLight, suiteDark, suiteLight }

class TmgGlobeEmblem extends StatelessWidget {
  final double size;
  final bool darkBackground;

  const TmgGlobeEmblem({super.key, this.size = 40, this.darkBackground = true});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: darkBackground ? const Color(0xFF0A192F) : TmgColors.onBrand,
        borderRadius: BorderRadius.circular(size * 0.24),
        border: Border.all(
          color: darkBackground
              ? const Color(0xFFD4AF37)
              : const Color(0xFF0A192F),
          width: size >= 36 ? 1.6 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: TmgColors.textPrimary.withValues(alpha: 0.22),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _TmgGlobeSwooshPainter(darkBackground: darkBackground),
      ),
    );
  }
}

class _TmgGlobeSwooshPainter extends CustomPainter {
  final bool darkBackground;
  _TmgGlobeSwooshPainter({required this.darkBackground});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w * 0.46, h * 0.48);
    final radius = w * 0.30;

    final globeStroke = Paint()
      ..color = darkBackground ? TmgColors.onBrand : const Color(0xFF0A192F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.045;

    canvas.drawCircle(center, radius, globeStroke);
    canvas.drawOval(
      Rect.fromCenter(
        center: center,
        width: radius * 1.05,
        height: radius * 2.0,
      ),
      globeStroke..strokeWidth = w * 0.032,
    );
    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      globeStroke,
    );

    final goldPaint = Paint()
      ..color = const Color(0xFFD4AF37)
      ..style = PaintingStyle.fill;
    final pillarRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.56, h * 0.16, w * 0.13, h * 0.54),
      Radius.circular(w * 0.03),
    );
    canvas.drawRRect(pillarRect, goldPaint);

    final swooshPaint = Paint()
      ..color = const Color(0xFFD4AF37)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.065;
    final swooshPath = Path()
      ..moveTo(w * 0.18, h * 0.64)
      ..quadraticBezierTo(w * 0.48, h * 0.88, w * 0.82, h * 0.50);
    canvas.drawPath(swooshPath, swooshPaint);
  }

  @override
  bool shouldRepaint(covariant _TmgGlobeSwooshPainter oldDelegate) =>
      oldDelegate.darkBackground != darkBackground;
}

class TmgBrandLogo extends StatelessWidget {
  final double size;
  final bool showWordmark;
  final String? subtitle;
  final double wordmarkFontSize;
  final TmgBrandVariant variant;

  const TmgBrandLogo({
    super.key,
    this.size = 40,
    this.showWordmark = true,
    this.subtitle,
    this.wordmarkFontSize = 15,
    this.variant = TmgBrandVariant.suiteDark,
  });

  bool get _isDark =>
      variant == TmgBrandVariant.consultingDark ||
      variant == TmgBrandVariant.suiteDark;

  bool get _isConsultingPrimary =>
      variant == TmgBrandVariant.consultingDark ||
      variant == TmgBrandVariant.consultingLight;

  @override
  Widget build(BuildContext context) {
    final emblem = TmgGlobeEmblem(size: size, darkBackground: _isDark);
    if (!showWordmark) return emblem;

    final primaryColor = _isDark ? TmgColors.onBrand : const Color(0xFF0A192F);
    const goldColor = Color(0xFFD4AF37);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        emblem,
        const SizedBox(width: 9),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RichText(
                overflow: TextOverflow.ellipsis,
                text: TextSpan(
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: wordmarkFontSize,
                    letterSpacing: 0.3,
                  ),
                  children: _isConsultingPrimary
                      ? [
                          TextSpan(
                            text: 'TMG Business ',
                            style: TextStyle(color: primaryColor),
                          ),
                          const TextSpan(
                            text: 'Consulting',
                            style: TextStyle(color: goldColor),
                          ),
                        ]
                      : [
                          TextSpan(
                            text: 'TMG Business ',
                            style: TextStyle(color: primaryColor),
                          ),
                          const TextSpan(
                            text: 'Suite',
                            style: TextStyle(color: goldColor),
                          ),
                        ],
                ),
              ),
              Text(
                subtitle ??
                    (_isConsultingPrimary
                        ? 'Strategic Solutions & Growth Advisory'
                        : 'by TMG Business Consulting'),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _isDark
                      ? TmgColors.onBrandMuted
                      : TmgColors.textSecondary,
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
