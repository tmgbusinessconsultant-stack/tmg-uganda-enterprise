import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

class TmgAvatar extends StatelessWidget {
  final String name;
  final String? imageUrl;
  final double size;
  const TmgAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    final initials = parts.isEmpty
        ? '?'
        : parts.take(2).map((p) => p[0].toUpperCase()).join();
    const palette = [
      Color(0xFF0B2A4A),
      Color(0xFF0E7C66),
      Color(0xFF7C4DBD),
      Color(0xFFB7791F),
      Color(0xFF2563EB),
      Color(0xFFBE3455),
    ];
    final bg = palette[name.hashCode.abs() % palette.length];
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: bg,
      foregroundImage: (imageUrl == null || imageUrl!.isEmpty)
          ? null
          : NetworkImage(imageUrl!),
      onForegroundImageError: (_, _) {},
      child: Text(
        initials,
        style: TextStyle(
          color: TmgColors.onBrand,
          fontSize: size * 0.38,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
