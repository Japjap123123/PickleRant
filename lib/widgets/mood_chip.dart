import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

class MoodChip extends StatelessWidget {
  final String mood;
  final bool isSelected;
  final ValueChanged<String>? onSelected;
  final bool isCompact;

  const MoodChip({
    super.key,
    required this.mood,
    this.isSelected = false,
    this.onSelected,
    this.isCompact = false,
  });

  static Color getMoodColor(String mood) {
    switch (mood.toLowerCase()) {
      case 'victory':
        return AppColors.moodVictory;
      case 'salty':
        return AppColors.moodSalty;
      case 'funny':
        return AppColors.moodFunny;
      case 'drama':
        return AppColors.moodDrama;
      case 'gear':
        return AppColors.moodGear;
      case 'question':
        return AppColors.moodQuestion;
      default:
        return AppColors.pickleballGreen;
    }
  }

  static IconData getMoodIcon(String mood) {
    switch (mood.toLowerCase()) {
      case 'victory':
        return Icons.emoji_events;
      case 'salty':
        return Icons.local_fire_department;
      case 'funny':
        return Icons.sentiment_very_satisfied;
      case 'drama':
        return Icons.theater_comedy;
      case 'gear':
        return Icons.sports_tennis;
      case 'question':
        return Icons.help_outline;
      default:
        return Icons.tag;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final moodColor = getMoodColor(mood);
    final moodIcon = getMoodIcon(mood);

    if (onSelected == null) {
      // Read-only badge style
      return Container(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 8 : 10,
          vertical: isCompact ? 2 : 4,
        ),
        decoration: BoxDecoration(
          color: moodColor.withValues(alpha: isDark ? 0.25 : 0.14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: moodColor.withValues(alpha: isDark ? 0.4 : 0.25),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              moodIcon,
              size: isCompact ? 12 : 14,
              color: moodColor,
            ),
            const SizedBox(width: 4),
            Text(
              mood,
              style: TextStyle(
                fontSize: isCompact ? 11 : 12,
                fontWeight: FontWeight.w700,
                color: moodColor,
              ),
            ),
          ],
        ),
      );
    }

    // Selectable filter / picker style
    final backgroundColor = isSelected
        ? moodColor
        : (isDark ? const Color(0xFF24272D) : const Color(0xFFF0F2F5));

    final textColor = isSelected
        ? (mood.toLowerCase() == 'funny' ? AppColors.textCharcoal : Colors.white)
        : (isDark ? Colors.white70 : AppColors.textCharcoal);

    return InkWell(
      onTap: () => onSelected!(mood),
      borderRadius: BorderRadius.circular(24),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 10 : 14,
          vertical: isCompact ? 6 : 8,
        ),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isSelected ? moodColor : (isDark ? Colors.white12 : const Color(0xFFD6DBE1)),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              moodIcon,
              size: isCompact ? 14 : 16,
              color: isSelected ? textColor : moodColor,
            ),
            const SizedBox(width: 6),
            Text(
              mood,
              style: TextStyle(
                fontSize: isCompact ? 12 : 13,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
