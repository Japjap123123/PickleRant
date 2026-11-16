import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/date_formatter.dart';
import '../../data/models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/moderation_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_shimmer.dart';

class ModLogsScreen extends StatefulWidget {
  const ModLogsScreen({super.key});

  @override
  State<ModLogsScreen> createState() => _ModLogsScreenState();
}

class _ModLogsScreenState extends State<ModLogsScreen> {
  final ModerationService _modService = ModerationService();
  List<ModerationLogModel> _logs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    setState(() => _isLoading = true);
    final auth = context.read<AuthProvider>();
    if (auth.currentUser == null) return;

    try {
      final logs = await _modService.getModerationLogs(auth.currentUser!);
      if (mounted) {
        setState(() {
          _logs = logs;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Color _getActionColor(String action) {
    switch (action.toLowerCase()) {
      case 'approve':
        return AppColors.pickleballGreen;
      case 'remove':
      case 'remove_comment':
        return AppColors.dangerRed;
      case 'suspend':
        return Colors.deepOrange;
      case 'strike':
        return Colors.orange;
      case 'warn':
        return AppColors.ballYellowDark;
      case 'dismiss_reports':
        return AppColors.infoBlue;
      default:
        return Colors.grey;
    }
  }

  IconData _getActionIcon(String action) {
    switch (action.toLowerCase()) {
      case 'approve':
        return Icons.check_circle_outline_rounded;
      case 'remove':
      case 'remove_comment':
        return Icons.delete_outline_rounded;
      case 'suspend':
        return Icons.block_rounded;
      case 'strike':
        return Icons.warning_amber_rounded;
      case 'warn':
        return Icons.notifications_none_rounded;
      case 'dismiss_reports':
        return Icons.done_all_rounded;
      default:
        return Icons.history_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Moderation Audit Log'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadLogs,
        color: AppColors.pickleballGreen,
        child: _isLoading
            ? ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: 6,
                itemBuilder: (_, _) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: LoadingShimmer.card(height: 90),
                ),
              )
            : _logs.isEmpty
                ? const EmptyState(
                    icon: Icons.history_rounded,
                    title: 'No actions logged yet.',
                    message: 'All moderation actions, strikes, and approvals will appear here.',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _logs.length,
                    itemBuilder: (context, index) {
                      final log = _logs[index];
                      final color = _getActionColor(log.action);
                      final icon = _getActionIcon(log.action);

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        child: Padding(
                          padding: const EdgeInsets.all(14.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: color.withValues(alpha: 0.3)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(icon, size: 13, color: color),
                                        const SizedBox(width: 4),
                                        Text(
                                          log.action.toUpperCase().replaceAll('_', ' '),
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w900,
                                            color: color,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    DateFormatter.timeAgo(log.createdAt),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),

                              RichText(
                                text: TextSpan(
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                  children: [
                                    TextSpan(
                                      text: '@${log.moderatorUsername ?? "Moderator"}',
                                      style: const TextStyle(fontWeight: FontWeight.w800),
                                    ),
                                    const TextSpan(text: ' actioned on '),
                                    TextSpan(
                                      text: '@${log.targetUsername ?? "Player"}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (log.reason != null && log.reason!.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Reason: ${log.reason!}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontStyle: FontStyle.italic,
                                    color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
