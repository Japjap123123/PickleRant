import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/router/route_names.dart';
import '../../data/models/models.dart';
import '../../data/repositories/rant_repository.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notification_provider.dart';
import '../../services/rant_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_shimmer.dart';
import '../../widgets/mood_chip.dart';
import '../../widgets/rant_card.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final RantService _rantService = RantService();
  final ScrollController _scrollController = ScrollController();

  List<RantModel> _rants = [];
  RantModel? _heroRant;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasError = false;
  bool _hasMore = true;
  int _offset = 0;
  int _newRantsCount = 0;

  RealtimeChannel? _feedChannel;
  String? _subscribedUserId;

  MoodTag? _selectedMood;
  RantCategory? _selectedCategory;
  RantSort _selectedSort = RantSort.newest;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _unsubscribeFeedRealtime();
    _scrollController.dispose();
    super.dispose();
  }

  void _ensureFeedRealtimeSubscription(String? userId) {
    if (userId == null || userId.isEmpty) {
      _unsubscribeFeedRealtime();
      return;
    }

    if (_subscribedUserId == userId && _feedChannel != null) {
      return;
    }

    _unsubscribeFeedRealtime();
    _subscribedUserId = userId;

    try {
      final client = Supabase.instance.client;
      final channel = client.channel('public_rants_feed_$userId');
      channel
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'rants',
            callback: (payload) {
              final rec = payload.newRecord;
              if (rec['status'] == 'approved') {
                final id = rec['id'] as String?;
                if (id != null && !_rants.any((r) => r.id == id) && mounted) {
                  setState(() => _newRantsCount += 1);
                }
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'rants',
            callback: (payload) {
              final oldStatus = payload.oldRecord['status'];
              final newStatus = payload.newRecord['status'];
              final id = payload.newRecord['id'] as String?;
              if (oldStatus != 'approved' && newStatus == 'approved') {
                if (id != null && !_rants.any((r) => r.id == id) && mounted) {
                  setState(() => _newRantsCount += 1);
                }
              }
            },
          )
          .subscribe();

      _feedChannel = channel;
    } catch (_) {}
  }

  void _unsubscribeFeedRealtime() {
    final channel = _feedChannel;
    _feedChannel = null;
    _subscribedUserId = null;
    if (channel != null) {
      try {
        Supabase.instance.client.removeChannel(channel);
      } catch (_) {}
    }
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200 &&
        !_isLoadingMore &&
        _hasMore &&
        !_isLoading) {
      _loadMoreRants();
    }
  }

  Future<void> _loadInitialData() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
      _offset = 0;
      _newRantsCount = 0;
    });

    final auth = context.read<AuthProvider>();
    final currentUserId = auth.currentUser?.id;
    final isMod = auth.isModerator;

    try {
      final hero = await _rantService.getRantOfTheWeek(
        currentUserId: currentUserId,
        showRealAuthor: isMod,
      );
      final rants = await _rantService.getFeed(
        currentUserId: currentUserId,
        mood: _selectedMood,
        category: _selectedCategory,
        sort: _selectedSort,
        limit: AppConstants.feedPageSize,
        offset: 0,
        showRealAuthor: isMod,
      );

      if (mounted) {
        setState(() {
          _heroRant = hero;
          _rants = rants;
          _offset = rants.length;
          _hasMore = rants.length >= AppConstants.feedPageSize;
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

  Future<void> _loadMoreRants() async {
    setState(() => _isLoadingMore = true);

    final auth = context.read<AuthProvider>();
    final currentUserId = auth.currentUser?.id;
    final isMod = auth.isModerator;

    try {
      final moreRants = await _rantService.getFeed(
        currentUserId: currentUserId,
        mood: _selectedMood,
        category: _selectedCategory,
        sort: _selectedSort,
        limit: AppConstants.feedPageSize,
        offset: _offset,
        showRealAuthor: isMod,
      );

      if (mounted) {
        setState(() {
          _rants.addAll(moreRants);
          _offset += moreRants.length;
          _hasMore = moreRants.length >= AppConstants.feedPageSize;
          _isLoadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingMore = false);
      }
    }
  }

  Future<void> _handleReaction(RantModel rant, ReactionType type) async {
    final auth = context.read<AuthProvider>();
    if (auth.currentUser == null) return;

    if (auth.isSuspended) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account suspended. You cannot react to rants.'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
      return;
    }

    try {
      final newReaction = await _rantService.toggleReaction(
        rantId: rant.id,
        currentUser: auth.currentUser!,
        type: type,
      );

      // Local optimistic update
      setState(() {
        final index = _rants.indexWhere((r) => r.id == rant.id);
        if (index != -1) {
          final oldRant = _rants[index];
          final updatedCounts = Map<ReactionType, int>.from(oldRant.reactionCounts);

          if (oldRant.userReaction != null) {
            updatedCounts[oldRant.userReaction!] =
                (updatedCounts[oldRant.userReaction!] ?? 1) - 1;
          }
          if (newReaction != null) {
            updatedCounts[newReaction] = (updatedCounts[newReaction] ?? 0) + 1;
          }

          _rants[index] = oldRant.copyWith(
            userReaction: newReaction,
            clearUserReaction: newReaction == null,
            reactionCounts: updatedCounts,
          );
        }

        // Also update hero card if matching
        if (_heroRant != null && _heroRant!.id == rant.id) {
          final updatedCounts = Map<ReactionType, int>.from(_heroRant!.reactionCounts);
          if (_heroRant!.userReaction != null) {
            updatedCounts[_heroRant!.userReaction!] =
                (updatedCounts[_heroRant!.userReaction!] ?? 1) - 1;
          }
          if (newReaction != null) {
            updatedCounts[newReaction] = (updatedCounts[newReaction] ?? 0) + 1;
          }
          _heroRant = _heroRant!.copyWith(
            userReaction: newReaction,
            clearUserReaction: newReaction == null,
            reactionCounts: updatedCounts,
          );
        }
      });
    } catch (_) {}
  }

  Future<void> _handleBookmark(RantModel rant) async {
    final auth = context.read<AuthProvider>();
    if (auth.currentUser == null) return;

    try {
      final isNowBookmarked = await _rantService.toggleBookmark(auth.currentUser!.id, rant.id);

      setState(() {
        final index = _rants.indexWhere((r) => r.id == rant.id);
        if (index != -1) {
          _rants[index] = _rants[index].copyWith(isBookmarked: isNowBookmarked);
        }
        if (_heroRant?.id == rant.id) {
          _heroRant = _heroRant!.copyWith(isBookmarked: isNowBookmarked);
        }
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isNowBookmarked ? 'Rant saved to your court bookmarks!' : 'Rant removed from bookmarks.',
            ),
            duration: const Duration(seconds: 1),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final unread = context.watch<NotificationProvider>().unreadCount;
    final currentUser = auth.currentUser;
    _ensureFeedRealtimeSubscription(currentUser?.id);

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.menu_book_outlined, size: 24),
          tooltip: 'Pickleball Glossary',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: () => context.pushNamed(RouteNames.glossary),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sports_tennis_rounded, color: AppColors.pickleballGreen, size: 24),
            const SizedBox(width: 8),
            Text(
              AppConstants.appName,
              style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: -0.5),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: unread > 0
                ? Badge(
                    label: Text('$unread'),
                    child: const Icon(Icons.notifications_outlined, size: 24),
                  )
                : const Icon(Icons.notifications_outlined, size: 24),
            onPressed: () => context.pushNamed(RouteNames.notifications),
          ),
        ],
      ),
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: _loadInitialData,
            color: AppColors.pickleballGreen,
            child: CustomScrollView(
          controller: _scrollController,
          slivers: [
            // Filter Bar (Mood Chips & Sort)
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Horizontal Mood selector
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        // "All" Chip
                        InkWell(
                          onTap: () {
                            setState(() => _selectedMood = null);
                            _loadInitialData();
                          },
                          borderRadius: BorderRadius.circular(20),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: _selectedMood == null
                                  ? AppColors.pickleballGreen
                                  : Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'All Moods',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: _selectedMood == null ? FontWeight.w800 : FontWeight.w600,
                                color: _selectedMood == null ? Colors.white : null,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ...MoodTag.values.map((mood) {
                          final isSelected = _selectedMood == mood;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: MoodChip(
                              mood: mood.label,
                              isSelected: isSelected,
                              onSelected: (val) {
                                setState(() {
                                  _selectedMood = isSelected ? null : mood;
                                });
                                _loadInitialData();
                              },
                            ),
                          );
                        }),
                      ],
                    ),
                  ),

                  // Sub-filter Row: Sort + Category
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Sort Dropdown
                        DropdownButtonHideUnderline(
                          child: DropdownButton<RantSort>(
                            value: _selectedSort,
                            icon: const Icon(Icons.sort_rounded, size: 18),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: RantSort.newest,
                                child: Text('🔥 Newest Takes'),
                              ),
                              DropdownMenuItem(
                                value: RantSort.mostReacted,
                                child: Text('⚡ Most Salty & Reacted'),
                              ),
                              DropdownMenuItem(
                                value: RantSort.mostCommented,
                                child: Text('💬 Most Debated'),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedSort = val);
                                _loadInitialData();
                              }
                            },
                          ),
                        ),

                        // Category Filter Dropdown
                        DropdownButtonHideUnderline(
                          child: DropdownButton<RantCategory?>(
                            value: _selectedCategory,
                            hint: const Text('All Categories', style: TextStyle(fontSize: 12.5)),
                            icon: const Icon(Icons.tune_rounded, size: 16),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('All Categories'),
                              ),
                              ...RantCategory.values.map((cat) {
                                return DropdownMenuItem(
                                  value: cat,
                                  child: Text(cat.label),
                                );
                              }),
                            ],
                            onChanged: (val) {
                              setState(() => _selectedCategory = val);
                              _loadInitialData();
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                ],
              ),
            ),

            // Loading state
            if (_isLoading) ...[
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: LoadingShimmer.card(height: 180),
                  ),
                  childCount: 4,
                ),
              ),
            ] else if (_hasError && _rants.isEmpty) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.wifi_off_rounded,
                  title: 'No connection. Try again.',
                  message: 'Could not reach the pickleball courts. Check your connection and retry.',
                  actionLabel: 'Retry',
                  onActionPressed: _loadInitialData,
                ),
              ),
            ] else if (_rants.isEmpty) ...[
              // Empty State
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  title: AppConstants.emptyFeedText,
                  message: AppConstants.emptyFeedSubtext,
                  actionLabel: 'Serve a Rant',
                  onActionPressed: () => context.goNamed(RouteNames.createRant),
                ),
              ),
            ] else ...[
              // Rant of the Week (Hero Card at Top if not filtered)
              if (_heroRant != null && _selectedMood == null && _selectedCategory == null) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: RantCard(
                      rant: _heroRant!,
                      currentUser: currentUser,
                      isHero: true,
                      onReactionSelected: (type) => _handleReaction(_heroRant!, type),
                      onBookmarkTap: () => _handleBookmark(_heroRant!),
                    ),
                  ),
                ),
              ],

              // Feed Rants List
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final rant = _rants[index];
                    return RantCard(
                      rant: rant,
                      currentUser: currentUser,
                      onReactionSelected: (type) => _handleReaction(rant, type),
                      onBookmarkTap: () => _handleBookmark(rant),
                    );
                  },
                  childCount: _rants.length,
                ),
              ),

              // Pagination Loading indicator
              if (_isLoadingMore) ...[
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        valueColor: AlwaysStoppedAnimation<Color>(AppColors.pickleballGreen),
                      ),
                    ),
                  ),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          ],
        ),
      ),
          if (_newRantsCount > 0)
            Positioned(
              top: 12,
              left: 0,
              right: 0,
              child: Center(
                child: Material(
                  elevation: 6,
                  borderRadius: BorderRadius.circular(24),
                  color: AppColors.pickleballGreen,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () {
                      if (_scrollController.hasClients) {
                        _scrollController.animateTo(
                          0,
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOut,
                        );
                      }
                      _loadInitialData();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 16),
                          const SizedBox(width: 6),
                          Text(
                            _newRantsCount == 1
                                ? '1 New Rant • Tap to refresh'
                                : '$_newRantsCount New Rants • Tap to refresh',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
