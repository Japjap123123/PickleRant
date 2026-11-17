import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/router/route_names.dart';
import '../../data/repositories/rant_repository.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/intensity_meter.dart';
import '../../widgets/loading_shimmer.dart';

class CourtLeaderboardScreen extends StatefulWidget {
  const CourtLeaderboardScreen({super.key});

  @override
  State<CourtLeaderboardScreen> createState() => _CourtLeaderboardScreenState();
}

class _CourtLeaderboardScreenState extends State<CourtLeaderboardScreen> {
  final RantRepository _rantRepo = SupabaseRantRepository();
  List<Map<String, dynamic>> _leaderboard = [];
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _loadLeaderboard();
  }

  Future<void> _loadLeaderboard() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    try {
      final list = await _rantRepo.getCourtLeaderboard(limit: 25);
      if (mounted) {
        setState(() {
          _leaderboard = list;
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
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Court Heat Leaderboard'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadLeaderboard,
        color: AppColors.pickleballGreen,
        child: _isLoading
            ? ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: 6,
                itemBuilder: (_, _) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: LoadingShimmer.card(height: 75),
                ),
              )
            : _hasError && _leaderboard.isEmpty
                ? Center(
                    child: EmptyState(
                      icon: Icons.wifi_off_rounded,
                      title: 'No connection. Try again.',
                      message: 'Unable to load the court leaderboard right now.',
                      actionLabel: 'Retry',
                      onActionPressed: _loadLeaderboard,
                    ),
                  )
                : _leaderboard.isEmpty
                ? const Center(
                    child: EmptyState(
                      icon: Icons.leaderboard_outlined,
                      title: 'No Court Data',
                      message: 'Courts will appear here as players mention them in their rants.',
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _leaderboard.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E2822) : const Color(0xFFEDF5EF),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.pickleballGreen.withValues(alpha: 0.25)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.local_fire_department_rounded, color: AppColors.dangerRed, size: 28),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Saltiest Pickleball Courts',
                                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Ranked by total community rants and average drama intensity.',
                                        style: TextStyle(fontSize: 12, color: isDark ? Colors.grey[400] : Colors.grey[600]),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      final item = _leaderboard[index - 1];
                      final rank = index;
                      final courtName = item['court_name'] as String? ?? 'Court';
                      final count = (item['rant_count'] as num?)?.toInt() ?? 0;
                      final avgIntensity = (item['avg_intensity'] as num?)?.toDouble() ?? 1.0;
                      final saltyCount = (item['salty_count'] as num?)?.toInt() ?? 0;
                      final victoryCount = (item['victory_count'] as num?)?.toInt() ?? 0;

                      Color rankColor;
                      if (rank == 1) {
                        rankColor = AppColors.ballYellow;
                      } else if (rank == 2) {
                        rankColor = Colors.grey[400]!;
                      } else if (rank == 3) {
                        rankColor = Colors.brown[300]!;
                      } else {
                        rankColor = isDark ? Colors.grey[700]! : Colors.grey[300]!;
                      }

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            context.goNamed(RouteNames.search);
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: rankColor.withValues(alpha: 0.25),
                                        shape: BoxShape.circle,
                                        border: Border.all(color: rankColor, width: 1.5),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        '#$rank',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 13,
                                          color: rank == 1 ? Colors.amber[800] : (isDark ? Colors.white : Colors.black87),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            courtName,
                                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                          Row(
                                            children: [
                                              Text(
                                                '$count total rants',
                                                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                              ),
                                              const SizedBox(width: 8),
                                              const Text('•', style: TextStyle(color: Colors.grey)),
                                              const SizedBox(width: 8),
                                              const Text(
                                                'Drama Heat: ',
                                                style: TextStyle(fontSize: 11, color: Colors.grey),
                                              ),
                                              IntensityMeter(intensity: avgIntensity.round(), isCompact: true),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                // Salty vs Victory breakdown row
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppColors.dangerRed.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.3)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.whatshot_rounded, color: AppColors.dangerRed, size: 14),
                                          const SizedBox(width: 4),
                                          Text(
                                            '$saltyCount Salty',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.dangerRed,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppColors.pickleballGreen.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: AppColors.pickleballGreen.withValues(alpha: 0.3)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.emoji_events_rounded, color: AppColors.pickleballGreen, size: 14),
                                          const SizedBox(width: 4),
                                          Text(
                                            '$victoryCount Victory',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.pickleballGreen,
                                            ),
                                          ),
                                        ],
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
