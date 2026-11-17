import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../data/models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/storage_service.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/user_avatar.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final StorageService _storageService = StorageService();
  late TextEditingController _bioController;
  late TextEditingController _paddleController;
  late TextEditingController _courtController;

  late SkillLevel _selectedSkillLevel;
  String? _selectedAvatarPath;
  bool _isSaving = false;
  bool _isUploadingAvatar = false;

  final List<String> _presetAvatars = [
    '🥒', // Pickle
    '🏓', // Paddle
    '🎾', // Pickleball
    '🏆', // Trophy
    '⚡', // Lightning
    '🧢', // Visor
    '🔥', // Heat
    '👟', // Court Shoe
  ];

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().currentUser;
    _bioController = TextEditingController(text: user?.bio ?? '');
    _paddleController = TextEditingController(text: user?.favoritePaddle ?? '');
    _courtController = TextEditingController(text: user?.homeCourt ?? '');
    _selectedSkillLevel = user?.skillLevel ?? SkillLevel.intermediate;
    _selectedAvatarPath = user?.avatarPath;
  }

  @override
  void dispose() {
    _bioController.dispose();
    _paddleController.dispose();
    _courtController.dispose();
    super.dispose();
  }

  Future<void> _pickImageFromGallery() async {
    final user = context.read<AuthProvider>().currentUser;
    if (user == null) return;

    try {
      final picker = ImagePicker();
      // Keep existing compression step before upload
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 600,
        maxHeight: 600,
        imageQuality: 85,
      );

      if (picked != null) {
        setState(() => _isUploadingAvatar = true);

        final previousUrl = _selectedAvatarPath;
        final publicUrl = await _storageService.uploadAvatar(
          userId: user.id,
          file: picked,
        );

        if (previousUrl != null && previousUrl.startsWith('http')) {
          await _storageService.deleteByPublicUrl(
            bucket: StorageService.avatarsBucket,
            publicUrl: previousUrl,
          );
        }

        if (mounted) {
          setState(() {
            _selectedAvatarPath = publicUrl;
            _isUploadingAvatar = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploadingAvatar = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not upload avatar: $e'),
            backgroundColor: AppColors.dangerRed,
          ),
        );
      }
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    final auth = context.read<AuthProvider>();

    final success = await auth.updateProfile(
      bio: _bioController.text,
      skillLevel: _selectedSkillLevel,
      favoritePaddle: _paddleController.text,
      homeCourt: _courtController.text,
      avatarPath: _selectedAvatarPath,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated successfully!'),
          backgroundColor: AppColors.pickleballGreen,
        ),
      );
      context.pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(auth.errorMessage ?? 'Failed to update profile.'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = context.watch<AuthProvider>().currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _saveProfile,
            child: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.pickleballGreen),
                  )
                : const Text(
                    'Save',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.pickleballGreen,
                      fontSize: 16,
                    ),
                  ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Avatar Preview & Picker
            Center(
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  UserAvatar(
                    avatarPath: _selectedAvatarPath,
                    username: user?.username ?? 'User',
                    radius: 50,
                  ),
                  InkWell(
                    onTap: _isUploadingAvatar ? null : _pickImageFromGallery,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: AppColors.pickleballGreen,
                        shape: BoxShape.circle,
                      ),
                      child: _isUploadingAvatar
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(
                              Icons.camera_alt_rounded,
                              size: 20,
                              color: Colors.white,
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Preset Avatars Row
            Text(
              'Or pick a court avatar badge:',
              style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: _presetAvatars.map((emoji) {
                  final isSelected = _selectedAvatarPath == emoji;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(30),
                      onTap: () {
                        setState(() => _selectedAvatarPath = emoji);
                      },
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isSelected
                              ? AppColors.pickleballGreen.withValues(alpha: 0.2)
                              : theme.cardColor,
                          border: Border.all(
                            color: isSelected ? AppColors.pickleballGreen : Colors.grey.withValues(alpha: 0.3),
                            width: isSelected ? 2.5 : 1,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          emoji,
                          style: const TextStyle(fontSize: 24),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 24),

            // Bio
            AppTextField(
              controller: _bioController,
              label: 'Bio / Play Style',
              hint: 'e.g. 3rd shot drop enthusiast, kitchen dink master, weekend tournament grinder.',
              maxLines: 3,
              maxLength: 160,
              prefixIcon: const Icon(Icons.edit_note_rounded),
            ),
            const SizedBox(height: 16),

            // Skill Level Dropdown
            Text(
              'Skill Level (DUPR / Self-Rated)',
              style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<SkillLevel>(
              initialValue: _selectedSkillLevel,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.sports_tennis_rounded, color: AppColors.pickleballGreen),
              ),
              items: SkillLevel.values.map((skill) {
                return DropdownMenuItem(
                  value: skill,
                  child: Text(skill.toMap()),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() => _selectedSkillLevel = val);
                }
              },
            ),
            const SizedBox(height: 16),

            // Favorite Paddle
            AppTextField(
              controller: _paddleController,
              label: 'Favorite Paddle',
              hint: 'e.g. Selkirk Vanguard Control, CRBN 1X 14mm',
              maxLength: 50,
              prefixIcon: const Icon(Icons.sports_baseball_outlined),
            ),
            const SizedBox(height: 16),

            // Home Court
            AppTextField(
              controller: _courtController,
              label: 'Home Court / Club',
              hint: 'e.g. Sunset Park Courts, Metro Pickle Club',
              maxLength: 60,
              prefixIcon: const Icon(Icons.location_on_outlined),
            ),
            const SizedBox(height: 32),

            PrimaryButton(
              label: 'Save Profile Changes',
              icon: Icons.check_circle_outline_rounded,
              isLoading: _isSaving,
              onPressed: _saveProfile,
            ),
          ],
        ),
      ),
    );
  }
}
