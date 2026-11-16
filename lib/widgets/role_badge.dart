import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_constants.dart';

class RoleBadge extends StatelessWidget {
  final String role;
  final bool showUserRole;

  const RoleBadge({
    super.key,
    required this.role,
    this.showUserRole = false,
  });

  @override
  Widget build(BuildContext context) {
    final normalizedRole = role.toLowerCase();

    if (normalizedRole == AppConstants.roleUser && !showUserRole) {
      return const SizedBox.shrink();
    }

    Color color;
    IconData icon;
    String label;

    switch (normalizedRole) {
      case AppConstants.roleAdmin:
        color = AppColors.roleAdmin;
        icon = Icons.star_rounded;
        label = 'ADMIN';
        break;
      case AppConstants.roleModerator:
        color = AppColors.roleModerator;
        icon = Icons.shield_rounded;
        label = 'MOD';
        break;
      default:
        color = AppColors.roleUser;
        icon = Icons.person_rounded;
        label = 'PLAYER';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}
