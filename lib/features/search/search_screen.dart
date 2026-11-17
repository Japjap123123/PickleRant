import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../data/models/models.dart';
import '../../data/repositories/rant_repository.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/intensity_meter.dart';
import '../../widgets/loading_shimmer.dart';
import '../../widgets/rant_card.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final RantRepository _rantRepo = SupabaseRantRepository();
  Timer? _debounceTimer;

  // Filters
  MoodTag? _selectedMood;
  RantCategory? _selectedCategory;
  SkillLevel? _selectedSkillLevel;
  String? _selectedCourt;

  List<RantModel> _searchResults = [];
  bool _isSearching = false;
  bool _hasSearched = false;

  List<Map<String, dynamic>> _courtLeaderboard = [];
  bool _isLoadingLeaderboard = true;

  final List<String> _popularHashtags = [
    '#dink',
    '#kitchen',
    '#linecall',
    '#erne',
    '#dupr',
    '#thirdshotdrop',
    '#banger',
    '#stacking',
    '#atp',
  ];

  @override
  void initState() {
    super.initState();
    _loadCourtLeaderboard();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCourtLeaderboard() async {
    try {
      final leaderboard = await _rantRepo.getCourtLeaderboard(limit: 6);
      if (mounted) {
        setState(() {
          _courtLeaderboard = leaderboard;
          _isLoadingLeaderboard = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingLeaderboard = false);
      }
    }
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 350), () {
      _performSearch();
    });
  }

  Future<void> _performSearch() async {
    final query = _searchController.text.trim();
    final hasActiveFilter = _selectedMood != null ||
        _selectedCategory != null ||
        _selectedSkillLevel != null ||
        (_selectedCourt != null && _selectedCourt!.isNotEmpty);

    if (query.isEmpty && !hasActiveFilter) {
      setState(() {
        _searchResults = [];
        _hasSearched = false;
        _isSearching = false;
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _hasSearched = true;
    });

    final auth = context.read<AuthProvider>();

    try {
      final results = await _rantRepo.searchRants(
        query: query,
        currentUserId: auth.currentUser?.id,
        mood: _selectedMood,
        category: _selectedCategory,
        authorSkillLevel: _selectedSkillLevel,
        courtName: _selectedCourt,
        showRealAuthor: auth.isModerator,
      );

      if (mounted) {
        setState(() {
          _searchResults = results;
          _isSearching = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isSearching = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No connection. Try again.'),
            backgroundColor: AppColors.dangerRed,
          ),
        );
      }
    }
  }

  void _clearFilters() {
    setState(() {
      _selectedMood = null;
      _selectedCategory = null;
      _selectedSkillLevel = null;
      _selectedCourt = null;
    });
    _performSearch();
  }

  int get _activeFilterCount {
    int count = 0;
    if (_selectedMood != null) count++;
    if (_selectedCategory != null) count++;
    if (_selectedSkillLevel != null) count++;
    if (_selectedCourt != null && _selectedCourt!.isNotEmpty) count++;
    return count;
  }

  void _openFilterSheet() {
    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return DraggableScrollableSheet(
              initialChildSize: 0.75,
              minChildSize: 0.5,
              maxChildSize: 0.9,
              expand: false,
              builder: (context, scrollController) {
                return ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(20),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Filter Rants',
                          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        if (_activeFilterCount > 0)
                          TextButton(
                            onPressed: () {
                              setSheetState(() {
                                _selectedMood = null;
                                _selectedCategory = null;
                                _selectedSkillLevel = null;
                                _selectedCourt = null;
                              });
                              setState(() {
                                _selectedMood = null;
                                _selectedCategory = null;
                                _selectedSkillLevel = null;
                                _selectedCourt = null;
                              });
                            },
                            child: const Text('Reset All'),
                          ),
                      ],
                    ),
                    const Divider(),
                    const SizedBox(height: 8),

                    // Mood Tag Filter
                    Text('Mood Tag', style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: MoodTag.values.map((mood) {
                        final isSelected = _selectedMood == mood;
                        return ChoiceChip(
                          label: Text(mood.toMap()),
                          selected: isSelected,
                          selectedColor: AppColors.pickleballGreen.withValues(alpha: 0.2),
                          onSelected: (selected) {
                            setSheetState(() => _selectedMood = selected ? mood : null);
                            setState(() => _selectedMood = selected ? mood : null);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),

                    // Category Filter
                    Text('Category', style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<RantCategory?>(
                      initialValue: _selectedCategory,
                      decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10)),
                      hint: const Text('All Categories'),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('All Categories')),
                        ...RantCategory.values.map((cat) => DropdownMenuItem(value: cat, child: Text(cat.toMap()))),
                      ],
                      onChanged: (val) {
                        setSheetState(() => _selectedCategory = val);
                        setState(() => _selectedCategory = val);
                      },
                    ),
                    const SizedBox(height: 20),

                    // Author Skill Level Filter
                    Text('Author Skill Level', style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<SkillLevel?>(
                      initialValue: _selectedSkillLevel,
                      decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10)),
                      hint: const Text('All Skill Levels'),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('All Skill Levels')),
                        ...SkillLevel.values.map((skill) => DropdownMenuItem(value: skill, child: Text(skill.toMap()))),
                      ],
                      onChanged: (val) {
                        setSheetState(() => _selectedSkillLevel = val);
                        setState(() => _selectedSkillLevel = val);
                      },
                    ),
                    const SizedBox(height: 20),

                    // Court Name Filter
                    Text('Court Name', style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    TextFormField(
                      initialValue: _selectedCourt,
                      decoration: InputDecoration(
                        hintText: 'e.g. Sunset Park, Lifetime Pickleball',
                        prefixIcon: const Icon(Icons.location_on_outlined),
                        suffixIcon: _selectedCourt != null && _selectedCourt!.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  setSheetState(() => _selectedCourt = null);
                                  setState(() => _selectedCourt = null);
                                },
                              )
                            : null,
                      ),
                      onChanged: (val) {
                        final clean = val.trim();
                        setSheetState(() => _selectedCourt = clean.isEmpty ? null : clean);
                        setState(() => _selectedCourt = clean.isEmpty ? null : clean);
                      },
                    ),
                    const SizedBox(height: 32),

                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.pickleballGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _performSearch();
                      },
                      child: const Text('Apply Filters', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Discover & Search'),
        elevation: 0,
      ),
      body: Column(
        children: [
          // Search input bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _performSearch(),
                    decoration: InputDecoration(
                      hintText: 'Keywords, #hashtags, @users, courts...',
                      prefixIcon: const Icon(Icons.search_rounded, color: AppColors.pickleballGreen),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 20),
                              onPressed: () {
                                _searchController.clear();
                                _performSearch();
                              },
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Filter Button with Badge
                Stack(
                  alignment: Alignment.topRight,
                  children: [
                    IconButton.filledTonal(
                      icon: const Icon(Icons.tune_rounded),
                      tooltip: 'Filter Rants',
                      onPressed: _openFilterSheet,
                    ),
                    if (_activeFilterCount > 0)
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: AppColors.pickleballGreen,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '$_activeFilterCount',
                          style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w900),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Popular Hashtags Row
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _popularHashtags.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final tag = _popularHashtags[index];
                final isCurrent = _searchController.text.toLowerCase().contains(tag.toLowerCase());

                return InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    _searchController.text = tag;
                    _performSearch();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isCurrent
                          ? AppColors.pickleballGreen
                          : (isDark ? const Color(0xFF1E2822) : const Color(0xFFE8EFEA)),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      tag,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isCurrent ? Colors.white : (isDark ? Colors.white70 : AppColors.pickleballGreen),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),

          // Active filter chips (if any)
          if (_activeFilterCount > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  Text(
                    'Active filters ($_activeFilterCount):',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600], fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: _clearFilters,
                    child: const Text(
                      'Clear',
                      style: TextStyle(fontSize: 12, color: AppColors.dangerRed, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),

          const Divider(height: 16),

          // Search Body
          Expanded(
            child: _isSearching
                ? ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: 4,
                    itemBuilder: (_, _) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: LoadingShimmer.card(height: 140),
                    ),
                  )
                : _hasSearched
                    ? _buildSearchResults()
                    : _buildDiscoveryView(),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults() {
    if (_searchResults.isEmpty) {
      return Center(
        child: EmptyState(
          icon: Icons.search_off_rounded,
          title: 'No Matching Rants',
          message: 'No pickleball rants matched "${_searchController.text}". Try another court keyword or loosen your filters.',
          actionLabel: _activeFilterCount > 0 ? 'Clear Filters' : null,
          onActionPressed: _activeFilterCount > 0 ? _clearFilters : null,
        ),
      );
    }

    final auth = context.watch<AuthProvider>();

    return RefreshIndicator(
      onRefresh: _performSearch,
      color: AppColors.pickleballGreen,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _searchResults.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Found ${_searchResults.length} rant${_searchResults.length == 1 ? '' : 's'}',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Colors.grey),
              ),
            );
          }

          final rant = _searchResults[index - 1];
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

  Widget _buildDiscoveryView() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return RefreshIndicator(
      onRefresh: _loadCourtLeaderboard,
      color: AppColors.pickleballGreen,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Court Leaderboard Header
          Row(
            children: [
              const Icon(Icons.leaderboard_rounded, color: AppColors.pickleballGreen, size: 22),
              const SizedBox(width: 8),
              Text(
                'Court Heat Leaderboard',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              Text(
                'Top Courts',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Courts with the most passionate pickleball debates and spicy drama.',
            style: theme.textTheme.bodySmall?.copyWith(color: isDark ? Colors.grey[400] : Colors.grey[600]),
          ),
          const SizedBox(height: 12),

          if (_isLoadingLeaderboard)
            ...List.generate(3, (_) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: LoadingShimmer.card(height: 65),
                ))
          else if (_courtLeaderboard.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: Text('No courts recorded yet.')),
            )
          else
            ...List.generate(_courtLeaderboard.length, (index) {
              final item = _courtLeaderboard[index];
              final courtName = item['court_name'] as String? ?? 'Unknown Court';
              final count = (item['rant_count'] as num?)?.toInt() ?? 0;
              final avgIntensity = (item['avg_intensity'] as num?)?.toDouble() ?? 1.0;
              final saltyCount = (item['salty_count'] as num?)?.toInt() ?? 0;
              final victoryCount = (item['victory_count'] as num?)?.toInt() ?? 0;

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    _searchController.text = courtName;
                    _performSearch();
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        // Rank circle
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: index == 0
                                ? AppColors.ballYellow.withValues(alpha: 0.3)
                                : (isDark ? Colors.grey[800] : Colors.grey[200]),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '#${index + 1}',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                              color: index == 0 ? Colors.amber[800] : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                courtName,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Text(
                                    '$count rants',
                                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                  ),
                                  const SizedBox(width: 10),
                                  const Text('•', style: TextStyle(color: Colors.grey)),
                                  const SizedBox(width: 10),
                                  Text(
                                    'Avg Heat: ',
                                    style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                                  ),
                                  IntensityMeter(intensity: avgIntensity.round(), isCompact: true),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.dangerRed.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '🌶️ $saltyCount Salty',
                                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.dangerRed),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.pickleballGreen.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '🏆 $victoryCount Victory',
                                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.pickleballGreen),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                      ],
                    ),
                  ),
                ),
              );
            }),

          const SizedBox(height: 24),

          // Search Tips Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1B231F) : const Color(0xFFF2F7F4),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.pickleballGreen.withValues(alpha: 0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Icon(Icons.lightbulb_outline_rounded, color: AppColors.ballYellow, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Search Tips',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _tipRow('#hashtags', 'Find discussions about #dink, #kitchen, or #linecall'),
                const SizedBox(height: 6),
                _tipRow('@usernames', 'Search non-anonymous rants by specific court players'),
                const SizedBox(height: 6),
                _tipRow('Court locations', 'Look up local clubs or public court rants'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tipRow(String prefix, String desc) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$prefix: ',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: AppColors.pickleballGreen),
        ),
        Expanded(
          child: Text(
            desc,
            style: const TextStyle(fontSize: 12),
          ),
        ),
      ],
    );
  }
}
