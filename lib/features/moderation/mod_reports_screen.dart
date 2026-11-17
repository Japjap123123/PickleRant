import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/router/route_names.dart';
import '../../core/utils/date_formatter.dart';
import '../../providers/auth_provider.dart';
import '../../services/moderation_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_shimmer.dart';

class ModReportsScreen extends StatefulWidget {
  const ModReportsScreen({super.key});

  @override
  State<ModReportsScreen> createState() => _ModReportsScreenState();
}

class _ModReportsScreenState extends State<ModReportsScreen> {
  final ModerationService _modService = ModerationService();
  List<Map<String, dynamic>> _reportsQueue = [];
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
      final queue = await _modService.getReportsQueue(auth.currentUser!);
      if (mounted) {
        setState(() {
          _reportsQueue = queue;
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
        title: const Text('Disputes & Reports Queue'),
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
                  child: LoadingShimmer.card(height: 120),
                ),
              )
            : _hasError && _reportsQueue.isEmpty
                ? EmptyState(
                    icon: Icons.wifi_off_rounded,
                    title: 'No connection. Try again.',
                    message: 'Could not load the reports queue.',
                    actionLabel: 'Retry',
                    onActionPressed: _loadQueue,
                  )
                : _reportsQueue.isEmpty
                ? EmptyState(
                    icon: Icons.verified_user_outlined,
                    iconColor: AppColors.pickleballGreen,
                    title: AppConstants.emptyReportsText,
                    message: AppConstants.emptyReportsSubtext,
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _reportsQueue.length,
                    itemBuilder: (context, index) {
                      final item = _reportsQueue[index];
                      final targetType = item['target_type'] as String;
                      final targetId = item['target_id'] as String;
                      final reportCount = (item['report_count'] as num).toInt();
                      final snippet = item['target_snippet'] as String? ?? 'Content removed or unavailable';
                      final author = item['author_username'] as String? ?? 'Player';
                      final latestTime = DateTime.tryParse(item['latest_report_time'] as String? ?? '') ?? DateTime.now();

                      final isRant = targetType == 'rant';

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(
                            color: AppColors.dangerRed,
                            width: 1.2,
                          ),
                        ),
                        child: InkWell(
                          onTap: () async {
                            await context.pushNamed(
                              RouteNames.modReview,
                              pathParameters: {
                                'targetType': targetType,
                                'targetId': targetId,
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
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: isRant
                                            ? AppColors.pickleballGreen.withValues(alpha: 0.15)
                                            : AppColors.infoBlue.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        isRant ? 'RANT' : 'COMMENT',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: isRant ? AppColors.pickleballGreen : AppColors.infoBlue,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppColors.dangerRed.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.flag_rounded, size: 12, color: AppColors.dangerRed),
                                          const SizedBox(width: 4),
                                          Text(
                                            '$reportCount ${reportCount == 1 ? "Report" : "Reports"}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.dangerRed,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),

                                Text(
                                  snippet,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),

                                Row(
                                  children: [
                                    Text(
                                      'Author: @$author',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      'Latest: ${DateFormatter.timeAgo(latestTime)}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                                      ),
                                    ),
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
