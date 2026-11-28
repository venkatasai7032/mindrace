import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../constants/avatars.dart';

/// Racer avatar: level-coloured ring + emoji. Zero image assets, so it loads
/// instantly on a 2G phone and never shows a broken-image box.
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.avatarId,
    this.level = 1,
    this.size = 48,
  });

  final String avatarId;
  final int level;
  final double size;

  @override
  Widget build(BuildContext context) {
    final Color ring = AppColors.levelColor(level);
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: <Color>[ring.withValues(alpha: 0.22), ring.withValues(alpha: 0.06)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: ring, width: 2),
      ),
      alignment: Alignment.center,
      child: Text(
        Avatars.emojiFor(avatarId),
        style: TextStyle(fontSize: size * 0.46, height: 1),
      ),
    );
  }
}
