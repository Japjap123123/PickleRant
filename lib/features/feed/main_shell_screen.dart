import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/router/route_names.dart';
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
    final unread = notifProvider.unreadCount;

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
              label: 'Feed',
            ),
            const NavigationDestination(
              icon: Icon(Icons.search_outlined),
              selectedIcon: Icon(Icons.search, color: AppColors.pickleballGreen),
              label: 'Search',
            ),
            const NavigationDestination(
              icon: Icon(Icons.add_circle_outline),
              selectedIcon: Icon(Icons.add_circle, color: AppColors.pickleballGreen),
              label: 'Rant',
            ),
            NavigationDestination(
              icon: unread > 0
                  ? Badge(
                      label: Text('$unread'),
                      child: const Icon(Icons.notifications_outlined),
                    )
                  : const Icon(Icons.notifications_outlined),
              selectedIcon: unread > 0
                  ? Badge(
                      label: Text('$unread'),
                      child: const Icon(Icons.notifications, color: AppColors.pickleballGreen),
                    )
                  : const Icon(Icons.notifications, color: AppColors.pickleballGreen),
              label: 'Alerts',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person, color: AppColors.pickleballGreen),
              label: 'Profile',
            ),
          ],
        ),
      ),
      drawer: _buildDrawer(context, auth),
    );
  }

  Widget? _buildDrawer(BuildContext context, AuthProvider auth) {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              color: AppColors.pickleballGreen.withValues(alpha: 0.1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.sports_tennis, size: 40, color: AppColors.pickleballGreen),
                  const SizedBox(height: 12),
                  Text(
                    'Picklerant Courts',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Role: ${auth.currentRole.toUpperCase()}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: auth.isAdmin
                          ? AppColors.roleAdmin
                          : (auth.isModerator ? AppColors.roleModerator : AppColors.roleUser),
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: const Text('Pickleball Glossary'),
              onTap: () {
                Navigator.pop(context);
                context.pushNamed(RouteNames.glossary);
              },
            ),
            ListTile(
              leading: const Icon(Icons.leaderboard_outlined),
              title: const Text('Court Leaderboard'),
              onTap: () {
                Navigator.pop(context);
                context.pushNamed(RouteNames.leaderboard);
              },
            ),
            ListTile(
              leading: const Icon(Icons.bookmark_outline),
              title: const Text('Saved Rants'),
              onTap: () {
                Navigator.pop(context);
                context.pushNamed(RouteNames.savedRants);
              },
            ),
            ListTile(
              leading: const Icon(Icons.rule_outlined),
              title: const Text('Community Guidelines'),
              onTap: () {
                Navigator.pop(context);
                context.pushNamed(RouteNames.guidelines);
              },
            ),
            if (auth.isModerator) ...[
              const Divider(),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'MODERATION',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.shield_outlined, color: AppColors.roleModerator),
                title: const Text('Mod Dashboard'),
                onTap: () {
                  Navigator.pop(context);
                  context.pushNamed(RouteNames.modDashboard);
                },
              ),
              ListTile(
                leading: const Icon(Icons.pending_actions_outlined, color: AppColors.roleModerator),
                title: const Text('Pending Queue'),
                onTap: () {
                  Navigator.pop(context);
                  context.pushNamed(RouteNames.modPending);
                },
              ),
              ListTile(
                leading: const Icon(Icons.report_problem_outlined, color: AppColors.roleModerator),
                title: const Text('Reports Queue'),
                onTap: () {
                  Navigator.pop(context);
                  context.pushNamed(RouteNames.modReports);
                },
              ),
            ],
            if (auth.isAdmin) ...[
              const Divider(),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'ADMIN',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.admin_panel_settings_outlined, color: AppColors.roleAdmin),
                title: const Text('Manage Users'),
                onTap: () {
                  Navigator.pop(context);
                  context.pushNamed(RouteNames.adminUsers);
                },
              ),
            ],
            const Spacer(),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Settings'),
              onTap: () {
                Navigator.pop(context);
                context.pushNamed(RouteNames.settings);
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: AppColors.dangerRed),
              title: const Text('Sign Out', style: TextStyle(color: AppColors.dangerRed)),
              onTap: () async {
                Navigator.pop(context);
                await auth.logout();
                if (context.mounted) {
                  context.goNamed(RouteNames.login);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
