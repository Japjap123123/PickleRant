import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

enum BannerType {
  info,
  warning,
  danger,
  success,
}

class StatusBanner extends StatelessWidget {
  final String title;
  final String message;
  final BannerType type;
  final IconData? icon;
  final Widget? trailing;
  final VoidCallback? onDismiss;

  const StatusBanner({
    super.key,
    required this.title,
    required this.message,
    this.type = BannerType.info,
    this.icon,
    this.trailing,
    this.onDismiss,
  });

  const StatusBanner.suspended({
    super.key,
    required String untilDate,
    this.trailing,
    this.onDismiss,
  })  : title = 'Account Suspended',
        message = 'Your account is suspended until $untilDate. You can read rants, but cannot post, comment, react, or report.',
        type = BannerType.danger,
        icon = Icons.block_rounded;

  const StatusBanner.pendingTrust({
    super.key,
    required int approvedCount,
    this.trailing,
    this.onDismiss,
  })  : title = 'New Player Trust Period',
        message = 'Your rants will be reviewed by court moderators until you have 3 approved rants ($approvedCount/3 approved).',
        type = BannerType.warning,
        icon = Icons.hourglass_top_rounded;

  const StatusBanner.strikes({
    super.key,
    required int strikeCount,
    this.trailing,
    this.onDismiss,
  })  : title = 'Active Strikes Warning',
        message = strikeCount == 2
            ? 'FINAL WARNING: You have 2 strikes. A 3rd strike will result in an automatic 7-day court suspension.'
            : 'You have 1 strike on your court record. Please follow community pickleball guidelines.',
        type = BannerType.danger,
        icon = Icons.warning_amber_rounded;

  @override
  Widget build(BuildContext context) {
    Color primaryColor;
    IconData defaultIcon;

    switch (type) {
      case BannerType.danger:
        primaryColor = AppColors.dangerRed;
        defaultIcon = Icons.error_outline_rounded;
        break;
      case BannerType.warning:
        primaryColor = AppColors.warningOrange;
        defaultIcon = Icons.warning_amber_rounded;
        break;
      case BannerType.success:
        primaryColor = AppColors.pickleballGreen;
        defaultIcon = Icons.check_circle_outline_rounded;
        break;
      case BannerType.info:
        primaryColor = AppColors.infoBlue;
        defaultIcon = Icons.info_outline_rounded;
        break;
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: primaryColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: primaryColor.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon ?? defaultIcon,
            color: primaryColor,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: primaryColor,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
          if (onDismiss != null) ...[
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              onPressed: onDismiss,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              color: primaryColor,
            ),
          ],
        ],
      ),
    );
  }
}
