import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../data/models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/moderation_service.dart';
import '../../widgets/loading_shimmer.dart';
import '../../widgets/mood_chip.dart';
import '../../widgets/role_badge.dart';

class ModStatsScreen extends StatefulWidget {
  const ModStatsScreen({super.key});

  @override
  State<ModStatsScreen> createState() => _ModStatsScreenState();
}

class _ModStatsScreenState extends State<ModStatsScreen> {
  final ModerationService _modService = ModerationService();
  ModerationStatsData? _stats;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() => _isLoading = true);
    final auth = context.read<AuthProvider>();
    if (auth.currentUser == null) return;

    try {
      final stats = await _modService.getModerationStats(auth.currentUser!);
      if (mounted) {
        setState(() {
          _stats = stats;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Color generator for category pie slices
  final List<Color> _categoryColors = const [
    Color(0xFF2E9E4F),
    Color(0xFFE53935),
    Color(0xFFF2D230),
    Color(0xFF8E24AA),
    Color(0xFF00ACC1),
    Color(0xFF3949AB),
    Color(0xFFFF9800),
    Color(0xFF4CAF50),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Moderation Analytics'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadStats,
        color: AppColors.pickleballGreen,
        child: _isLoading
            ? ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  LoadingShimmer.card(height: 220),
                  const SizedBox(height: 16),
                  LoadingShimmer.card(height: 220),
                  const SizedBox(height: 16),
                  LoadingShimmer.card(height: 200),
                ],
              )
            : SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ==========================================
                    // 1. RANTS PER MOOD (BAR CHART)
                    // ==========================================
                    Card(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.bar_chart_rounded, color: AppColors.pickleballGreen, size: 20),
                                SizedBox(width: 8),
                                Text(
                                  'Rants per Mood Tag',
                                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Distribution of community sentiment across all rants',
                              style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
                            ),
                            const SizedBox(height: 24),
                            SizedBox(
                              height: 180,
                              child: BarChart(
                                BarChartData(
                                  alignment: BarChartAlignment.spaceAround,
                                  maxY: _getMaxMoodValue().toDouble() + 2,
                                  barTouchData: BarTouchData(enabled: true),
                                  titlesData: FlTitlesData(
                                    show: true,
                                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                    leftTitles: AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        reservedSize: 24,
                                        getTitlesWidget: (val, meta) => Text(
                                          '${val.toInt()}',
                                          style: const TextStyle(fontSize: 10, color: Colors.grey),
                                        ),
                                      ),
                                    ),
                                    bottomTitles: AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        getTitlesWidget: (value, meta) {
                                          final index = value.toInt();
                                          if (index < 0 || index >= MoodTag.values.length) return const SizedBox.shrink();
                                          final mood = MoodTag.values[index];
                                          return Padding(
                                            padding: const EdgeInsets.only(top: 6.0),
                                            child: Text(
                                              mood.label.substring(0, 3),
                                              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                  borderData: FlBorderData(show: false),
                                  gridData: FlGridData(
                                    show: true,
                                    drawVerticalLine: false,
                                    getDrawingHorizontalLine: (val) => FlLine(
                                      color: isDark ? Colors.white10 : Colors.black12,
                                      strokeWidth: 0.8,
                                    ),
                                  ),
                                  barGroups: List.generate(MoodTag.values.length, (i) {
                                    final mood = MoodTag.values[i];
                                    final count = _stats?.rantsByMood[mood.label] ?? 0;
                                    return BarChartGroupData(
                                      x: i,
                                      barRods: [
                                        BarChartRodData(
                                          toY: count.toDouble(),
                                          color: MoodChip.getMoodColor(mood.label),
                                          width: 18,
                                          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                                        ),
                                      ],
                                    );
                                  }),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ==========================================
                    // 2. RANTS PER CATEGORY (PIE CHART)
                    // ==========================================
                    Card(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.pie_chart_rounded, color: AppColors.ballYellowDark, size: 20),
                                SizedBox(width: 8),
                                Text(
                                  'Disputes by Category',
                                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Which court issues trigger the most heat',
                              style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 170,
                              child: PieChart(
                                PieChartData(
                                  sectionsSpace: 2,
                                  centerSpaceRadius: 36,
                                  sections: _buildCategorySections(),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            // Category legend
                            Wrap(
                              spacing: 12,
                              runSpacing: 6,
                              children: List.generate(RantCategory.values.length, (i) {
                                final cat = RantCategory.values[i];
                                final count = _stats?.rantsByCategory[cat.label] ?? 0;
                                final color = _categoryColors[i % _categoryColors.length];

                                return Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${cat.label} ($count)',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                );
                              }),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ==========================================
                    // 3. REPORTS PER DAY (LINE CHART)
                    // ==========================================
                    Card(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.show_chart_rounded, color: AppColors.dangerRed, size: 20),
                                SizedBox(width: 8),
                                Text(
                                  'Community Reports (Past 7 Days)',
                                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Volume of active disputes and line calls reported daily',
                              style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
                            ),
                            const SizedBox(height: 24),
                            SizedBox(
                              height: 170,
                              child: LineChart(
                                LineChartData(
                                  gridData: FlGridData(
                                    show: true,
                                    drawVerticalLine: false,
                                    getDrawingHorizontalLine: (val) => FlLine(
                                      color: isDark ? Colors.white10 : Colors.black12,
                                      strokeWidth: 0.8,
                                    ),
                                  ),
                                  titlesData: FlTitlesData(
                                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                    leftTitles: AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        reservedSize: 22,
                                        getTitlesWidget: (v, m) => Text(
                                          '${v.toInt()}',
                                          style: const TextStyle(fontSize: 10, color: Colors.grey),
                                        ),
                                      ),
                                    ),
                                    bottomTitles: AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        getTitlesWidget: (val, meta) {
                                          final spots = _stats?.reportsPerDay ?? [];
                                          final i = val.toInt();
                                          if (i < 0 || i >= spots.length) return const SizedBox.shrink();
                                          final dateStr = spots[i]['report_date'] as String? ?? '';
                                          final parts = dateStr.split('-');
                                          final monthDay = parts.length >= 3 ? '${parts[1]}/${parts[2]}' : dateStr;
                                          return Padding(
                                            padding: const EdgeInsets.only(top: 6.0),
                                            child: Text(monthDay, style: const TextStyle(fontSize: 10)),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                  borderData: FlBorderData(show: false),
                                  lineBarsData: [
                                    LineChartBarData(
                                      spots: _buildReportLineSpots(),
                                      isCurved: true,
                                      color: AppColors.dangerRed,
                                      barWidth: 3,
                                      isStrokeCapRound: true,
                                      dotData: const FlDotData(show: true),
                                      belowBarData: BarAreaData(
                                        show: true,
                                        color: AppColors.dangerRed.withValues(alpha: 0.15),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ==========================================
                    // 4. TOP REPORTED PLAYERS
                    // ==========================================
                    Card(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.warning_amber_rounded, color: AppColors.warningOrange, size: 20),
                                SizedBox(width: 8),
                                Text(
                                  'Top Reported Players',
                                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Players with the most community line disputes and reports',
                              style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
                            ),
                            const SizedBox(height: 12),
                            if ((_stats?.topReportedUsers ?? []).isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 12.0),
                                child: Text('No players have been reported. Clean courts!'),
                              )
                            else
                              ...(_stats?.topReportedUsers ?? []).map((u) {
                                final username = u['username'] as String? ?? 'Player';
                                final reports = (u['total_reports'] as num).toInt();
                                final strikes = (u['strikes'] as num?)?.toInt() ?? 0;
                                final status = u['status'] as String? ?? 'active';
                                final role = u['role'] as String? ?? 'user';

                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 6.0),
                                  child: Row(
                                    children: [
                                      Text(
                                        '@$username',
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                      ),
                                      const SizedBox(width: 6),
                                      RoleBadge(role: role),
                                      const Spacer(),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: AppColors.dangerRed.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          '$reports Reports • $strikes Strikes',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.dangerRed,
                                          ),
                                        ),
                                      ),
                                      if (status == 'suspended') ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppColors.dangerRed,
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: const Text(
                                            'SUSPENDED',
                                            style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              }),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
      ),
    );
  }

  int _getMaxMoodValue() {
    int max = 5;
    for (final mood in MoodTag.values) {
      final val = _stats?.rantsByMood[mood.label] ?? 0;
      if (val > max) max = val;
    }
    return max;
  }

  List<PieChartSectionData> _buildCategorySections() {
    final sections = <PieChartSectionData>[];
    for (int i = 0; i < RantCategory.values.length; i++) {
      final cat = RantCategory.values[i];
      final count = _stats?.rantsByCategory[cat.label] ?? 0;
      if (count > 0) {
        sections.add(
          PieChartSectionData(
            value: count.toDouble(),
            color: _categoryColors[i % _categoryColors.length],
            title: '$count',
            radius: 40,
            titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white),
          ),
        );
      }
    }
    if (sections.isEmpty) {
      sections.add(
        PieChartSectionData(value: 1, color: Colors.grey.shade400, title: '0', radius: 36),
      );
    }
    return sections;
  }

  List<FlSpot> _buildReportLineSpots() {
    final list = _stats?.reportsPerDay ?? [];
    if (list.isEmpty) {
      return [const FlSpot(0, 0), const FlSpot(1, 0), const FlSpot(2, 0)];
    }
    return List.generate(list.length, (i) {
      final count = (list[i]['count'] as num).toDouble();
      return FlSpot(i.toDouble(), count);
    });
  }
}
