import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/date_formatter.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/status_banner.dart';

class MainShellScreen extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const MainShellScreen({
    super.key,
    required this.navigationShell,
  });

  void _onTap(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final notifProvider = context.watch<NotificationProvider>();
    final currentUserId = auth.currentUser?.id;

    // Keep Realtime notifications subscription synced with logged-in user
    if (notifProvider.subscribedUserId != currentUserId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          context.read<NotificationProvider>().ensureSubscribed(currentUserId);
        }
      });
    }

    return Scaffold(
      body: SafeArea(
        top: auth.isSuspended,
        bottom: false,
        child: Column(
          children: [
            if (auth.isSuspended)
              StatusBanner.suspended(
                untilDate: auth.suspendedUntil != null
                    ? DateFormatter.formatDateTime(auth.suspendedUntil!)
                    : '7 days',
              ),
            Expanded(child: navigationShell),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: _onTap,
          indicatorColor: AppColors.pickleballGreen.withValues(alpha: 0.18),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.sports_tennis_outlined),
              selectedIcon: Icon(Icons.sports_tennis, color: AppColors.pickleballGreen),
              label: 'Home',
            ),
            const NavigationDestination(
              icon: Icon(Icons.emoji_events_outlined),
              selectedIcon: Icon(Icons.emoji_events, color: AppColors.pickleballGreen),
              label: 'Leaderboard',
            ),
            NavigationDestination(
              icon: Container(
                width: 42,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.pickleballGreen,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.pickleballGreen.withValues(alpha: 0.35),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(Icons.add_rounded, color: Colors.white, size: 22),
              ),
              selectedIcon: Container(
                width: 42,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.pickleballGreen,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.add_rounded, color: Colors.white, size: 22),
              ),
              label: 'Create',
            ),
            const NavigationDestination(
              icon: Icon(Icons.search_outlined),
              selectedIcon: Icon(Icons.search, color: AppColors.pickleballGreen),
              label: 'Search',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person, color: AppColors.pickleballGreen),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
