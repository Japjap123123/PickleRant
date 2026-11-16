import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/constants/app_colors.dart';
import '../data/models/enums.dart';

class ReactionBar extends StatelessWidget {
  final Map<ReactionType, int> counts;
  final ReactionType? userReaction;
  final ValueChanged<ReactionType> onReactionSelected;
  final int commentCount;
  final VoidCallback onCommentTap;
  final bool isBookmarked;
  final VoidCallback onBookmarkTap;
  final VoidCallback onShareTap;
  final bool isInteractive;

  const ReactionBar({
    super.key,
    required this.counts,
    this.userReaction,
    required this.onReactionSelected,
    this.commentCount = 0,
    required this.onCommentTap,
    this.isBookmarked = false,
    required this.onBookmarkTap,
    required this.onShareTap,
    this.isInteractive = true,
  });

  Widget _buildReactionBtn({
    required BuildContext context,
    required ReactionType type,
    required IconData icon,
    required String label,
    required Color color,
  }) {
    final isSelected = userReaction == type;
    final count = counts[type] ?? 0;

    return Semantics(
      button: true,
      label: '$label reaction, $count reactions',
      child: InkWell(
        onTap: isInteractive
            ? () {
                HapticFeedback.lightImpact();
                onReactionSelected(type);
              }
            : null,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected ? color.withValues(alpha: 0.18) : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? color.withValues(alpha: 0.5) : Colors.transparent,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected ? color : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
              ),
              if (count > 0) ...[
                const SizedBox(width: 4),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isSelected ? color : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        // 1. Pickle Power
        _buildReactionBtn(
          context: context,
          type: ReactionType.picklePower,
          icon: Icons.sports_tennis_rounded,
          label: 'Power',
          color: AppColors.pickleballGreen,
        ),
        const SizedBox(width: 4),

        // 2. Same
        _buildReactionBtn(
          context: context,
          type: ReactionType.same,
          icon: Icons.handshake_outlined,
          label: 'Same',
          color: AppColors.infoBlue,
        ),
        const SizedBox(width: 4),

        // 3. Haha
        _buildReactionBtn(
          context: context,
          type: ReactionType.haha,
          icon: Icons.sentiment_very_satisfied_rounded,
          label: 'Haha',
          color: AppColors.ballYellowDark,
        ),
        const SizedBox(width: 4),

        // 4. Paddle Down
        _buildReactionBtn(
          context: context,
          type: ReactionType.paddleDown,
          icon: Icons.thumb_down_alt_outlined,
          label: 'Down',
          color: AppColors.dangerRed,
        ),

        const Spacer(),

        // Comment count button
        InkWell(
          onTap: onCommentTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 16,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                ),
                if (commentCount > 0) ...[
                  const SizedBox(width: 4),
                  Text(
                    '$commentCount',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 4),

        // Bookmark button
        IconButton(
          icon: Icon(
            isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded,
            size: 19,
            color: isBookmarked ? AppColors.pickleballGreen : theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
          onPressed: onBookmarkTap,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          padding: EdgeInsets.zero,
        ),

        // Share button
        IconButton(
          icon: Icon(
            Icons.share_outlined,
            size: 18,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
          onPressed: onShareTap,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          padding: EdgeInsets.zero,
        ),
      ],
    );
  }
}
