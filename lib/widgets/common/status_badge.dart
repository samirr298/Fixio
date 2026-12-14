import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';

/// Reusable Pill Tag / Status Badge component matching Fixio's design system.
class StatusBadge extends StatelessWidget {
  final String label;
  final Color textColor;
  final Color backgroundColor;
  final IconData? icon;
  final double fontSize;

  const StatusBadge({
    super.key,
    required this.label,
    this.textColor = AppColors.primary,
    this.backgroundColor = AppColors.primaryLight,
    this.icon,
    this.fontSize = 10.0,
  });

  factory StatusBadge.verifiedPro({Key? key}) {
    return StatusBadge(
      key: key,
      label: 'Verified Pro',
      textColor: AppColors.primary,
      backgroundColor: AppColors.primaryLight,
      icon: Icons.verified,
    );
  }

  factory StatusBadge.emergency({Key? key}) {
    return StatusBadge(
      key: key,
      label: 'SOS 24/7',
      textColor: AppColors.emergencyRedDark,
      backgroundColor: AppColors.emergencyRedLight,
      icon: Icons.bolt,
    );
  }

  factory StatusBadge.pending({Key? key, String label = 'Pending Verification'}) {
    return StatusBadge(
      key: key,
      label: label,
      textColor: AppColors.warningAmber,
      backgroundColor: AppColors.warningAmberLight,
      icon: Icons.hourglass_top,
    );
  }

  factory StatusBadge.approved({Key? key, String label = 'Authorized'}) {
    return StatusBadge(
      key: key,
      label: label,
      textColor: AppColors.successGreen,
      backgroundColor: AppColors.successGreenLight,
      icon: Icons.verified,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 2, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}
