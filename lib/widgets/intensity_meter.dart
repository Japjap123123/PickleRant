import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_constants.dart';

class IntensityMeter extends StatelessWidget {
  final int intensity;
  final ValueChanged<int>? onChanged;
  final bool isCompact;

  const IntensityMeter({
    super.key,
    required this.intensity,
    this.onChanged,
    this.isCompact = false,
  });

  Color _getColorForIntensity(int val) {
    switch (val) {
      case 1:
        return const Color(0xFF4CAF50); // Green
      case 2:
        return const Color(0xFF8BC34A); // Light Green
      case 3:
        return AppColors.ballYellow;     // Yellow
      case 4:
        return const Color(0xFFFF9800); // Orange
      case 5:
        return AppColors.dangerRed;      // Red
      default:
        return AppColors.pickleballGreen;
    }
  }

  @override
  Widget build(BuildContext context) {
    final clampedIntensity = intensity.clamp(1, 5);
    final activeColor = _getColorForIntensity(clampedIntensity);
    final label = AppConstants.intensityLabels[clampedIntensity] ?? 'Intensity $clampedIntensity';

    // Interactive slider view
    if (onChanged != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Intensity Level',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.85),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: activeColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: activeColor.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$clampedIntensity/5: ',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: activeColor,
                      ),
                    ),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: activeColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: activeColor,
              inactiveTrackColor: activeColor.withValues(alpha: 0.2),
              thumbColor: activeColor,
              overlayColor: activeColor.withValues(alpha: 0.15),
              valueIndicatorColor: activeColor,
              trackHeight: 6,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
            ),
            child: Slider(
              value: clampedIntensity.toDouble(),
              min: 1,
              max: 5,
              divisions: 4,
              label: label,
              onChanged: (val) => onChanged!(val.round()),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(5, (index) {
              final step = index + 1;
              final isStepActive = step <= clampedIntensity;
              return Text(
                '$step',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isStepActive ? FontWeight.w800 : FontWeight.w500,
                  color: isStepActive ? activeColor : Colors.grey,
                ),
              );
            }),
          ),
        ],
      );
    }

    // Display-only badge / pips
    if (isCompact) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(5, (index) {
              final isActive = (index + 1) <= clampedIntensity;
              return Container(
                width: 6,
                height: 12,
                margin: const EdgeInsets.only(right: 2),
                decoration: BoxDecoration(
                  color: isActive ? activeColor : activeColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              );
            }),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: activeColor,
            ),
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: activeColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: activeColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(5, (index) {
              final isActive = (index + 1) <= clampedIntensity;
              return Container(
                width: 7,
                height: 14,
                margin: const EdgeInsets.only(right: 3),
                decoration: BoxDecoration(
                  color: isActive ? activeColor : activeColor.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(2),
                ),
              );
            }),
          ),
          const SizedBox(width: 6),
          Text(
            '$clampedIntensity/5 $label',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: activeColor,
            ),
          ),
        ],
      ),
    );
  }
}
