import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/router/route_names.dart';
import '../../data/models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/admin_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_shimmer.dart';
import '../../widgets/role_badge.dart';
import '../../widgets/user_avatar.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final AdminService _adminService = AdminService();
  final TextEditingController _searchController = TextEditingController();

  List<UserModel> _users = [];
  bool _isLoading = true;
  bool _hasError = false;

  UserRole? _filterRole;
  UserStatus? _filterStatus;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    final admin = context.read<AuthProvider>().currentUser;
    if (admin == null || !admin.isAdmin) return;

    try {
      final list = await _adminService.listUsers(
        admin: admin,
        query: _searchController.text.trim().isNotEmpty ? _searchController.text.trim() : null,
        role: _filterRole,
        status: _filterStatus,
      );
      if (mounted) {
        setState(() {
          _users = list;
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Users'),
      ),
      body: Column(
        children: [
          // Search & Filter header
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _loadUsers(),
                  decoration: InputDecoration(
                    hintText: 'Search username or email...',
                    prefixIcon: const Icon(Icons.search_rounded, color: AppColors.roleAdmin),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              _loadUsers();
                            },
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 12),

                // Filter row: Role & Status
                Row(
                  children: [
                    // Role Dropdown
                    Expanded(
                      child: DropdownButtonFormField<UserRole?>(
                        initialValue: _filterRole,
                        decoration: const InputDecoration(
                          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          isDense: true,
                        ),
                        hint: const Text('All Roles', style: TextStyle(fontSize: 12)),
                        items: [
                          const DropdownMenuItem(value: null, child: Text('All Roles', style: TextStyle(fontSize: 13))),
                          ...UserRole.values.map(
                            (r) => DropdownMenuItem(value: r, child: Text(r.name.toUpperCase(), style: const TextStyle(fontSize: 13))),
                          ),
                        ],
                        onChanged: (val) {
                          setState(() => _filterRole = val);
                          _loadUsers();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),

                    // Status Dropdown
                    Expanded(
                      child: DropdownButtonFormField<UserStatus?>(
                        initialValue: _filterStatus,
                        decoration: const InputDecoration(
                          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          isDense: true,
                        ),
                        hint: const Text('All Statuses', style: TextStyle(fontSize: 12)),
                        items: [
                          const DropdownMenuItem(value: null, child: Text('All Statuses', style: TextStyle(fontSize: 13))),
                          ...UserStatus.values.map(
                            (s) => DropdownMenuItem(value: s, child: Text(s.name.toUpperCase(), style: const TextStyle(fontSize: 13))),
                          ),
                        ],
                        onChanged: (val) {
                          setState(() => _filterStatus = val);
                          _loadUsers();
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          // User list
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadUsers,
              color: AppColors.roleAdmin,
              child: _isLoading
                  ? ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: 6,
                      itemBuilder: (_, _) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: LoadingShimmer.card(height: 75),
                      ),
                    )
                  : _hasError && _users.isEmpty
                      ? Center(
                          child: EmptyState(
                            icon: Icons.wifi_off_rounded,
                            title: 'No connection. Try again.',
                            message: 'Unable to load users right now.',
                            actionLabel: 'Retry',
                            onActionPressed: _loadUsers,
                          ),
                        )
                      : _users.isEmpty
                      ? const Center(
                          child: EmptyState(
                            icon: Icons.person_off_outlined,
                            title: 'No Players Found',
                            message: 'No users matched your query or filter criteria.',
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _users.length,
                          itemBuilder: (context, index) {
                            final user = _users[index];

                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                                leading: UserAvatar(
                                  avatarPath: user.avatarPath,
                                  username: user.username,
                                  radius: 22,
                                ),
                                title: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        '@${user.username}',
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    RoleBadge(role: user.role.toMap()),
                                  ],
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      user.email,
                                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        // Status Pill
                                        _buildStatusBadge(user.status),
                                        const SizedBox(width: 8),
                                        // Strikes
                                        if (user.strikes > 0)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: AppColors.dangerRed.withValues(alpha: 0.1),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              '${user.strikes} strike${user.strikes > 1 ? 's' : ''}',
                                              style: const TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.dangerRed,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                                trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                                onTap: () async {
                                  await context.pushNamed(
                                    RouteNames.adminUserDetail,
                                    pathParameters: {'id': user.id},
                                  );
                                  _loadUsers();
                                },
                              ),
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(UserStatus status) {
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
        border: Border.all(color: color.withValues(alpha: 0.3), width: 0.8),
      ),
      child: Text(
        status.name.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}
