import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/router/route_names.dart';
import '../../data/models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/rant_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/intensity_meter.dart';
import '../../widgets/mood_chip.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/rant_card.dart';

class CreateEditRantScreen extends StatefulWidget {
  final String? rantId;

  const CreateEditRantScreen({
    super.key,
    this.rantId,
  });

  @override
  State<CreateEditRantScreen> createState() => _CreateEditRantScreenState();
}

class _CreateEditRantScreenState extends State<CreateEditRantScreen> {
  final _formKey = GlobalKey<FormState>();
  final RantService _rantService = RantService();
  final StorageService _storageService = StorageService();

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();
  final TextEditingController _courtController = TextEditingController();

  MoodTag _selectedMood = MoodTag.salty;
  RantCategory _selectedCategory = RantCategory.lineDisputes;
  int _intensity = 3;
  bool _isAnonymous = false;
  String? _imagePath;

  bool _isLoading = false;
  bool _isUploadingImage = false;
  bool _isPreviewMode = false;
  List<String> _courtSuggestions = [];

  int _currentPromptIndex = 0;
  final List<String> _dailyPrompts = [
    "What was the most egregious line call you witnessed today?",
    "Did a banger refuse to dink and smash straight into your chest?",
    "Share the story of your most satisfying third-shot drop comeback victory!",
    "Who committed the most shameless kitchen foot fault and pretended it didn't happen?",
    "Paddle debate: Is \$300 carbon fiber tech ruining rec court pickleball?",
    "What's your biggest pet peeve during open play rotation?",
    "Stacking disaster or brilliant strategy? Tell us how your partnership went.",
    "Did you hit an around-the-post (ATP) or Erne that got disputed?",
  ];

  void _rotatePrompt() {
    setState(() {
      _currentPromptIndex = (_currentPromptIndex + 1) % _dailyPrompts.length;
    });
  }

  @override
  void initState() {
    super.initState();
    _loadCourtSuggestions();
    if (widget.rantId != null) {
      _loadExistingRant();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    _courtController.dispose();
    super.dispose();
  }

  Future<void> _loadCourtSuggestions() async {
    try {
      final leaderboard = await _rantService.getCourtLeaderboard();
      if (mounted) {
        setState(() {
          _courtSuggestions = leaderboard
              .map((r) => r['court_name'] as String?)
              .whereType<String>()
              .toList();
          if (_courtSuggestions.isEmpty) {
            _courtSuggestions = [
              'Memorial Park Courts',
              'Sunset Park Courts',
              'Pecan Grove Pickleball Center',
              'Eastside Rec Center',
              'Metro Sports Complex',
              'Community Center Gym',
            ];
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _loadExistingRant() async {
    setState(() => _isLoading = true);
    final auth = context.read<AuthProvider>();
    final rant = await _rantService.getRantDetails(
      widget.rantId!,
      currentUserId: auth.currentUser?.id,
      isModerator: auth.isModerator,
    );
    if (rant != null && mounted) {
      setState(() {
        _titleController.text = rant.title;
        _bodyController.text = rant.body;
        _courtController.text = rant.courtName ?? '';
        _selectedMood = rant.moodTag;
        _selectedCategory = rant.category;
        _intensity = rant.intensity;
        _isAnonymous = rant.isAnonymous;
        _imagePath = rant.imagePath;
        _isLoading = false;
      });
    } else if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImage() async {
    final user = context.read<AuthProvider>().currentUser;
    if (user == null) return;

    try {
      final picker = ImagePicker();
      // Keep existing compression step before upload
      final pickedFile = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (pickedFile != null) {
        setState(() => _isUploadingImage = true);

        final previousUrl = _imagePath;
        final publicUrl = await _storageService.uploadRantImage(
          userId: user.id,
          file: pickedFile,
        );

        if (previousUrl != null && previousUrl.startsWith('http')) {
          await _storageService.deleteByPublicUrl(
            bucket: StorageService.rantImagesBucket,
            publicUrl: previousUrl,
          );
        }

        if (mounted) {
          setState(() {
            _imagePath = publicUrl;
            _isUploadingImage = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploadingImage = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not upload photo: $e'),
            backgroundColor: AppColors.dangerRed,
          ),
        );
      }
    }
  }

  Future<void> _submitRant() async {
    if (!_formKey.currentState!.validate()) return;

    final auth = context.read<AuthProvider>();
    if (auth.currentUser == null) return;

    if (auth.isSuspended) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account suspended. You cannot post or edit rants.'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      if (widget.rantId != null) {
        // Edit flow
        await _rantService.editRant(
          rantId: widget.rantId!,
          currentUser: auth.currentUser!,
          title: _titleController.text,
          body: _bodyController.text,
          moodTag: _selectedMood,
          category: _selectedCategory,
          intensity: _intensity,
          courtName: _courtController.text,
          imagePath: _imagePath,
          isAnonymous: _isAnonymous,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Rant updated successfully!'),
              backgroundColor: AppColors.pickleballGreen,
            ),
          );
          context.pop();
        }
      } else {
        // Create flow
        final result = await _rantService.createRant(
          author: auth.currentUser!,
          title: _titleController.text,
          body: _bodyController.text,
          moodTag: _selectedMood,
          category: _selectedCategory,
          intensity: _intensity,
          courtName: _courtController.text,
          imagePath: _imagePath,
          isAnonymous: _isAnonymous,
        );

        if (mounted) {
          // Show Result Dialog: Live vs Pending
          await showDialog(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              title: Row(
                children: [
                  Icon(
                    result.isLive ? Icons.check_circle_rounded : Icons.hourglass_top_rounded,
                    color: result.isLive ? AppColors.pickleballGreen : AppColors.warningOrange,
                    size: 26,
                  ),
                  const SizedBox(width: 10),
                  Text(result.isLive ? 'Rant is LIVE!' : 'Rant PENDING'),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.reason,
                    style: const TextStyle(fontSize: 14, height: 1.4),
                  ),
                  const SizedBox(height: 12),
                  if (!result.isLive)
                    Text(
                      'Our court moderators will inspect your submission soon. You can monitor status in your profile.',
                      style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6)),
                    ),
                ],
              ),
              actions: [
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    context.goNamed(RouteNames.feed);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: result.isLive ? AppColors.pickleballGreen : AppColors.warningOrange,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Return to Courts'),
                ),
              ],
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: AppColors.dangerRed,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final isEditing = widget.rantId != null;

    if (_isLoading && isEditing) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Rant')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    // Mock Rant for Preview Mode
    final previewRant = RantModel(
      id: 'preview',
      authorId: auth.currentUser?.id ?? 'me',
      title: _titleController.text.isEmpty ? 'Your Rant Title' : _titleController.text,
      body: _bodyController.text.isEmpty ? 'Your rant body text will appear here...' : _bodyController.text,
      moodTag: _selectedMood,
      category: _selectedCategory,
      intensity: _intensity,
      courtName: _courtController.text.isNotEmpty ? _courtController.text : null,
      imagePath: _imagePath,
      isAnonymous: _isAnonymous,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      authorUsername: _isAnonymous ? 'Anonymous Dinker' : (auth.currentUser?.username ?? 'You'),
      authorRole: _isAnonymous ? null : auth.currentUser?.role,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Rant' : 'Serve a Rant'),
        actions: [
          TextButton.icon(
            icon: Icon(
              _isPreviewMode ? Icons.edit_note_rounded : Icons.visibility_rounded,
              size: 18,
            ),
            label: Text(_isPreviewMode ? 'Edit' : 'Preview'),
            onPressed: () {
              setState(() => _isPreviewMode = !_isPreviewMode);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: _isPreviewMode
            ? SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.ballYellow.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.info_outline, color: AppColors.ballYellowDark, size: 20),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Preview Mode: This is how your rant will look on the public courts.',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                    RantCard(
                      rant: previewRant,
                      currentUser: auth.currentUser,
                    ),
                    const SizedBox(height: 24),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: PrimaryButton(
                        label: isEditing ? 'Save Changes' : 'Confirm & Post Rant',
                        isLoading: _isLoading,
                        onPressed: _submitRant,
                      ),
                    ),
                  ],
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Daily Prompt Suggestion (Rotating List)
                      if (!isEditing) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 20),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.pickleballGreen.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.pickleballGreen.withValues(alpha: 0.3)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.lightbulb_rounded, color: AppColors.ballYellowDark, size: 20),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'Daily Court Prompt',
                                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.pickleballGreen),
                                  ),
                                  const Spacer(),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(20),
                                    onTap: _rotatePrompt,
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      child: Row(
                                        children: [
                                          Icon(Icons.refresh_rounded, size: 14, color: AppColors.pickleballGreen),
                                          SizedBox(width: 4),
                                          Text(
                                            'Next Idea',
                                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.pickleballGreen),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '"${_dailyPrompts[_currentPromptIndex]}"',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, fontStyle: FontStyle.italic),
                              ),
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  icon: const Icon(Icons.edit_note_rounded, size: 16, color: AppColors.pickleballGreen),
                                  label: const Text(
                                    'Use Prompt in Body',
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.pickleballGreen),
                                  ),
                                  onPressed: () {
                                    final prompt = _dailyPrompts[_currentPromptIndex];
                                    if (_bodyController.text.isEmpty) {
                                      _bodyController.text = '$prompt\n\n';
                                    } else {
                                      _bodyController.text += '\n\n$prompt\n';
                                    }
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Prompt added to your rant! Add your spice below.'),
                                        duration: Duration(seconds: 2),
                                        backgroundColor: AppColors.pickleballGreen,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Rant Title Field
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Rant Title',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                          ),
                          ValueListenableBuilder<TextEditingValue>(
                            valueListenable: _titleController,
                            builder: (context, value, child) {
                              return Text(
                                '${value.text.length}/${AppConstants.maxTitleLength}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: value.text.length > AppConstants.maxTitleLength
                                      ? AppColors.dangerRed
                                      : Colors.grey,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _titleController,
                        maxLength: AppConstants.maxTitleLength,
                        buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                        decoration: const InputDecoration(
                          hintText: 'e.g. Blatant foot fault on match point!',
                          prefixIcon: Icon(Icons.title_rounded, size: 20),
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Please give your rant a punchy title.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Rant Body Field
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'What Happened on the Court?',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                          ),
                          ValueListenableBuilder<TextEditingValue>(
                            valueListenable: _bodyController,
                            builder: (context, value, child) {
                              return Text(
                                '${value.text.length}/${AppConstants.maxBodyLength}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: value.text.length > AppConstants.maxBodyLength
                                      ? AppColors.dangerRed
                                      : Colors.grey,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _bodyController,
                        maxLines: 5,
                        maxLength: AppConstants.maxBodyLength,
                        buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                        decoration: const InputDecoration(
                          hintText: 'Explain the line call, paddle drama, kitchen violation, or partner play...',
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Rant body cannot be empty.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),

                      // Mood Selector
                      const Text(
                        'Mood Tag',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: MoodTag.values.map((mood) {
                          final isSelected = _selectedMood == mood;
                          return MoodChip(
                            mood: mood.label,
                            isSelected: isSelected,
                            onSelected: (_) {
                              setState(() => _selectedMood = mood);
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),

                      // Category Dropdown
                      const Text(
                        'Dispute Category',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<RantCategory>(
                        initialValue: _selectedCategory,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.category_outlined, size: 20),
                        ),
                        items: RantCategory.values.map((cat) {
                          return DropdownMenuItem(
                            value: cat,
                            child: Text(cat.label),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedCategory = val);
                          }
                        },
                      ),
                      const SizedBox(height: 20),

                      // Intensity Slider
                      IntensityMeter(
                        intensity: _intensity,
                        onChanged: (val) => setState(() => _intensity = val),
                      ),
                      const SizedBox(height: 20),

                      // Court Autocomplete
                      const Text(
                        'Court Location (Optional)',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Autocomplete<String>(
                        initialValue: TextEditingValue(text: _courtController.text),
                        optionsBuilder: (textEditingValue) {
                          if (textEditingValue.text.isEmpty) {
                            return const Iterable<String>.empty();
                          }
                          return _courtSuggestions.where((option) {
                            return option.toLowerCase().contains(textEditingValue.text.toLowerCase());
                          });
                        },
                        onSelected: (selection) {
                          _courtController.text = selection;
                        },
                        fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                          // keep controller in sync
                          controller.addListener(() {
                            _courtController.text = controller.text;
                          });
                          return AppTextField(
                            controller: controller,
                            focusNode: focusNode,
                            hint: 'e.g. Sunset Park Courts, Memorial Park',
                            prefixIcon: const Icon(Icons.location_on_outlined, size: 20),
                          );
                        },
                      ),
                      const SizedBox(height: 20),

                      // Image attachment
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Attach Court Evidence (Optional)',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                          ),
                          TextButton.icon(
                            icon: _isUploadingImage
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.add_photo_alternate_outlined, size: 18),
                            label: Text(
                              _isUploadingImage
                                  ? 'Uploading...'
                                  : (_imagePath != null ? 'Change Photo' : 'Add Photo'),
                            ),
                            onPressed: _isUploadingImage ? null : _pickImage,
                          ),
                        ],
                      ),
                      if (_imagePath != null && _imagePath!.isNotEmpty) ...[
                        Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.network(
                                _imagePath!,
                                height: 160,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                loadingBuilder: (context, child, loadingProgress) {
                                  if (loadingProgress == null) return child;
                                  return Container(
                                    height: 160,
                                    width: double.infinity,
                                    color: Colors.grey.withValues(alpha: 0.15),
                                    alignment: Alignment.center,
                                    child: const CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.pickleballGreen,
                                    ),
                                  );
                                },
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    height: 160,
                                    width: double.infinity,
                                    color: Colors.grey.withValues(alpha: 0.15),
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      Icons.broken_image_outlined,
                                      color: Colors.grey,
                                      size: 36,
                                    ),
                                  );
                                },
                              ),
                            ),
                            Positioned(
                              top: 8,
                              right: 8,
                              child: CircleAvatar(
                                radius: 16,
                                backgroundColor: Colors.black54,
                                child: IconButton(
                                  icon: const Icon(Icons.close, size: 16, color: Colors.white),
                                  onPressed: () async {
                                    final oldUrl = _imagePath;
                                    setState(() => _imagePath = null);
                                    if (oldUrl != null && oldUrl.startsWith('http')) {
                                      await _storageService.deleteByPublicUrl(
                                        bucket: StorageService.rantImagesBucket,
                                        publicUrl: oldUrl,
                                      );
                                    }
                                  },
                                  padding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Anonymous Toggle Switch
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.visibility_off_outlined, color: AppColors.pickleballGreen),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Post Anonymously',
                                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                                  ),
                                  Text(
                                    'Your handle will appear as "Anonymous Dinker" to other players.',
                                    style: TextStyle(fontSize: 11, color: Colors.grey),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: _isAnonymous,
                              activeThumbColor: AppColors.pickleballGreen,
                              onChanged: (val) => setState(() => _isAnonymous = val),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),

                      // Submit button
                      PrimaryButton(
                        label: isEditing ? 'Save Changes' : 'Serve This Rant',
                        isLoading: _isLoading,
                        onPressed: _submitRant,
                      ),
                      const SizedBox(height: 32),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
