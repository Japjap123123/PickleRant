import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/date_formatter.dart';
import '../data/models/models.dart';
import 'role_badge.dart';
import 'user_avatar.dart';

class CommentTile extends StatelessWidget {
  final CommentModel comment;
  final ValueChanged<CommentModel>? onReplyTap;
  final ValueChanged<CommentModel>? onReportTap;
  final VoidCallback? onDeleteTap;
  final bool canDelete;
  final bool isReply;

  const CommentTile({
    super.key,
    required this.comment,
    this.onReplyTap,
    this.onReportTap,
    this.onDeleteTap,
    this.canDelete = false,
    this.isReply = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isRemoved = comment.isRemoved;

    return Padding(
      padding: EdgeInsets.only(left: isReply ? 36.0 : 0.0, top: 8.0, bottom: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UserAvatar(
                username: comment.authorUsername ?? 'Player',
                avatarPath: comment.authorAvatarPath,
                radius: isReply ? 14 : 17,
                role: comment.authorRole,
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
                            comment.authorUsername ?? 'Player',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (comment.authorRole != null) ...[
                          const SizedBox(width: 6),
                          RoleBadge(role: comment.authorRole!.toMap()),
                        ],
                        const SizedBox(width: 8),
                        Text(
                          DateFormatter.timeAgo(comment.createdAt),
                          style: TextStyle(
                            fontSize: 11,
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (isRemoved)
                      Text(
                        '[Comment removed by court moderator]',
                        style: TextStyle(
                          fontSize: 13,
                          fontStyle: FontStyle.italic,
                          color: AppColors.dangerRed.withValues(alpha: 0.8),
                        ),
                      )
                    else
                      Text(
                        comment.body,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.35,
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.9),
                        ),
                      ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (onReplyTap != null && !isReply && !isRemoved) ...[
                          InkWell(
                            onTap: () => onReplyTap!(comment),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                              child: Text(
                                'Reply',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.pickleballGreen,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        if (canDelete && onDeleteTap != null) ...[
                          InkWell(
                            onTap: onDeleteTap,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                              child: Text(
                                'Delete',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.dangerRed,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        if (onReportTap != null && !isRemoved) ...[
                          InkWell(
                            onTap: () => onReportTap!(comment),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                              child: Text(
                                'Report',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          // Nested replies
          if (comment.replies.isNotEmpty) ...[
            const SizedBox(height: 4),
            ...comment.replies.map((reply) {
              return CommentTile(
                comment: reply,
                isReply: true,
                onDeleteTap: onDeleteTap,
                canDelete: canDelete,
                onReportTap: onReportTap,
              );
            }),
          ],
        ],
      ),
    );
  }
}
