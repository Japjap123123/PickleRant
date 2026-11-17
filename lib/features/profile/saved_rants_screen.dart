import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../data/models/models.dart';
import '../../data/repositories/rant_repository.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_shimmer.dart';
import '../../widgets/rant_card.dart';

class SavedRantsScreen extends StatefulWidget {
  const SavedRantsScreen({super.key});

  @override
  State<SavedRantsScreen> createState() => _SavedRantsScreenState();
}

class _SavedRantsScreenState extends State<SavedRantsScreen> {
  final RantRepository _rantRepo = SupabaseRantRepository();
  List<RantModel> _savedRants = [];
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _loadSavedRants();
  }

  Future<void> _loadSavedRants() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    final auth = context.read<AuthProvider>();
    final user = auth.currentUser;

    if (user == null) {
      setState(() {
        _savedRants = [];
        _isLoading = false;
      });
      return;
    }

    try {
      final saved = await _rantRepo.getSavedRants(
        user.id,
        showRealAuthor: auth.isModerator,
      );

      if (mounted) {
        setState(() {
          _savedRants = saved;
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
    final user = context.watch<AuthProvider>().currentUser;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved Rants'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadSavedRants,
        color: AppColors.pickleballGreen,
        child: _isLoading
            ? ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: 4,
                itemBuilder: (_, _) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: LoadingShimmer.card(height: 140),
                ),
              )
            : _hasError && _savedRants.isEmpty
                ? EmptyState(
                    icon: Icons.wifi_off_rounded,
                    title: 'No connection. Try again.',
                    message: 'Could not load your saved rants.',
                    actionLabel: 'Retry',
                    onActionPressed: _loadSavedRants,
                  )
                : _savedRants.isEmpty
                ? const EmptyState(
                    icon: Icons.bookmark_border_rounded,
                    title: 'No Saved Rants Yet',
                    message: 'Tap the bookmark ribbon on any rant in the feed to save it here for easy access.',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _savedRants.length,
                    itemBuilder: (context, index) {
                      final rant = _savedRants[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: RantCard(
                          rant: rant,
                          currentUser: user,
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
