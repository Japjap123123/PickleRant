import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/router/route_names.dart';
import '../../providers/auth_provider.dart';
import '../../services/moderation_service.dart';
import '../../widgets/loading_shimmer.dart';

class ModDashboardScreen extends StatefulWidget {
  const ModDashboardScreen({super.key});

  @override
  State<ModDashboardScreen> createState() => _ModDashboardScreenState();
}

class _ModDashboardScreenState extends State<ModDashboardScreen> {
  final ModerationService _modService = ModerationService();
  ModerationDashboardCounts? _counts;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCounts();
  }

  Future<void> _loadCounts() async {
    setState(() => _isLoading = true);
    final auth = context.read<AuthProvider>();
    if (auth.currentUser == null) return;

    try {
      final counts = await _modService.getDashboardCounts(auth.currentUser!);
      if (mounted) {
        setState(() {
          _counts = counts;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _navigateAndRefresh(String routeName) async {
    await context.pushNamed(routeName);
    if (mounted) {
      _loadCounts();
    }
  }

  Widget _buildMetricCard({
    required BuildContext context,
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: color.withValues(alpha: isDark ? 0.2 : 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(height: 12),
              Text(
                value,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Moderator Dashboard'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadCounts,
        color: AppColors.pickleballGreen,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Moderator Welcome Banner
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.pickleballGreen,
                      AppColors.pickleballGreenDark,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.pickleballGreen.withValues(alpha: 0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: Colors.white24,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.shield_rounded, color: Colors.white, size: 30),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Court Officer: ${user?.username ?? "Moderator"}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Keep rants honest, civil, and strictly about pickleball.',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Metrics Row
              const Text(
                'LIVE QUEUES',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.grey, letterSpacing: 0.8),
              ),
              const SizedBox(height: 10),

              if (_isLoading) ...[
                Row(
                  children: [
                    Expanded(child: LoadingShimmer.card(height: 110)),
                    const SizedBox(width: 12),
                    Expanded(child: LoadingShimmer.card(height: 110)),
                    const SizedBox(width: 12),
                    Expanded(child: LoadingShimmer.card(height: 110)),
                  ],
                ),
              ] else ...[
                Row(
                  children: [
                    _buildMetricCard(
                      context: context,
                      title: 'Pending Rants',
                      value: '${_counts?.pendingCount ?? 0}',
                      icon: Icons.hourglass_top_rounded,
                      color: AppColors.warningOrange,
                      onTap: () => _navigateAndRefresh(RouteNames.modPending),
                    ),
                    const SizedBox(width: 10),
                    _buildMetricCard(
                      context: context,
                      title: 'Open Reports',
                      value: '${_counts?.openReportsCount ?? 0}',
                      icon: Icons.report_problem_rounded,
                      color: AppColors.dangerRed,
                      onTap: () => _navigateAndRefresh(RouteNames.modReports),
                    ),
                    const SizedBox(width: 10),
                    _buildMetricCard(
                      context: context,
                      title: 'Actions (7d)',
                      value: '${_counts?.actionsThisWeekCount ?? 0}',
                      icon: Icons.history_rounded,
                      color: AppColors.infoBlue,
                      onTap: () => _navigateAndRefresh(RouteNames.modLogs),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 24),

              // Navigation Actions
              const Text(
                'MODERATION DESK',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.grey, letterSpacing: 0.8),
              ),
              const SizedBox(height: 10),

              Card(
                margin: EdgeInsets.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Column(
                  children: [
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.warningOrange.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.pending_actions_rounded, color: AppColors.warningOrange, size: 22),
                      ),
                      title: const Text('Pending Review Queue', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('New player trust checks and off-topic flagged rants.'),
                      trailing: Badge(
                        label: Text('${_counts?.pendingCount ?? 0}'),
                        backgroundColor: AppColors.warningOrange,
                        child: const Icon(Icons.chevron_right),
                      ),
                      onTap: () => _navigateAndRefresh(RouteNames.modPending),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.dangerRed.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.flag_rounded, color: AppColors.dangerRed, size: 22),
                      ),
                      title: const Text('Community Reports Queue', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('Reported line disputes, hostility, and spam.'),
                      trailing: Badge(
                        label: Text('${_counts?.openReportsCount ?? 0}'),
                        backgroundColor: AppColors.dangerRed,
                        child: const Icon(Icons.chevron_right),
                      ),
                      onTap: () => _navigateAndRefresh(RouteNames.modReports),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.infoBlue.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.list_alt_rounded, color: AppColors.infoBlue, size: 22),
                      ),
                      title: const Text('Moderation Audit Log', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('Complete log of approvals, strikes, suspensions, and removals.'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _navigateAndRefresh(RouteNames.modLogs),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.pickleballGreen.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.bar_chart_rounded, color: AppColors.pickleballGreen, size: 22),
                      ),
                      title: const Text('Moderation Analytics & Stats', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('Mood distribution, dispute trends, and top reported players.'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _navigateAndRefresh(RouteNames.modStats),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Court Rules Quick Reminder
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.gavel_rounded, size: 18, color: AppColors.pickleballGreen),
                        SizedBox(width: 8),
                        Text('Official Mod Protocol', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '• Trust rule: New users require 3 approved rants before instant publishing.\n'
                      '• Strikes: 1 = warning, 2 = final warning, 3 = automatic 7-day suspension.\n'
                      '• Anonymous rants: Real authors are always visible to you on review.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.45,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
