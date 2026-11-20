import 'package:material_ui/material_ui.dart';

class TmgBrandLogo extends StatelessWidget {
  final double size;
  final bool showWordmark;
  final String? subtitle;
  final double wordmarkFontSize;

  const TmgBrandLogo({
    super.key,
    this.size = 40,
    this.showWordmark = true,
    this.subtitle,
    this.wordmarkFontSize = 15,
  });

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF97316), Color(0xFFEA580C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.26),
        border: Border.all(color: Colors.white, width: size >= 36 ? 1.8 : 1.3),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFF97316).withValues(alpha: 0.38),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        'TMG',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: size * 0.32,
          letterSpacing: -0.5,
        ),
      ),
    );

    if (!showWordmark) return badge;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        badge,
        const SizedBox(width: 9),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'TMG BUSINESS SUITE',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: wordmarkFontSize,
                  letterSpacing: 0.4,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty)
                Text(
                  subtitle!,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFFDBA74),
                    fontWeight: FontWeight.w600,
                    fontSize: 10.5,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
