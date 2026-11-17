import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/router/route_names.dart';
import '../../core/utils/date_formatter.dart';
import '../../data/models/models.dart';
import '../../data/repositories/comment_repository.dart';
import '../../data/repositories/rant_repository.dart';
import '../../data/repositories/user_repository.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_shimmer.dart';
import '../../widgets/rant_card.dart';
import '../../widgets/role_badge.dart';
import '../../widgets/user_avatar.dart';

class MyProfileScreen extends StatelessWidget {
  const MyProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Profile')),
        body: Center(
          child: EmptyState(
            icon: Icons.person_off_outlined,
            title: 'Not Signed In',
            message: 'Please sign in to view your court profile.',
            actionLabel: 'Sign In',
            onActionPressed: () => context.goNamed(RouteNames.login),
          ),
        ),
      );
    }

    return UserProfileScreen(userId: user.id);
  }
}

class UserProfileScreen extends StatefulWidget {
  final String userId;

  const UserProfileScreen({
    super.key,
    required this.userId,
  });

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final RantRepository _rantRepo = SupabaseRantRepository();
  final UserRepository _userRepo = SupabaseUserRepository();
  final CommentRepository _commentRepo = SupabaseCommentRepository();

  UserModel? _profileUser;
  bool _isLoadingUser = true;

  List<RantModel> _rants = [];
  bool _isLoadingRants = true;

  List<RantModel> _savedRants = [];
  bool _isLoadingSaved = true;

  List<CommentModel> _activityComments = [];
  bool _isLoadingActivity = true;

  Map<String, int> _userStats = {
    'totalRants': 0,
    'approvedRants': 0,
    'reactionsReceived': 0,
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadProfileData();
  }

  @override
  void didUpdateWidget(covariant UserProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      _loadProfileData();
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadProfileData() async {
    setState(() {
      _isLoadingUser = true;
      _isLoadingRants = true;
      _isLoadingSaved = true;
      _isLoadingActivity = true;
    });

    final auth = context.read<AuthProvider>();
    final currentUserId = auth.currentUser?.id;
    final isOwner = currentUserId == widget.userId;

    try {
      // 1. Fetch user model
      if (isOwner) {
        await auth.refreshSession();
        _profileUser = auth.currentUser ?? await _userRepo.getUserById(widget.userId);
      } else {
        _profileUser = await _userRepo.getUserById(widget.userId);
      }

      if (mounted) {
        setState(() => _isLoadingUser = false);
      }

      if (_profileUser == null) return;

      // 2. Fetch stats
      final stats = await _rantRepo.getUserStats(widget.userId);

      // 3. Fetch rants (owner sees all including pending & anon; visitor sees only approved non-anonymous)
      final rants = await _rantRepo.getUserRants(
        widget.userId,
        currentUserId: currentUserId,
        showRealAuthor: auth.isModerator,
      );

      // 4. Fetch saved rants (only relevant for owner)
      List<RantModel> saved = [];
      if (isOwner) {
        saved = await _rantRepo.getSavedRants(
          widget.userId,
          showRealAuthor: auth.isModerator,
        );
      }

      // 5. Fetch activity (comments)
      final comments = await _commentRepo.getUserComments(widget.userId);

      if (mounted) {
        setState(() {
          _userStats = stats;
          _rants = rants;
          _savedRants = saved;
          _activityComments = comments;
          _isLoadingRants = false;
          _isLoadingSaved = false;
          _isLoadingActivity = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingUser = false;
          _isLoadingRants = false;
          _isLoadingSaved = false;
          _isLoadingActivity = false;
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
    final auth = context.watch<AuthProvider>();
    final currentUserId = auth.currentUser?.id;
    final isOwner = currentUserId == widget.userId;
    final canViewStrikes = isOwner || auth.isModerator;

    if (_isLoadingUser) {
      return Scaffold(
        appBar: AppBar(title: const Text('Player Profile')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            LoadingShimmer.card(height: 180),
            const SizedBox(height: 16),
            LoadingShimmer.card(height: 100),
            const SizedBox(height: 16),
            LoadingShimmer.card(height: 200),
          ],
        ),
      );
    }

    final user = _profileUser;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Player Profile')),
        body: const Center(
          child: EmptyState(
            icon: Icons.person_search_outlined,
            title: 'Dinker Not Found',
            message: 'This player profile does not exist or was removed.',
          ),
        ),
      );
    }

    final joinDate = DateFormat('MMMM yyyy').format(user.createdAt);

    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          return [
            SliverAppBar(
              title: Text(isOwner ? 'My Profile' : '@${user.username}'),
              floating: true,
              pinned: true,
              actions: [
                if (isOwner) ...[
                  IconButton(
                    icon: const Icon(Icons.bookmark_border_rounded),
                    tooltip: 'Saved Rants',
                    onPressed: () => context.pushNamed(RouteNames.savedRants),
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: 'Edit Profile',
                    onPressed: () async {
                      await context.pushNamed(RouteNames.editProfile);
                      _loadProfileData();
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.settings_outlined),
                    tooltip: 'Settings',
                    onPressed: () => context.pushNamed(RouteNames.settings),
                  ),
                ],
              ],
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Row: Avatar, Names, Role
                    Row(
                      children: [
                        UserAvatar(
                          avatarPath: user.avatarPath,
                          username: user.username,
                          radius: 38,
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
                                      style: theme.textTheme.titleLarge?.copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  RoleBadge(role: user.role.toMap()),
                                ],
                              ),
                              const SizedBox(height: 6),
                              // Skill Level Badge
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.pickleballGreen.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: AppColors.pickleballGreen.withValues(alpha: 0.4)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.sports_tennis_rounded,
                                      size: 14,
                                      color: AppColors.pickleballGreen,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      user.skillLevel.toMap(),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.pickleballGreen,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Member since $joinDate',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    // Bio
                    if (user.bio != null && user.bio!.trim().isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text(
                        user.bio!,
                        style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                      ),
                    ],

                    // Court details (Home court & Favorite paddle)
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (user.homeCourt != null && user.homeCourt!.isNotEmpty)
                          _CourtInfoChip(
                            icon: Icons.location_on_outlined,
                            label: user.homeCourt!,
                            color: AppColors.pickleballGreen,
                          ),
                        if (user.favoritePaddle != null && user.favoritePaddle!.isNotEmpty)
                          _CourtInfoChip(
                            icon: Icons.sports_tennis_outlined,
                            label: user.favoritePaddle!,
                            color: AppColors.ballYellow,
                          ),
                      ],
                    ),

                    // Private Strike Counter (Visible ONLY to owner & moderators)
                    if (canViewStrikes) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: (user.strikes > 0 ? AppColors.dangerRed : AppColors.pickleballGreen)
                              .withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: (user.strikes > 0 ? AppColors.dangerRed : AppColors.pickleballGreen)
                                .withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              user.strikes > 0 ? Icons.warning_amber_rounded : Icons.verified_user_rounded,
                              color: user.strikes > 0 ? AppColors.dangerRed : AppColors.pickleballGreen,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.strikes > 0
                                        ? 'Court Standing: ${user.strikes} Strike${user.strikes > 1 ? 's' : ''}'
                                        : 'Court Standing: Clean (0 Strikes)',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: user.strikes > 0 ? AppColors.dangerRed : AppColors.pickleballGreen,
                                    ),
                                  ),
                                  Text(
                                    user.strikes > 0
                                        ? '${3 - user.strikes} more strike${(3 - user.strikes) == 1 ? '' : 's'} leads to an automatic 7-day court suspension.'
                                        : 'Private standing visible only to you and court moderators.',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: isDark ? Colors.grey[300] : Colors.grey[700],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Stats Row
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E2822) : const Color(0xFFF3F7F4),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _StatColumn(
                            count: _userStats['totalRants'] ?? 0,
                            label: 'Total Rants',
                          ),
                          _StatDivider(),
                          _StatColumn(
                            count: _userStats['approvedRants'] ?? 0,
                            label: 'Approved',
                            accent: AppColors.pickleballGreen,
                          ),
                          _StatDivider(),
                          _StatColumn(
                            count: _userStats['reactionsReceived'] ?? 0,
                            label: 'Reactions',
                            accent: AppColors.ballYellow,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _TabBarDelegate(
                TabBar(
                  controller: _tabController,
                  indicatorColor: AppColors.pickleballGreen,
                  labelColor: AppColors.pickleballGreen,
                  unselectedLabelColor: isDark ? Colors.grey[400] : Colors.grey[600],
                  labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  tabs: [
                    Tab(text: isOwner ? 'My Rants (${_rants.length})' : 'Rants (${_rants.length})'),
                    Tab(text: isOwner ? 'Saved (${_savedRants.length})' : 'Saved (Private)'),
                    Tab(text: 'Activity (${_activityComments.length})'),
                  ],
                ),
                backgroundColor: theme.scaffoldBackgroundColor,
              ),
            ),
          ];
        },
        body: TabBarView(
          controller: _tabController,
          children: [
            // Tab 1: Rants
            _buildRantsTab(),

            // Tab 2: Saved
            isOwner
                ? _buildSavedTab()
                : const Center(
                    child: EmptyState(
                      icon: Icons.lock_outline_rounded,
                      title: 'Bookmarks are Private',
                      message: 'Only the account owner can view their saved rants.',
                    ),
                  ),

            // Tab 3: Activity (Comments)
            _buildActivityTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildRantsTab() {
    final auth = context.watch<AuthProvider>();
    if (_isLoadingRants) {
      return ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: 3,
        itemBuilder: (_, _) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: LoadingShimmer.card(height: 140),
        ),
      );
    }

    if (_rants.isEmpty) {
      return const EmptyState(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'No Rants Yet',
        message: 'No pickleball rants have been shared by this dinker yet.',
      );
    }

    return RefreshIndicator(
      onRefresh: _loadProfileData,
      color: AppColors.pickleballGreen,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _rants.length,
        itemBuilder: (context, index) {
          final rant = _rants[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: RantCard(
              rant: rant,
              currentUser: auth.currentUser,
            ),
          );
        },
      ),
    );
  }

  Widget _buildSavedTab() {
    final auth = context.watch<AuthProvider>();
    if (_isLoadingSaved) {
      return ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: 3,
        itemBuilder: (_, _) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: LoadingShimmer.card(height: 140),
        ),
      );
    }

    if (_savedRants.isEmpty) {
      return const EmptyState(
        icon: Icons.bookmark_border_rounded,
        title: 'No Saved Rants',
        message: 'Tap the bookmark ribbon on any rant in the feed to save it here.',
      );
    }

    return RefreshIndicator(
      onRefresh: _loadProfileData,
      color: AppColors.pickleballGreen,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _savedRants.length,
        itemBuilder: (context, index) {
          final rant = _savedRants[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: RantCard(
              rant: rant,
              currentUser: auth.currentUser,
            ),
          );
        },
      ),
    );
  }

  Widget _buildActivityTab() {
    if (_isLoadingActivity) {
      return ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: 4,
        itemBuilder: (_, _) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: LoadingShimmer.card(height: 80),
        ),
      );
    }

    if (_activityComments.isEmpty) {
      return const EmptyState(
        icon: Icons.forum_outlined,
        title: 'No Comments Yet',
        message: 'Comments and replies posted on rants will appear here.',
      );
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return RefreshIndicator(
      onRefresh: _loadProfileData,
      color: AppColors.pickleballGreen,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _activityComments.length,
        itemBuilder: (context, index) {
          final comment = _activityComments[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => context.pushNamed(
                RouteNames.rantDetail,
                pathParameters: {'id': comment.rantId},
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 16,
                          color: AppColors.pickleballGreen,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Commented on Rant',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.grey[300] : Colors.grey[700],
                          ),
                        ),
                        const Spacer(),
                        Text(
                          DateFormatter.timeAgo(comment.createdAt),
                          style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      comment.body,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontStyle: FontStyle.italic,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CourtInfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _CourtInfoChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  final int count;
  final String label;
  final Color? accent;

  const _StatColumn({
    required this.count,
    required this.label,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          '$count',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w900,
            color: accent,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            fontSize: 11,
            color: theme.brightness == Brightness.dark ? Colors.grey[400] : Colors.grey[600],
          ),
        ),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28,
      color: Colors.grey.withValues(alpha: 0.3),
    );
  }
}

class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  final Color backgroundColor;

  _TabBarDelegate(this.tabBar, {required this.backgroundColor});

  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: backgroundColor,
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(_TabBarDelegate oldDelegate) {
    return tabBar != oldDelegate.tabBar || backgroundColor != oldDelegate.backgroundColor;
  }
}
