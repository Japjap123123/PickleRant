import 'dart:io';
import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../data/models/enums.dart';

class UserAvatar extends StatelessWidget {
  final String? avatarPath;
  final String username;
  final double radius;
  final UserRole? role;
  final SkillLevel? skillLevel;
  final bool isAnonymous;

  const UserAvatar({
    super.key,
    this.avatarPath,
    required this.username,
    this.radius = 20,
    this.role,
    this.skillLevel,
    this.isAnonymous = false,
  });

  Color _getSkillColor(SkillLevel? level) {
    switch (level) {
      case SkillLevel.pro:
        return AppColors.ballYellowDark;
      case SkillLevel.advanced:
        return const Color(0xFF9C27B0);
      case SkillLevel.intermediate:
        return AppColors.pickleballGreen;
      case SkillLevel.beginner:
      default:
        return const Color(0xFF64B5F6);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isAnonymous) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: Colors.grey.shade400,
        child: Icon(
          Icons.visibility_off_rounded,
          size: radius * 1.1,
          color: Colors.white,
        ),
      );
    }

    final borderColor = role == UserRole.admin
        ? AppColors.roleAdmin
        : (role == UserRole.moderator ? AppColors.roleModerator : _getSkillColor(skillLevel));

    final initial = username.isNotEmpty ? username[0].toUpperCase() : '?';

    Widget inner;
    if (avatarPath != null && avatarPath!.isNotEmpty && File(avatarPath!).existsSync()) {
      inner = CircleAvatar(
        radius: radius - 2,
        backgroundImage: FileImage(File(avatarPath!)),
      );
    } else {
      inner = CircleAvatar(
        radius: radius - 2,
        backgroundColor: AppColors.pickleballGreen.withValues(alpha: 0.15),
        child: Text(
          initial,
          style: TextStyle(
            fontSize: radius * 0.9,
            fontWeight: FontWeight.w800,
            color: AppColors.pickleballGreenDark,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: 2),
      ),
      child: inner,
    );
  }
}
