import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../data/models/models.dart';
import '../../data/repositories/glossary_repository.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_shimmer.dart';

class GlossaryScreen extends StatefulWidget {
  const GlossaryScreen({super.key});

  @override
  State<GlossaryScreen> createState() => _GlossaryScreenState();
}

class _GlossaryScreenState extends State<GlossaryScreen> {
  final GlossaryRepository _glossaryRepo = SupabaseGlossaryRepository();
  final TextEditingController _searchController = TextEditingController();

  List<GlossaryTermModel> _terms = [];
  bool _isLoading = true;
  bool _hasError = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadTerms();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadTerms() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    try {
      final terms = _searchQuery.isEmpty
          ? await _glossaryRepo.getAllTerms()
          : await _glossaryRepo.searchTerms(_searchQuery);

      if (mounted) {
        setState(() {
          _terms = terms;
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

  void _onSearch(String query) {
    setState(() => _searchQuery = query.trim());
    _loadTerms();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pickleball Glossary'),
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearch,
              decoration: InputDecoration(
                hintText: 'Search terms (e.g. Erne, Kitchen, Dink)...',
                prefixIcon: const Icon(Icons.search_rounded, color: AppColors.pickleballGreen),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 20),
                        onPressed: () {
                          _searchController.clear();
                          _onSearch('');
                        },
                      )
                    : null,
              ),
            ),
          ),

          // Count bar
          if (!_isLoading)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  Text(
                    '${_terms.length} official pickleball terms',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 6),

          // Terms List
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadTerms,
              color: AppColors.pickleballGreen,
              child: _isLoading
                  ? ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: 8,
                      itemBuilder: (_, _) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: LoadingShimmer.card(height: 70),
                      ),
                    )
                  : _hasError && _terms.isEmpty
                      ? Center(
                          child: EmptyState(
                            icon: Icons.wifi_off_rounded,
                            title: 'No connection. Try again.',
                            message: 'Unable to load glossary terms right now.',
                            actionLabel: 'Retry',
                            onActionPressed: _loadTerms,
                          ),
                        )
                      : _terms.isEmpty
                      ? const Center(
                          child: EmptyState(
                            icon: Icons.menu_book_outlined,
                            title: 'No Terms Found',
                            message: 'Try searching for another pickleball term or rule.',
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: _terms.length,
                          itemBuilder: (context, index) {
                            final item = _terms[index];
                            final firstLetter = item.term.isNotEmpty ? item.term[0].toUpperCase() : '#';

                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              child: Theme(
                                data: theme.copyWith(dividerColor: Colors.transparent),
                                child: ExpansionTile(
                                  leading: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: AppColors.pickleballGreen.withValues(alpha: 0.12),
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      firstLetter,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 15,
                                        color: AppColors.pickleballGreen,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    item.term,
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                                  ),
                                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                  children: [
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: isDark ? const Color(0xFF1E2621) : const Color(0xFFF3F8F4),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: AppColors.pickleballGreen.withValues(alpha: 0.2),
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: const [
                                              Icon(Icons.sports_tennis_rounded, size: 16, color: AppColors.pickleballGreen),
                                              SizedBox(width: 6),
                                              Text(
                                                'Definition & Court Context',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.pickleballGreen,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            item.definition,
                                            style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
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
}
