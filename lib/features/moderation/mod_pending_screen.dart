import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/router/route_names.dart';
import '../../core/utils/date_formatter.dart';
import '../../data/models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/moderation_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_shimmer.dart';
import '../../widgets/mood_chip.dart';
import '../../widgets/user_avatar.dart';

class ModPendingScreen extends StatefulWidget {
  const ModPendingScreen({super.key});

  @override
  State<ModPendingScreen> createState() => _ModPendingScreenState();
}

class _ModPendingScreenState extends State<ModPendingScreen> {
  final ModerationService _modService = ModerationService();
  List<RantModel> _pendingRants = [];
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _loadQueue();
  }

  Future<void> _loadQueue() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    final auth = context.read<AuthProvider>();
    if (auth.currentUser == null) return;

    try {
      final queue = await _modService.getPendingQueue(auth.currentUser!);
      if (mounted) {
        setState(() {
          _pendingRants = queue;
          _isLoading = false;
          _hasError = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No connection. Try again.'),
            backgroundColor: AppColors.dangerRed,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pending Queue'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadQueue,
        color: AppColors.pickleballGreen,
        child: _isLoading
            ? ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: 4,
                itemBuilder: (_, _) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: LoadingShimmer.card(height: 130),
                ),
              )
            : _hasError && _pendingRants.isEmpty
                ? EmptyState(
                    icon: Icons.wifi_off_rounded,
                    title: 'No connection. Try again.',
                    message: 'Could not load the pending moderation queue.',
                    actionLabel: 'Retry',
                    onActionPressed: _loadQueue,
                  )
                : _pendingRants.isEmpty
                ? EmptyState(
                    icon: Icons.check_circle_outline_rounded,
                    iconColor: AppColors.pickleballGreen,
                    title: AppConstants.emptyPendingText,
                    message: AppConstants.emptyPendingSubtext,
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _pendingRants.length,
                    itemBuilder: (context, index) {
                      final rant = _pendingRants[index];

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: rant.flaggedOffTopic
                                ? AppColors.warningOrange.withValues(alpha: 0.6)
                                : theme.colorScheme.outline.withValues(alpha: 0.2),
                          ),
                        ),
                        child: InkWell(
                          onTap: () async {
                            await context.pushNamed(
                              RouteNames.modReview,
                              pathParameters: {
                                'targetType': 'rant',
                                'targetId': rant.id,
                              },
                            );
                            _loadQueue();
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    UserAvatar(
                                      username: rant.authorUsername ?? 'Player',
                                      avatarPath: rant.authorAvatarPath,
                                      radius: 16,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            rant.authorUsername ?? 'Player',
                                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                                          ),
                                          Text(
                                            DateFormatter.timeAgo(rant.createdAt),
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    MoodChip(mood: rant.moodTag.label, isCompact: true),
                                  ],
                                ),
                                const SizedBox(height: 10),

                                // Off-Topic or Trust Period Flag
                                if (rant.flaggedOffTopic) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    margin: const EdgeInsets.only(bottom: 8),
                                    decoration: BoxDecoration(
                                      color: AppColors.warningOrange.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.warning_amber_rounded, size: 13, color: AppColors.warningOrange),
                                        SizedBox(width: 4),
                                        Text(
                                          'FLAGGED: No pickleball keywords',
                                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.warningOrange),
                                        ),
                                      ],
                                    ),
                                  ),
                                ] else ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    margin: const EdgeInsets.only(bottom: 8),
                                    decoration: BoxDecoration(
                                      color: AppColors.infoBlue.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      'TRUST RULE: New player submission',
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.infoBlue),
                                    ),
                                  ),
                                ],

                                Text(
                                  rant.title,
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  rant.body,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 10),

                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text(
                                      'Review submission',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(Icons.arrow_forward_rounded, size: 14, color: theme.colorScheme.primary),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
