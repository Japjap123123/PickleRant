import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_colors.dart';
import '../../core/router/route_names.dart';
import '../../core/utils/date_formatter.dart';
import '../../data/models/models.dart';
import '../../data/repositories/report_repository.dart';
import '../../providers/auth_provider.dart';
import '../../services/rant_service.dart';
import '../../widgets/comment_tile.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/intensity_meter.dart';
import '../../widgets/loading_shimmer.dart';
import '../../widgets/mood_chip.dart';
import '../../widgets/reaction_bar.dart';
import '../../widgets/role_badge.dart';
import '../../widgets/user_avatar.dart';

class RantDetailScreen extends StatefulWidget {
  final String rantId;

  const RantDetailScreen({
    super.key,
    required this.rantId,
  });

  @override
  State<RantDetailScreen> createState() => _RantDetailScreenState();
}

class _RantDetailScreenState extends State<RantDetailScreen> {
  final RantService _rantService = RantService();
  final ReportRepository _reportRepository = SupabaseReportRepository();
  final TextEditingController _commentController = TextEditingController();

  RantModel? _rant;
  List<CommentModel> _comments = [];
  bool _isLoading = true;
  bool _isSubmittingComment = false;
  CommentModel? _replyingToComment;

  @override
  void initState() {
    super.initState();
    _loadRantDetails();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadRantDetails() async {
    final auth = context.read<AuthProvider>();
    final currentUserId = auth.currentUser?.id;
    final isMod = auth.isModerator;

    try {
      final rant = await _rantService.getRantDetails(
        widget.rantId,
        currentUserId: currentUserId,
        isModerator: isMod,
      );
      final comments = await _rantService.getComments(widget.rantId);

      if (mounted) {
        setState(() {
          _rant = rant;
          _comments = comments;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleReaction(ReactionType type) async {
    final auth = context.read<AuthProvider>();
    if (auth.currentUser == null || _rant == null) return;

    if (auth.isSuspended) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account suspended. You cannot react to rants.'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
      return;
    }

    try {
      final newRx = await _rantService.toggleReaction(
        rantId: _rant!.id,
        currentUser: auth.currentUser!,
        type: type,
      );

      setState(() {
        final updatedCounts = Map<ReactionType, int>.from(_rant!.reactionCounts);
        if (_rant!.userReaction != null) {
          updatedCounts[_rant!.userReaction!] =
              (updatedCounts[_rant!.userReaction!] ?? 1) - 1;
        }
        if (newRx != null) {
          updatedCounts[newRx] = (updatedCounts[newRx] ?? 0) + 1;
        }
        _rant = _rant!.copyWith(
          userReaction: newRx,
          clearUserReaction: newRx == null,
          reactionCounts: updatedCounts,
        );
      });
    } catch (_) {}
  }

  Future<void> _handleBookmark() async {
    final auth = context.read<AuthProvider>();
    if (auth.currentUser == null || _rant == null) return;

    final isNow = await _rantService.toggleBookmark(auth.currentUser!.id, _rant!.id);
    setState(() {
      _rant = _rant!.copyWith(isBookmarked: isNow);
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isNow ? 'Rant bookmarked!' : 'Removed from bookmarks.'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  void _shareRant() {
    if (_rant == null) return;
    Clipboard.setData(ClipboardData(
      text: 'Picklerant: "${_rant!.title}" - ${_rant!.body}',
    ));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Rant copied to clipboard!'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _submitComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _rant == null) return;

    final auth = context.read<AuthProvider>();
    if (auth.currentUser == null) return;

    if (auth.isSuspended) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account suspended. You cannot post comments.'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
      return;
    }

    setState(() => _isSubmittingComment = true);

    try {
      await _rantService.addComment(
        rantId: _rant!.id,
        currentUser: auth.currentUser!,
        body: text,
        parentCommentId: _replyingToComment?.id,
      );

      _commentController.clear();
      _replyingToComment = null;
      await _loadRantDetails();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmittingComment = false);
      }
    }
  }

  Future<void> _openReportDialog() async {
    final auth = context.read<AuthProvider>();
    if (auth.currentUser == null || _rant == null) return;

    if (auth.isSuspended) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account suspended. You cannot report rants.'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
      return;
    }

    ReportReason selectedReason = ReportReason.offTopic;
    final noteController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.flag_rounded, color: AppColors.dangerRed, size: 22),
                SizedBox(width: 8),
                Text('Report to Court Mods'),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Why are you reporting this rant?',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  ...ReportReason.values.map((reason) {
                    final isSelected = selectedReason == reason;
                    return InkWell(
                      onTap: () => setDialogState(() => selectedReason = reason),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Icon(
                              isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                              size: 18,
                              color: isSelected ? AppColors.pickleballGreen : Colors.grey,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(reason.label, style: const TextStyle(fontSize: 13)),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Additional Notes (Optional)',
                      hintText: 'Describe why this violates pickleball court rules...',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.dangerRed,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Submit Report'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final alreadyReported = await _reportRepository.hasUserReported(
          auth.currentUser!.id,
          ReportTargetType.rant,
          _rant!.id,
        );

        if (alreadyReported) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('You have already reported this rant.')),
            );
          }
          return;
        }

        final report = ReportModel(
          id: const Uuid().v4(),
          reporterId: auth.currentUser!.id,
          targetType: ReportTargetType.rant,
          targetId: _rant!.id,
          reason: selectedReason,
          note: noteController.text.trim().isNotEmpty ? noteController.text.trim() : null,
          status: ReportStatus.open,
          createdAt: DateTime.now(),
        );

        await _reportRepository.createReport(report);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Report submitted. Court moderators will review it promptly.'),
              backgroundColor: AppColors.pickleballGreen,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Report error: $e')),
          );
        }
      }
    }
  }

  Future<void> _openReportCommentDialog(CommentModel comment) async {
    final auth = context.read<AuthProvider>();
    if (auth.currentUser == null) return;

    if (auth.isSuspended) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account suspended. You cannot report comments.'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
      return;
    }

    ReportReason selectedReason = ReportReason.offensive;
    final noteController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.flag_rounded, color: AppColors.dangerRed, size: 22),
                SizedBox(width: 8),
                Text('Report Comment'),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reporting comment by @${comment.authorUsername ?? "Player"}:',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '"${comment.body}"',
                    style: TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Reason for report:',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  ...ReportReason.values.map((reason) {
                    final isSelected = selectedReason == reason;
                    return InkWell(
                      onTap: () => setDialogState(() => selectedReason = reason),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Icon(
                              isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                              size: 18,
                              color: isSelected ? AppColors.pickleballGreen : Colors.grey,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(reason.label, style: const TextStyle(fontSize: 13)),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Additional Notes (Optional)',
                      hintText: 'Describe violation...',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.dangerRed,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Submit Report'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final alreadyReported = await _reportRepository.hasUserReported(
          auth.currentUser!.id,
          ReportTargetType.comment,
          comment.id,
        );

        if (alreadyReported) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('You have already reported this comment.')),
            );
          }
          return;
        }

        final report = ReportModel(
          id: const Uuid().v4(),
          reporterId: auth.currentUser!.id,
          targetType: ReportTargetType.comment,
          targetId: comment.id,
          reason: selectedReason,
          note: noteController.text.trim().isNotEmpty ? noteController.text.trim() : null,
          status: ReportStatus.open,
          createdAt: DateTime.now(),
        );

        await _reportRepository.createReport(report);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Comment report submitted to court moderators.'),
              backgroundColor: AppColors.pickleballGreen,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Report error: $e')),
          );
        }
      }
    }
  }

  Future<void> _handleDelete() async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Delete Rant',
      message: 'Are you sure you want to permanently delete this rant from the court?',
      confirmText: 'Delete',
      isDestructive: true,
    );

    if (confirmed == true && mounted) {
      final auth = context.read<AuthProvider>();
      if (auth.currentUser != null && _rant != null) {
        await _rantService.deleteRant(_rant!.id, auth.currentUser!);
        if (mounted) {
          context.pop();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final currentUser = auth.currentUser;

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Rant')),
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              LoadingShimmer.card(height: 220),
              const SizedBox(height: 20),
              LoadingShimmer.card(height: 100),
            ],
          ),
        ),
      );
    }

    if (_rant == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Not Found')),
        body: const Center(child: Text('This rant could not be found.')),
      );
    }

    final isAuthor = currentUser?.id == _rant!.authorId;
    final isMod = currentUser?.isModerator ?? false;
    final isAnonymous = _rant!.isAnonymous && !isMod && !isAuthor;

    String displayAuthor = _rant!.authorUsername ?? 'Player';
    if (_rant!.isAnonymous) {
      if (isAuthor) {
        displayAuthor = 'You (Posted Anonymously)';
      } else if (isMod) {
        displayAuthor = 'Anonymous Dinker (Real: ${_rant!.authorUsername ?? "Author"})';
      } else {
        displayAuthor = 'Anonymous Dinker';
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Court Rant'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            onPressed: _shareRant,
          ),
          PopupMenuButton<String>(
            onSelected: (val) {
              if (val == 'edit') {
                context.pushNamed(RouteNames.editRant, pathParameters: {'id': _rant!.id});
              } else if (val == 'delete') {
                _handleDelete();
              } else if (val == 'report') {
                _openReportDialog();
              }
            },
            itemBuilder: (ctx) => [
              if (isAuthor || isMod) ...[
                const PopupMenuItem(
                  value: 'edit',
                  child: Row(
                    children: [
                      Icon(Icons.edit_outlined, size: 18),
                      SizedBox(width: 8),
                      Text('Edit Rant'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                      SizedBox(width: 8),
                      Text('Delete', style: TextStyle(color: AppColors.dangerRed)),
                    ],
                  ),
                ),
              ],
              if (!isAuthor)
                const PopupMenuItem(
                  value: 'report',
                  child: Row(
                    children: [
                      Icon(Icons.flag_outlined, size: 18, color: AppColors.dangerRed),
                      SizedBox(width: 8),
                      Text('Report Rant'),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Author Header Row
                  Row(
                    children: [
                      UserAvatar(
                        username: _rant!.authorUsername ?? 'Player',
                        avatarPath: isAnonymous ? null : _rant!.authorAvatarPath,
                        role: isAnonymous ? null : _rant!.authorRole,
                        isAnonymous: isAnonymous,
                        radius: 22,
                      ),
                      const SizedBox(width: 12),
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
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                if (!isAnonymous && _rant!.authorRole != null) ...[
                                  const SizedBox(width: 6),
                                  RoleBadge(role: _rant!.authorRole!.toMap()),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Text(
                                  DateFormatter.formatDateTime(_rant!.createdAt),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                                  ),
                                ),
                                if (_rant!.courtName != null) ...[
                                  Text(
                                    ' • ',
                                    style: TextStyle(
                                      color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                                    ),
                                  ),
                                  Flexible(
                                    child: Text(
                                      _rant!.courtName!,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      MoodChip(mood: _rant!.moodTag.label),
                    ],
                  ),

                  // Pending/Removed status warning
                  if (_rant!.status == RantStatus.pending) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.warningOrange.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.warningOrange.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.hourglass_top_rounded, color: AppColors.warningOrange, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _rant!.flaggedOffTopic
                                  ? 'This rant is currently PENDING moderator approval because no pickleball keywords were detected.'
                                  : 'This rant is PENDING moderator review under the new-player trust rule.',
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),

                  // Title
                  Text(
                    _rant!.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Body
                  Text(
                    _rant!.body,
                    style: TextStyle(
                      fontSize: 15.5,
                      height: 1.5,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.9),
                    ),
                  ),

                  // Image (if present)
                  if (_rant!.imagePath != null && _rant!.imagePath!.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.network(
                        _rant!.imagePath!,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            height: 220,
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
                            height: 140,
                            width: double.infinity,
                            color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.broken_image_outlined,
                              color: Colors.grey,
                              size: 40,
                            ),
                          );
                        },
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),

                  // Category and Intensity Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Category: ${_rant!.category.label}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
                          ),
                        ),
                      ),
                      IntensityMeter(intensity: _rant!.intensity),
                    ],
                  ),

                  const SizedBox(height: 16),
                  const Divider(),

                  // Interactive Reaction Bar
                  ReactionBar(
                    counts: _rant!.reactionCounts,
                    userReaction: _rant!.userReaction,
                    onReactionSelected: _handleReaction,
                    commentCount: _comments.length,
                    onCommentTap: () {},
                    isBookmarked: _rant!.isBookmarked,
                    onBookmarkTap: _handleBookmark,
                    onShareTap: _shareRant,
                  ),

                  const Divider(),
                  const SizedBox(height: 12),

                  // Comments Header
                  Text(
                    'Court Debates (${_comments.length})',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),

                  if (_comments.isEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24.0),
                      child: Center(
                        child: Text(
                          'No comments yet. Step up to the kitchen line and share your take!',
                          style: TextStyle(
                            fontSize: 13,
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                    ),
                  ] else ...[
                    ..._comments.map((comment) {
                      return CommentTile(
                        comment: comment,
                        onReplyTap: (c) {
                          setState(() => _replyingToComment = c);
                        },
                        onReportTap: _openReportCommentDialog,
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),

          // Comment Input Field at Bottom
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_replyingToComment != null) ...[
                    Row(
                      children: [
                        const Icon(Icons.reply_rounded, size: 16, color: AppColors.pickleballGreen),
                        const SizedBox(width: 6),
                        Text(
                          'Replying to @${_replyingToComment!.authorUsername ?? "Player"}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.close, size: 16),
                          onPressed: () => setState(() => _replyingToComment = null),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],
                  if (auth.isSuspended) ...[
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.dangerRed.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Center(
                        child: Text(
                          'You are currently suspended and cannot post comments.',
                          style: TextStyle(color: AppColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _commentController,
                            maxLines: null,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: InputDecoration(
                              hintText: _replyingToComment != null ? 'Write a reply...' : 'Add to the court debate...',
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          onPressed: _isSubmittingComment ? null : _submitComment,
                          icon: _isSubmittingComment
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.send_rounded, size: 20),
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.pickleballGreen,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
