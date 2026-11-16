import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/router/route_names.dart';
import '../../core/utils/date_formatter.dart';
import '../../data/models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/admin_service.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_shimmer.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/role_badge.dart';
import '../../widgets/user_avatar.dart';

class AdminUserDetailScreen extends StatefulWidget {
  final String userId;

  const AdminUserDetailScreen({
    super.key,
    required this.userId,
  });

  @override
  State<AdminUserDetailScreen> createState() => _AdminUserDetailScreenState();
}

class _AdminUserDetailScreenState extends State<AdminUserDetailScreen> {
  final AdminService _adminService = AdminService();

  UserModel? _user;
  List<ModerationLogModel> _logs = [];
  bool _isLoading = true;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _loadUserDetail();
  }

  Future<void> _loadUserDetail() async {
    setState(() => _isLoading = true);
    final admin = context.read<AuthProvider>().currentUser;
    if (admin == null || !admin.isAdmin) return;

    try {
      final user = await _adminService.getUserDetail(admin: admin, userId: widget.userId);
      final logs = await _adminService.getUserModerationLogs(admin: admin, userId: widget.userId);

      if (mounted) {
        setState(() {
          _user = user;
          _logs = logs;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _changeRole(UserRole newRole) async {
    final admin = context.read<AuthProvider>().currentUser;
    if (admin == null || _user == null) return;

    final actionLabel = newRole == UserRole.moderator ? 'Promote to Moderator' : 'Demote to Player';
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: '$actionLabel?',
      message: 'Are you sure you want to change @${_user!.username}\'s role to ${newRole.name.toUpperCase()}?',
      confirmText: actionLabel,
      isDestructive: newRole == UserRole.user,
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isProcessing = true);
    try {
      await _adminService.changeRole(
        admin: admin,
        targetUserId: _user!.id,
        newRole: newRole,
        reason: 'Role updated to ${newRole.name.toUpperCase()} by admin @${admin.username}',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('User role updated to ${newRole.name.toUpperCase()}'),
            backgroundColor: AppColors.pickleballGreen,
          ),
        );
        _loadUserDetail();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.dangerRed),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _showSuspendDialog() async {
    final admin = context.read<AuthProvider>().currentUser;
    if (admin == null || _user == null) return;

    int selectedDays = 7;
    final reasonController = TextEditingController(text: 'Violation of court conduct rules');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text('Suspend @${_user!.username}'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Select Suspension Duration:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    initialValue: selectedDays,
                    decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('1 Day (Cooling off)')),
                      DropdownMenuItem(value: 3, child: Text('3 Days')),
                      DropdownMenuItem(value: 7, child: Text('7 Days (Standard)')),
                      DropdownMenuItem(value: 14, child: Text('14 Days (Severe)')),
                      DropdownMenuItem(value: 30, child: Text('30 Days (Extended)')),
                    ],
                    onChanged: (val) {
                      if (val != null) setDialogState(() => selectedDays = val);
                    },
                  ),
                  const SizedBox(height: 14),
                  const Text('Reason for Suspension:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: reasonController,
                    decoration: const InputDecoration(hintText: 'e.g. Repeated unsportsmanlike rants'),
                    maxLines: 2,
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx, false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.warningOrange, foregroundColor: Colors.white),
                  onPressed: () => Navigator.pop(dialogCtx, true),
                  child: const Text('Suspend Account'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isProcessing = true);
    try {
      await _adminService.suspendUser(
        admin: admin,
        targetUserId: _user!.id,
        duration: Duration(days: selectedDays),
        reason: reasonController.text.trim().isNotEmpty
            ? reasonController.text.trim()
            : 'Admin disciplinary suspension',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('@${_user!.username} suspended for $selectedDays days.'),
            backgroundColor: AppColors.warningOrange,
          ),
        );
        _loadUserDetail();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.dangerRed),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _unsuspendUser() async {
    final admin = context.read<AuthProvider>().currentUser;
    if (admin == null || _user == null) return;

    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Lift Court Suspension?',
      message: 'Restore @${_user!.username}\'s posting and commenting privileges immediately?',
      confirmText: 'Lift Suspension',
      isDestructive: false,
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isProcessing = true);
    try {
      await _adminService.unsuspendUser(
        admin: admin,
        targetUserId: _user!.id,
        reason: 'Suspension lifted by admin @${admin.username}',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Court suspension has been lifted.'),
            backgroundColor: AppColors.pickleballGreen,
          ),
        );
        _loadUserDetail();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.dangerRed),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _banUser() async {
    final admin = context.read<AuthProvider>().currentUser;
    if (admin == null || _user == null) return;

    final reasonController = TextEditingController(text: 'Severe community violations');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        icon: const Icon(Icons.block_rounded, color: AppColors.dangerRed, size: 36),
        title: Text('Permanently Ban @${_user!.username}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This will immediately lock the user out of their Picklerant account permanently. They will not be able to log in.',
              style: TextStyle(fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 14),
            const Text('Ban Reason:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 8),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(hintText: 'e.g. Unforgivable harassment or hate speech'),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Permanently Ban'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isProcessing = true);
    try {
      await _adminService.banUser(
        admin: admin,
        targetUserId: _user!.id,
        reason: reasonController.text.trim().isNotEmpty
            ? reasonController.text.trim()
            : 'Permanent account ban',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('@${_user!.username} has been permanently banned.'),
            backgroundColor: AppColors.dangerRed,
          ),
        );
        _loadUserDetail();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.dangerRed),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final admin = context.watch<AuthProvider>().currentUser;

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Player Management')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            LoadingShimmer.card(height: 180),
            const SizedBox(height: 16),
            LoadingShimmer.card(height: 200),
          ],
        ),
      );
    }

    final user = _user;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Player Management')),
        body: const Center(
          child: EmptyState(
            icon: Icons.person_off_outlined,
            title: 'User Not Found',
            message: 'Could not find this player record in the database.',
          ),
        ),
      );
    }

    final isSelf = admin?.id == user.id;

    return Scaffold(
      appBar: AppBar(
        title: Text('@${user.username}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_search_outlined),
            tooltip: 'View Profile',
            onPressed: () => context.pushNamed(
              RouteNames.userProfile,
              pathParameters: {'id': user.id},
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Self-protection warning if viewing own account
          if (isSelf) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.infoBlue.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.infoBlue.withValues(alpha: 0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.shield_rounded, color: AppColors.infoBlue, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'You are viewing your own administrator account. Self-demotion, self-suspension, and self-banning are restricted.',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.infoBlue),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // User Card
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      UserAvatar(
                        avatarPath: user.avatarPath,
                        username: user.username,
                        radius: 32,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    '@${user.username}',
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                RoleBadge(role: user.role.toMap()),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(user.email, style: TextStyle(fontSize: 13, color: Colors.grey[600])),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                _buildStatusPill(user.status),
                                const SizedBox(width: 8),
                                Text(
                                  'Strikes: ${user.strikes} / 3',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: user.strikes > 0 ? AppColors.dangerRed : Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _infoItem('Approved Rants', '${user.approvedRantCount}'),
                      _infoItem('Trust Level', user.meetsTrustThreshold ? 'Trusted' : 'New Dinker'),
                      _infoItem('Joined', DateFormat('MMM yyyy').format(user.createdAt)),
                    ],
                  ),
                  if (user.isSuspended && user.suspendedUntil != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.warningOrange.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.timer_outlined, size: 16, color: AppColors.warningOrange),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Suspended until: ${DateFormatter.formatDateTime(user.suspendedUntil!)}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.warningOrange),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Admin Action Buttons
          if (!isSelf) ...[
            Text('Admin Actions', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),

            // Role Action (Promote / Demote)
            if (user.role == UserRole.user)
              PrimaryButton(
                label: 'Promote to Court Moderator',
                icon: Icons.shield_outlined,
                isLoading: _isProcessing,
                onPressed: () => _changeRole(UserRole.moderator),
              )
            else if (user.role == UserRole.moderator)
              OutlinedButton.icon(
                icon: const Icon(Icons.arrow_downward_rounded, color: AppColors.warningOrange),
                label: const Text('Demote to Regular Player', style: TextStyle(color: AppColors.warningOrange, fontWeight: FontWeight.w700)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.warningOrange),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _isProcessing ? null : () => _changeRole(UserRole.user),
              ),

            const SizedBox(height: 10),

            // Suspension Action
            if (user.isSuspended)
              ElevatedButton.icon(
                icon: const Icon(Icons.lock_open_rounded),
                label: const Text('Lift Court Suspension', style: TextStyle(fontWeight: FontWeight.w700)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.pickleballGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _isProcessing ? null : _unsuspendUser,
              )
            else
              OutlinedButton.icon(
                icon: const Icon(Icons.timer_outlined, color: AppColors.warningOrange),
                label: const Text('Suspend Account (Timed)', style: TextStyle(color: AppColors.warningOrange, fontWeight: FontWeight.w700)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.warningOrange),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _isProcessing ? null : _showSuspendDialog,
              ),

            const SizedBox(height: 10),

            // Ban Action
            if (!user.isBanned)
              OutlinedButton.icon(
                icon: const Icon(Icons.block_rounded, color: AppColors.dangerRed),
                label: const Text('Permanently Ban Player', style: TextStyle(color: AppColors.dangerRed, fontWeight: FontWeight.w700)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.dangerRed),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _isProcessing ? null : _banUser,
              ),

            const SizedBox(height: 24),
          ],

          // Audit / Moderation History
          Text('Moderation & Strike History', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(
            'Audit log of all strikes, warnings, approvals, and suspensions for this account.',
            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          ),
          const SizedBox(height: 12),

          if (_logs.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? theme.cardColor : Colors.grey[100],
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: const Text('No moderation actions or strikes recorded for this player.'),
            )
          else
            ..._logs.map((log) {
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _getActionIcon(log.action),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  log.action.toUpperCase(),
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                                ),
                                const Spacer(),
                                Text(
                                  DateFormatter.timeAgo(log.createdAt),
                                  style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              log.reason ?? 'No reason provided',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _infoItem(String label, String value) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 11, color: Colors.grey[600])),
      ],
    );
  }

  Widget _buildStatusPill(UserStatus status) {
    Color color;
    switch (status) {
      case UserStatus.active:
        color = AppColors.pickleballGreen;
        break;
      case UserStatus.suspended:
        color = AppColors.warningOrange;
        break;
      case UserStatus.banned:
        color = AppColors.dangerRed;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status.name.toUpperCase(),
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color),
      ),
    );
  }

  Widget _getActionIcon(String action) {
    switch (action) {
      case 'strike':
        return const Icon(Icons.warning_amber_rounded, color: AppColors.dangerRed, size: 20);
      case 'suspend':
        return const Icon(Icons.gavel_rounded, color: AppColors.dangerRed, size: 20);
      case 'unsuspend':
        return const Icon(Icons.lock_open_rounded, color: AppColors.pickleballGreen, size: 20);
      case 'ban':
        return const Icon(Icons.block_rounded, color: AppColors.dangerRed, size: 20);
      case 'change_role':
        return const Icon(Icons.shield_outlined, color: AppColors.roleAdmin, size: 20);
      case 'approve':
        return const Icon(Icons.check_circle_rounded, color: AppColors.pickleballGreen, size: 20);
      case 'remove':
      case 'remove_comment':
        return const Icon(Icons.delete_outline_rounded, color: AppColors.dangerRed, size: 20);
      default:
        return const Icon(Icons.info_outline_rounded, color: Colors.grey, size: 20);
    }
  }
}
