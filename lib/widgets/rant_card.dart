import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../core/constants/app_colors.dart';
import '../core/router/route_names.dart';
import '../core/utils/date_formatter.dart';
import '../data/models/models.dart';
import 'intensity_meter.dart';
import 'mood_chip.dart';
import 'reaction_bar.dart';
import 'role_badge.dart';
import 'user_avatar.dart';

class RantCard extends StatelessWidget {
  final RantModel rant;
  final UserModel? currentUser;
  final ValueChanged<ReactionType>? onReactionSelected;
  final VoidCallback? onBookmarkTap;
  final VoidCallback? onCommentTap;
  final bool isHero;

  const RantCard({
    super.key,
    required this.rant,
    this.currentUser,
    this.onReactionSelected,
    this.onBookmarkTap,
    this.onCommentTap,
    this.isHero = false,
  });

  String _getDisplayAuthor() {
    if (!rant.isAnonymous) {
      return rant.authorUsername ?? 'Player';
    }

    final isViewerMod = currentUser?.isModerator ?? false;
    final isViewerAuthor = currentUser?.id == rant.authorId;

    if (isViewerAuthor) {
      return 'You (Posted Anonymously)';
    } else if (isViewerMod) {
      return 'Anonymous Dinker (Real: ${rant.authorUsername ?? "Author"})';
    } else {
      return 'Anonymous Dinker';
    }
  }

  void _shareRant(BuildContext context) {
    Clipboard.setData(ClipboardData(
      text: 'Check out this pickleball rant on Picklerant: "${rant.title}" - ${rant.body}',
    ));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Rant copied to clipboard! Share it with your court group.'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isAuthor = currentUser?.id == rant.authorId;
    final isMod = currentUser?.isModerator ?? false;

    final displayAuthor = _getDisplayAuthor();
    final isAnonymous = rant.isAnonymous && !isMod && !isAuthor;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      elevation: isHero ? 3 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isHero
              ? AppColors.ballYellowDark
              : (isDark ? const Color(0xFF2E3238) : const Color(0xFFE8ECEF)),
          width: isHero ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: () {
          context.pushNamed(
            RouteNames.rantDetail,
            pathParameters: {'id': rant.id},
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hero "RANT OF THE WEEK" Banner
              if (isHero) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.ballYellow.withValues(alpha: isDark ? 0.3 : 0.25),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.ballYellowDark.withValues(alpha: 0.6)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded, size: 16, color: AppColors.ballYellowDark),
                      const SizedBox(width: 4),
                      Text(
                        'RANT OF THE WEEK',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: isDark ? AppColors.ballYellow : AppColors.textCharcoal,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Author Header Row
              Row(
                children: [
                  UserAvatar(
                    username: rant.authorUsername ?? 'Player',
                    avatarPath: isAnonymous ? null : rant.authorAvatarPath,
                    role: isAnonymous ? null : rant.authorRole,
                    isAnonymous: isAnonymous,
                    radius: 19,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                displayAuthor,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (!isAnonymous && rant.authorRole != null) ...[
                              const SizedBox(width: 6),
                              RoleBadge(role: rant.authorRole!.toMap()),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Text(
                              DateFormatter.timeAgo(rant.createdAt),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                              ),
                            ),
                            if (rant.courtName != null && rant.courtName!.isNotEmpty) ...[
                              Text(
                                ' • ',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                                ),
                              ),
                              Flexible(
                                child: Text(
                                  rant.courtName!,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: theme.colorScheme.primary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  MoodChip(mood: rant.moodTag.label, isCompact: true),
                ],
              ),

              // Status Badges (Pending / Removed)
              if (rant.status == RantStatus.pending) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.warningOrange.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.warningOrange.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.hourglass_top_rounded, size: 14, color: AppColors.warningOrange),
                      const SizedBox(width: 5),
                      Text(
                        rant.flaggedOffTopic
                            ? 'PENDING MOD REVIEW (OFF-TOPIC FLAGGED)'
                            : 'PENDING MOD REVIEW (TRUST PERIOD)',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.warningOrange,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (rant.status == RantStatus.removed) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.dangerRed.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.block_rounded, size: 14, color: AppColors.dangerRed),
                      const SizedBox(width: 5),
                      Text(
                        'REMOVED: ${rant.removalReason ?? "Community guideline violation"}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.dangerRed,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 12),

              // Title
              Text(
                rant.title,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 6),

              // Body
              Text(
                rant.body,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.85),
                ),
                maxLines: isHero ? 4 : 3,
                overflow: TextOverflow.ellipsis,
              ),

              // Attached Image (if present)
              if (rant.imagePath != null && rant.imagePath!.isNotEmpty) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    rant.imagePath!,
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        height: 180,
                        width: double.infinity,
                        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                        alignment: Alignment.center,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.pickleballGreen,
                        ),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        height: 120,
                        width: double.infinity,
                        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.broken_image_outlined,
                          color: Colors.grey,
                          size: 36,
                        ),
                      );
                    },
                  ),
                ),
              ],

              const SizedBox(height: 12),

              // Category tag and Intensity Meter
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      rant.category.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  IntensityMeter(
                    intensity: rant.intensity,
                    isCompact: true,
                  ),
                ],
              ),

              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 8),

              // Reaction Bar Footer
              ReactionBar(
                counts: rant.reactionCounts,
                userReaction: rant.userReaction,
                onReactionSelected: (type) {
                  if (onReactionSelected != null) {
                    onReactionSelected!(type);
                  }
                },
                commentCount: rant.commentCount,
                onCommentTap: () {
                  if (onCommentTap != null) {
                    onCommentTap!();
                  } else {
                    context.pushNamed(
                      RouteNames.rantDetail,
                      pathParameters: {'id': rant.id},
                    );
                  }
                },
                isBookmarked: rant.isBookmarked,
                onBookmarkTap: () {
                  if (onBookmarkTap != null) {
                    onBookmarkTap!();
                  }
                },
                onShareTap: () => _shareRant(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
