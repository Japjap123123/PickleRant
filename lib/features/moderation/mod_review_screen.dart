import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/date_formatter.dart';
import '../../data/models/models.dart';
import '../../data/repositories/comment_repository.dart';
import '../../data/repositories/rant_repository.dart';
import '../../data/repositories/user_repository.dart';
import '../../providers/auth_provider.dart';
import '../../services/keyword_filter_service.dart';
import '../../services/moderation_service.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/intensity_meter.dart';
import '../../widgets/loading_shimmer.dart';
import '../../widgets/mood_chip.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/role_badge.dart';
import '../../widgets/user_avatar.dart';

class ModReviewScreen extends StatefulWidget {
  final String targetType;
  final String targetId;

  const ModReviewScreen({
    super.key,
    required this.targetType,
    required this.targetId,
  });

  @override
  State<ModReviewScreen> createState() => _ModReviewScreenState();
}

class _ModReviewScreenState extends State<ModReviewScreen> {
  final ModerationService _modService = ModerationService();
  final RantRepository _rantRepo = SupabaseRantRepository();
  final CommentRepository _commentRepo = SupabaseCommentRepository();
  final UserRepository _userRepo = SupabaseUserRepository();
  final KeywordFilterService _keywordFilter = const KeywordFilterService();

  RantModel? _rant;
  CommentModel? _comment;
  UserModel? _author;
  List<ReportModel> _reports = [];
  KeywordAnalysisResult? _analysis;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadItemData();
  }

  Future<void> _loadItemData() async {
    setState(() => _isLoading = true);
    final auth = context.read<AuthProvider>();
    if (auth.currentUser == null) return;

    try {
      final isRant = widget.targetType == 'rant';
      String authorId;

      if (isRant) {
        _rant = await _rantRepo.getRantById(widget.targetId, showRealAuthor: true);
        authorId = _rant?.authorId ?? '';
        if (_rant != null) {
          _analysis = _keywordFilter.analyze(_rant!.title, _rant!.body);
        }
      } else {
        _comment = await _commentRepo.getCommentById(widget.targetId);
        authorId = _comment?.authorId ?? '';
        if (_comment != null) {
          _analysis = _keywordFilter.analyze('', _comment!.body);
        }
      }

      if (authorId.isNotEmpty) {
        _author = await _userRepo.getUserById(authorId);
      }

      _reports = await _modService.getReportsForItem(
        auth.currentUser!,
        isRant ? ReportTargetType.rant : ReportTargetType.comment,
        widget.targetId,
      );

      if (mounted) setState(() => _isLoading = false);
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleApprove() async {
    final auth = context.read<AuthProvider>();
    if (auth.currentUser == null || _rant == null) return;

    try {
      await _modService.approveRant(
        moderator: auth.currentUser!,
        rantId: _rant!.id,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Rant approved! It is now published live on the courts.'),
            backgroundColor: AppColors.pickleballGreen,
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _handleRemove() async {
    final auth = context.read<AuthProvider>();
    if (auth.currentUser == null || _author == null) return;

    String selectedReason = 'Off-topic (not pickleball related)';
    bool withStrike = true;
    final noteController = TextEditingController();

    final willSuspend = (_author!.strikes + 1) >= 3;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.delete_forever_rounded, color: AppColors.dangerRed, size: 24),
                      const SizedBox(width: 8),
                      Text(
                        'Remove ${widget.targetType.toUpperCase()}',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  const Text(
                    'Select removal reason:',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  const SizedBox(height: 8),

                  DropdownButtonFormField<String>(
                    initialValue: selectedReason,
                    decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                    items: const [
                      DropdownMenuItem(value: 'Off-topic (not pickleball related)', child: Text('Off-topic (no pickleball content)')),
                      DropdownMenuItem(value: 'Hostile, unsportsmanlike, or harassment', child: Text('Hostile / Unsportsmanlike')),
                      DropdownMenuItem(value: 'Commercial spam or unauthorized promotion', child: Text('Commercial Spam / Bots')),
                      DropdownMenuItem(value: 'Misinformation or fake court rules', child: Text('Misinformation / Fake Rules')),
                      DropdownMenuItem(value: 'Excessive vulgarity or disrespect', child: Text('Excessive Profanity / Vulgarity')),
                    ],
                    onChanged: (val) {
                      if (val != null) setSheetState(() => selectedReason = val);
                    },
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: noteController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Specific Removal Note',
                      hintText: 'Explanation sent to the player...',
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Strike Toggle Checkbox
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: (withStrike && willSuspend)
                          ? AppColors.dangerRed.withValues(alpha: 0.12)
                          : Theme.of(ctx).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: (withStrike && willSuspend) ? AppColors.dangerRed : Colors.transparent,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Checkbox(
                              value: withStrike,
                              activeColor: AppColors.dangerRed,
                              onChanged: (val) {
                                setSheetState(() => withStrike = val ?? true);
                              },
                            ),
                            const Expanded(
                              child: Text(
                                'Issue 1 Strike to author',
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                              ),
                            ),
                          ],
                        ),
                        if (withStrike) ...[
                          Padding(
                            padding: const EdgeInsets.only(left: 48.0, bottom: 6),
                            child: Text(
                              willSuspend
                                  ? '⚠️ STRIKE 3 NOTICE: This author currently has 2 strikes. Adding this strike will automatically trigger a 7-DAY COURT SUSPENSION!'
                                  : 'Author currently has ${_author!.strikes} strike(s). 3 strikes triggers an automatic 7-day court suspension.',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: willSuspend ? FontWeight.w800 : FontWeight.w500,
                                color: willSuspend ? AppColors.dangerRed : Colors.grey.shade700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  PrimaryButton(
                    label: 'Confirm Removal',
                    variant: ButtonVariant.danger,
                    onPressed: () => Navigator.pop(ctx, true),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final reason = noteController.text.trim().isNotEmpty
            ? '$selectedReason: ${noteController.text.trim()}'
            : selectedReason;

        if (widget.targetType == 'rant') {
          await _modService.removeRant(
            moderator: auth.currentUser!,
            rantId: widget.targetId,
            reason: reason,
            withStrike: withStrike,
          );
        } else {
          await _modService.removeComment(
            moderator: auth.currentUser!,
            commentId: widget.targetId,
            reason: reason,
            withStrike: withStrike,
          );
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                willSuspend && withStrike
                    ? 'Item removed. Author reached 3 strikes and is SUSPENDED for 7 days.'
                    : 'Item removed successfully.',
              ),
              backgroundColor: willSuspend ? AppColors.dangerRed : AppColors.pickleballGreen,
            ),
          );
          context.pop();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
        }
      }
    }
  }

  Future<void> _handleWarn() async {
    final auth = context.read<AuthProvider>();
    if (auth.currentUser == null || _author == null) return;

    final controller = TextEditingController(text: 'Please keep all rants strictly focused on pickleball court play.');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Send Court Warning'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Warn @${_author!.username} without removing their post:'),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Warning Message'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.warningOrange, foregroundColor: Colors.white),
            child: const Text('Issue Warning'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await _modService.warnUser(
          moderator: auth.currentUser!,
          targetUserId: _author!.id,
          reason: controller.text.trim(),
          targetType: widget.targetType,
          targetId: widget.targetId,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Court warning delivered to player.')),
          );
        }
      } catch (_) {}
    }
  }

  Future<void> _handleDismiss() async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Dismiss Reports',
      message: 'Dismiss all open reports on this item as non-violating?',
      confirmText: 'Dismiss Reports',
    );

    if (confirmed == true && mounted) {
      final auth = context.read<AuthProvider>();
      if (auth.currentUser != null) {
        await _modService.dismissReports(
          moderator: auth.currentUser!,
          targetType: widget.targetType == 'rant' ? ReportTargetType.rant : ReportTargetType.comment,
          targetId: widget.targetId,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Disputes dismissed.')),
          );
          context.pop();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Reviewing Item')),
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              LoadingShimmer.card(height: 120),
              const SizedBox(height: 16),
              LoadingShimmer.card(height: 200),
            ],
          ),
        ),
      );
    }

    final isRant = widget.targetType == 'rant';
    final isAnonymous = _rant?.isAnonymous ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text('Review ${widget.targetType.toUpperCase()}'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ==========================================
            // REAL AUTHOR CALLOUT BOX
            // ==========================================
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isAnonymous
                    ? AppColors.ballYellow.withValues(alpha: isDark ? 0.2 : 0.15)
                    : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isAnonymous ? AppColors.ballYellowDark : theme.colorScheme.outline.withValues(alpha: 0.3),
                  width: isAnonymous ? 1.5 : 1.0,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.admin_panel_settings_rounded, color: AppColors.roleModerator, size: 20),
                      const SizedBox(width: 8),
                      const Text(
                        'MODERATOR REVEAL: REAL AUTHOR',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, letterSpacing: 0.8),
                      ),
                      if (isAnonymous) ...[
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.ballYellowDark,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'POSTED ANONYMOUSLY',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const Divider(height: 18),
                  if (_author != null) ...[
                    Row(
                      children: [
                        UserAvatar(
                          username: _author!.username,
                          avatarPath: _author!.avatarPath,
                          role: _author!.role,
                          skillLevel: _author!.skillLevel,
                          radius: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    '@${_author!.username}',
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                                  ),
                                  const SizedBox(width: 6),
                                  RoleBadge(role: _author!.role.toMap()),
                                ],
                              ),
                              Text(
                                '${_author!.email} • ${_author!.skillLevel.label} Player',
                                style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: _author!.strikes > 0
                                ? AppColors.dangerRed.withValues(alpha: 0.15)
                                : AppColors.pickleballGreen.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Strikes: ${_author!.strikes}/3',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: _author!.strikes > 0 ? AppColors.dangerRed : AppColors.pickleballGreen,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: Text(
                            'Approved Rants: ${_author!.approvedRantCount}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (_author!.isSuspended)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.dangerRed,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'CURRENTLY SUSPENDED',
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),

            // ==========================================
            // CONTENT PREVIEW
            // ==========================================
            const Text(
              'CONTENT DETAILS',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.grey, letterSpacing: 0.8),
            ),
            const SizedBox(height: 8),

            Card(
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isRant && _rant != null) ...[
                      Row(
                        children: [
                          MoodChip(mood: _rant!.moodTag.label, isCompact: true),
                          const SizedBox(width: 8),
                          Text(
                            _rant!.category.label,
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: theme.colorScheme.primary),
                          ),
                          const Spacer(),
                          IntensityMeter(intensity: _rant!.intensity, isCompact: true),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _rant!.title,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _rant!.body,
                        style: TextStyle(fontSize: 14.5, height: 1.45, color: theme.colorScheme.onSurface.withValues(alpha: 0.85)),
                      ),
                      if (_rant!.imagePath != null && _rant!.imagePath!.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            _rant!.imagePath!,
                            height: 160,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return Container(
                                height: 160,
                                width: double.infinity,
                                color: Colors.grey.withValues(alpha: 0.15),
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
                                color: Colors.grey.withValues(alpha: 0.15),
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
                    ] else if (_comment != null) ...[
                      const Text(
                        'Comment Content:',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.grey),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _comment!.body,
                        style: const TextStyle(fontSize: 15, height: 1.4, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // ==========================================
            // KEYWORD CHECK SCANNER RESULT
            // ==========================================
            if (_analysis != null) ...[
              const Text(
                'AUTOMATED CONTENT SCAN',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.grey, letterSpacing: 0.8),
              ),
              const SizedBox(height: 8),

              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _analysis!.shouldFlagPending
                      ? AppColors.warningOrange.withValues(alpha: 0.12)
                      : AppColors.pickleballGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _analysis!.shouldFlagPending ? AppColors.warningOrange : AppColors.pickleballGreen,
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _analysis!.isLikelyPickleball ? Icons.check_circle_rounded : Icons.cancel_rounded,
                          color: _analysis!.isLikelyPickleball ? AppColors.pickleballGreen : AppColors.dangerRed,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _analysis!.isLikelyPickleball
                              ? 'Pickleball keywords detected (${_analysis!.matchedPickleballKeywords.join(', ')})'
                              : 'NO pickleball keywords found in title or body!',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: _analysis!.isLikelyPickleball ? AppColors.pickleballGreenDark : AppColors.dangerRed,
                          ),
                        ),
                      ],
                    ),
                    if (_analysis!.hasBannedWords) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.report_problem_rounded, color: AppColors.dangerRed, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'Banned words found: ${_analysis!.matchedBannedWords.join(', ')}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.dangerRed),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
            ],

            // ==========================================
            // REPORTS DISPUTES BREAKDOWN (If reported)
            // ==========================================
            if (_reports.isNotEmpty) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'OPEN COMMUNITY REPORTS',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.grey, letterSpacing: 0.8),
                  ),
                  Text(
                    '${_reports.length} reports',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.dangerRed),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              ..._reports.map((r) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.dangerRed.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.dangerRed,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              r.reason.label,
                              style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            DateFormatter.timeAgo(r.createdAt),
                            style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withValues(alpha: 0.5)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Reported by @${r.reporterUsername ?? "Player"}',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                      if (r.note != null && r.note!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Note: "${r.note}"',
                          style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: theme.colorScheme.onSurface.withValues(alpha: 0.8)),
                        ),
                      ],
                    ],
                  ),
                );
              }),
              const SizedBox(height: 18),
            ],

            // ==========================================
            // MODERATOR ACTION BUTTONS
            // ==========================================
            const Text(
              'RULING & ACTIONS',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.grey, letterSpacing: 0.8),
            ),
            const SizedBox(height: 10),

            if (isRant && _rant?.status == RantStatus.pending) ...[
              PrimaryButton(
                label: 'Approve & Publish to Court',
                icon: Icons.check_circle_rounded,
                variant: ButtonVariant.primary,
                onPressed: _handleApprove,
              ),
              const SizedBox(height: 10),
            ],

            PrimaryButton(
              label: 'Remove Item (with optional Strike)',
              icon: Icons.delete_outline_rounded,
              variant: ButtonVariant.danger,
              onPressed: _handleRemove,
            ),
            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: PrimaryButton(
                    label: 'Warn Player',
                    icon: Icons.warning_amber_rounded,
                    variant: ButtonVariant.outline,
                    onPressed: _handleWarn,
                  ),
                ),
                if (_reports.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: PrimaryButton(
                      label: 'Dismiss Reports',
                      icon: Icons.shield_outlined,
                      variant: ButtonVariant.secondary,
                      onPressed: _handleDismiss,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
