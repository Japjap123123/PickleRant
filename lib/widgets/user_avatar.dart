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

  bool _isNetworkUrl(String value) {
    return value.startsWith('http://') || value.startsWith('https://');
  }

  bool _isAssetPath(String value) {
    return value.startsWith('assets/');
  }

  Widget _buildInitialFallback(String initial, double innerRadius) {
    return CircleAvatar(
      radius: innerRadius,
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
    final innerRadius = radius - 2;
    final diameter = innerRadius * 2;
    final path = avatarPath?.trim() ?? '';

    Widget inner;
    if (path.isNotEmpty && _isNetworkUrl(path)) {
      inner = ClipOval(
        child: SizedBox(
          width: diameter,
          height: diameter,
          child: Image.network(
            path,
            width: diameter,
            height: diameter,
            fit: BoxFit.cover,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Container(
                width: diameter,
                height: diameter,
                color: AppColors.pickleballGreen.withValues(alpha: 0.12),
                alignment: Alignment.center,
                child: SizedBox(
                  width: innerRadius * 0.8,
                  height: innerRadius * 0.8,
                  child: const CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.pickleballGreen,
                  ),
                ),
              );
            },
            errorBuilder: (context, error, stackTrace) {
              return _buildInitialFallback(initial, innerRadius);
            },
          ),
        ),
      );
    } else if (path.isNotEmpty && _isAssetPath(path)) {
      inner = ClipOval(
        child: SizedBox(
          width: diameter,
          height: diameter,
          child: Image.asset(
            path,
            width: diameter,
            height: diameter,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return _buildInitialFallback(initial, innerRadius);
            },
          ),
        ),
      );
    } else if (path.isNotEmpty && path.runes.length <= 4) {
      // Preset emoji avatar (e.g. 🥒, 🏓, 🎾, 🏆)
      inner = CircleAvatar(
        radius: innerRadius,
        backgroundColor: AppColors.pickleballGreen.withValues(alpha: 0.15),
        child: Text(
          path,
          style: TextStyle(fontSize: radius * 0.95),
        ),
      );
    } else {
      inner = _buildInitialFallback(initial, innerRadius);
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
