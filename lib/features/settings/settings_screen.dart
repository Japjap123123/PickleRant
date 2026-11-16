import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_colors.dart';
import '../../core/router/route_names.dart';
import '../../core/theme/theme_provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/seed_service.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/role_badge.dart';
import '../../widgets/user_avatar.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isResetting = false;
  bool _notifyReactions = true;
  bool _notifyModeration = true;

  @override
  void initState() {
    super.initState();
    _loadNotificationPrefs();
  }

  Future<void> _loadNotificationPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _notifyReactions = prefs.getBool('pref_notify_reactions') ?? true;
      _notifyModeration = prefs.getBool('pref_notify_moderation') ?? true;
    });
  }

  Future<void> _updateNotificationPref(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  Future<void> _handleResetDemoData() async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Reset Demo Data?',
      message:
          'This will clear all custom rants and restore the seed pickleball users, 28 rants, 25 glossary terms, and sample moderation logs.',
      confirmText: 'Reset Database',
      isDestructive: true,
      icon: Icons.restore_rounded,
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isResetting = true);
    try {
      final seedService = SeedService();
      await seedService.resetDemoData();

      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      await auth.login('admin@picklerant.com', 'AdminPass123!');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Demo database reset successfully! Seed accounts and rants restored.'),
            backgroundColor: AppColors.pickleballGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error resetting data: $e'), backgroundColor: AppColors.dangerRed),
        );
      }
    } finally {
      if (mounted) setState(() => _isResetting = false);
    }
  }

  Future<void> _showChangePasswordDialog() async {
    final oldPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    bool obscureOld = true;
    bool obscureNew = true;
    bool isSubmitting = false;

    await showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.lock_reset_rounded, color: AppColors.pickleballGreen),
                SizedBox(width: 8),
                Text('Change Password'),
              ],
            ),
            content: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: oldPasswordController,
                      obscureText: obscureOld,
                      decoration: InputDecoration(
                        labelText: 'Current Password',
                        suffixIcon: IconButton(
                          icon: Icon(obscureOld ? Icons.visibility_off : Icons.visibility, size: 18),
                          onPressed: () => setDialogState(() => obscureOld = !obscureOld),
                        ),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'Current password required';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: newPasswordController,
                      obscureText: obscureNew,
                      decoration: InputDecoration(
                        labelText: 'New Password',
                        helperText: 'At least 8 characters',
                        suffixIcon: IconButton(
                          icon: Icon(obscureNew ? Icons.visibility_off : Icons.visibility, size: 18),
                          onPressed: () => setDialogState(() => obscureNew = !obscureNew),
                        ),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().length < 8) return 'Password must be at least 8 characters';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: confirmPasswordController,
                      obscureText: obscureNew,
                      decoration: const InputDecoration(labelText: 'Confirm New Password'),
                      validator: (val) {
                        if (val != newPasswordController.text) return 'Passwords do not match';
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.pickleballGreen,
                  foregroundColor: Colors.white,
                ),
                onPressed: isSubmitting
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setDialogState(() => isSubmitting = true);

                        final auth = context.read<AuthProvider>();
                        final success = await auth.changePassword(
                          oldPassword: oldPasswordController.text,
                          newPassword: newPasswordController.text,
                        );

                        if (context.mounted) {
                          setDialogState(() => isSubmitting = false);
                          if (success) {
                            Navigator.pop(dialogCtx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Password changed successfully!'),
                                backgroundColor: AppColors.pickleballGreen,
                              ),
                            );
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(auth.errorMessage ?? 'Failed to change password'),
                                backgroundColor: AppColors.dangerRed,
                              ),
                            );
                          }
                        }
                      },
                child: isSubmitting
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Save Password'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _handleLogout() async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Sign Out?',
      message: 'Are you sure you want to log out of Picklerant?',
      confirmText: 'Sign Out',
      isDestructive: false,
      icon: Icons.logout_rounded,
    );

    if (confirmed == true && mounted) {
      await context.read<AuthProvider>().logout();
      if (mounted) {
        context.goNamed(RouteNames.login);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // User Card if logged in
          if (user != null) ...[
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    UserAvatar(
                      avatarPath: user.avatarPath,
                      username: user.username,
                      radius: 28,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  '@${user.username}',
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              RoleBadge(role: user.role.toMap()),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user.email,
                            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],

          // Preferences Section
          _sectionHeader('APPEARANCE & THEME'),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Icon(
                    isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                    color: AppColors.pickleballGreen,
                  ),
                  title: const Text('Dark Mode', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    isDark ? 'Dark theme enabled' : 'Light theme enabled',
                    style: const TextStyle(fontSize: 12),
                  ),
                  activeThumbColor: AppColors.pickleballGreen,
                  value: themeProvider.isDarkMode,
                  onChanged: (val) => themeProvider.setThemeMode(val ? ThemeMode.dark : ThemeMode.light),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Notification Toggles Section
          _sectionHeader('NOTIFICATIONS & ALERTS'),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.thumb_up_alt_outlined, color: AppColors.pickleballGreen),
                  title: const Text('Reactions & Comment Alerts', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Notify when someone reacts or replies to your rants', style: TextStyle(fontSize: 12)),
                  activeThumbColor: AppColors.pickleballGreen,
                  value: _notifyReactions,
                  onChanged: (val) {
                    setState(() => _notifyReactions = val);
                    _updateNotificationPref('pref_notify_reactions', val);
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.gavel_outlined, color: AppColors.pickleballGreen),
                  title: const Text('Court Disciplinary Notices', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Receive warnings, strike alerts, and approval notices', style: TextStyle(fontSize: 12)),
                  activeThumbColor: AppColors.pickleballGreen,
                  value: _notifyModeration,
                  onChanged: (val) {
                    setState(() => _notifyModeration = val);
                    _updateNotificationPref('pref_notify_moderation', val);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Account & Security Section
          if (auth.isAuthenticated) ...[
            _sectionHeader('ACCOUNT & SECURITY'),
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: ListTile(
                leading: const Icon(Icons.password_rounded, color: AppColors.pickleballGreen),
                title: const Text('Change Password', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Update your court login password', style: TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                onTap: _showChangePasswordDialog,
              ),
            ),
            const SizedBox(height: 20),
          ],

          // Court & Discovery Section
          _sectionHeader('COURT RESOURCES'),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.rule_folder_outlined, color: AppColors.pickleballGreen),
                  title: const Text('Community Guidelines', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Court etiquette, 3-strike rules, and trust rules', style: TextStyle(fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                  onTap: () => context.pushNamed(RouteNames.guidelines),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.menu_book_outlined, color: AppColors.pickleballGreen),
                  title: const Text('Pickleball Glossary', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('25 official pickleball terms and definitions', style: TextStyle(fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                  onTap: () => context.pushNamed(RouteNames.glossary),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.leaderboard_outlined, color: AppColors.pickleballGreen),
                  title: const Text('Court Heat Leaderboard', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Most active and drama-filled courts with Salty vs Victory counts', style: TextStyle(fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                  onTap: () => context.pushNamed(RouteNames.leaderboard),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Moderation & Admin Section (if privileged)
          if (auth.isModerator || auth.isAdmin) ...[
            _sectionHeader('OFFICIALS & MANAGEMENT'),
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Column(
                children: [
                  if (auth.isModerator)
                    ListTile(
                      leading: const Icon(Icons.shield_outlined, color: AppColors.roleModerator),
                      title: const Text('Moderator Dashboard', style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: const Text('Review pending queue, disputes, and charts', style: TextStyle(fontSize: 12)),
                      trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                      onTap: () => context.pushNamed(RouteNames.modDashboard),
                    ),
                  if (auth.isAdmin) ...[
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.admin_panel_settings_outlined, color: AppColors.roleAdmin),
                      title: const Text('User Management', style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: const Text('Promote moderators, suspend, and ban users', style: TextStyle(fontSize: 12)),
                      trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                      onTap: () => context.pushNamed(RouteNames.adminUsers),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],

          // Database & Demo Section
          _sectionHeader('DATA & RESET'),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              leading: _isResetting
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.warningOrange),
                    )
                  : const Icon(Icons.restore_page_outlined, color: AppColors.warningOrange),
              title: const Text('Reset Demo Data', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Restore initial seed accounts, rants, and comments', style: TextStyle(fontSize: 12)),
              trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
              onTap: _isResetting ? null : _handleResetDemoData,
            ),
          ),
          const SizedBox(height: 20),

          // About Section
          _sectionHeader('ABOUT'),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.sports_tennis_rounded, color: AppColors.pickleballGreen, size: 24),
                      SizedBox(width: 8),
                      Text('Picklerant v1.0.0', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'A local-only social app for pickleball players to rant, celebrate, and debate. Built strictly with SQLite, Provider, and Material 3 without any external backend requirement.',
                    style: TextStyle(fontSize: 12, height: 1.4, color: isDark ? Colors.grey[400] : Colors.grey[700]),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Sign out button
          if (auth.isAuthenticated)
            OutlinedButton.icon(
              icon: const Icon(Icons.logout_rounded, color: AppColors.dangerRed),
              label: const Text('Sign Out', style: TextStyle(color: AppColors.dangerRed, fontWeight: FontWeight.w800)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.dangerRed),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _handleLogout,
            ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Text(
        title,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.grey, letterSpacing: 0.8),
      ),
    );
  }
}
