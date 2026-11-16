import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class GuidelinesScreen extends StatelessWidget {
  const GuidelinesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Community Guidelines'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.pickleballGreen.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.pickleballGreen.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.sports_tennis_rounded, color: AppColors.pickleballGreen, size: 36),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Keep It On the Court',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Picklerant is built for pickleball players to vent, celebrate, and debate. Here is how we keep the court fair.',
                        style: TextStyle(fontSize: 12, color: isDark ? Colors.grey[400] : Colors.grey[700]),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          _ruleCard(
            context: context,
            number: '1',
            title: 'Strictly Pickleball Content',
            description:
                'Every rant must relate directly to pickleball—courts, paddles, line calls, tournaments, kitchen infractions, or DUPR drama. Automatic keyword filters scan every post. Off-topic rants are held for moderator review.',
            icon: Icons.filter_alt_outlined,
            color: AppColors.pickleballGreen,
          ),
          const SizedBox(height: 12),

          _ruleCard(
            context: context,
            number: '2',
            title: 'New-Dinker Trust Rule',
            description:
                'To prevent spam and keep quality high, a new player’s first 3 rants are submitted to the Moderator Pending Queue. Once 3 rants are approved, you unlock instant publishing privileges!',
            icon: Icons.verified_user_outlined,
            color: AppColors.infoBlue,
          ),
          const SizedBox(height: 12),

          _ruleCard(
            context: context,
            number: '3',
            title: 'The 3-Strike Court Suspension',
            description:
                'Severe rule violations (harassment, hate speech, commercial spam) result in strikes issued by court moderators. Reaching 3 strikes triggers an automatic 7-day court suspension where you can read but cannot post, comment, or react.',
            icon: Icons.gavel_rounded,
            color: AppColors.dangerRed,
          ),
          const SizedBox(height: 12),

          _ruleCard(
            context: context,
            number: '4',
            title: 'Anonymous Dinkers are Protected',
            description:
                'You can post rants anonymously when you need to vent about local club drama without friction. Anonymous rants will never display your username or avatar to the public, nor will they appear on your public profile.',
            icon: Icons.visibility_off_outlined,
            color: AppColors.ballYellowDark,
          ),
          const SizedBox(height: 12),

          _ruleCard(
            context: context,
            number: '5',
            title: 'Good Sportsmanship First',
            description:
                'Rant with passion, but respect your fellow players. Challenge the line call or paddle tech, not the human behind it. Keep the court fun for everyone from beginners (2.0) to pros (5.0+).',
            icon: Icons.handshake_outlined,
            color: AppColors.warningOrange,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _ruleCard({
    required BuildContext context,
    required String number,
    required String title,
    required String description,
    required IconData icon,
    required Color color,
  }) {
    final theme = Theme.of(context);

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    number,
                    style: TextStyle(fontWeight: FontWeight.w900, color: color, fontSize: 14),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                ),
                Icon(icon, color: color, size: 20),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              description,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.4, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
