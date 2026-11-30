import 'package:flutter/material.dart';

import '../models/app_notification.dart';
import '../models/food_item.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';

/// Semantic color variants for [StatusBadge].
enum StatusBadgeVariant {
  safe,
  warning,
  danger,
  info,
  owner,
  neutral,
}

/// Compact pill badge communicating freshness, lifecycle, reminder, or email status.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.variant = StatusBadgeVariant.neutral,
    this.icon,
    this.compact = false,
  });

  /// Creates a badge directly from a [FoodItem]'s [ExpiryUrgency].
  factory StatusBadge.fromUrgency(
    ExpiryUrgency urgency,
    String label, {
    Key? key,
    bool compact = false,
  }) {
    final variant = switch (urgency) {
      ExpiryUrgency.aman => StatusBadgeVariant.safe,
      ExpiryUrgency.mendesak => StatusBadgeVariant.warning,
      ExpiryUrgency.bahaya => StatusBadgeVariant.danger,
      ExpiryUrgency.tanpaTanggal => StatusBadgeVariant.neutral,
    };
    final icon = switch (urgency) {
      ExpiryUrgency.aman => Icons.check_circle_outline_rounded,
      ExpiryUrgency.mendesak => Icons.schedule_rounded,
      ExpiryUrgency.bahaya => Icons.priority_high_rounded,
      ExpiryUrgency.tanpaTanggal => Icons.event_note_outlined,
    };
    return StatusBadge(
      key: key,
      label: label,
      variant: variant,
      icon: icon,
      compact: compact,
    );
  }

  /// Creates a badge from a [FoodItem]'s [FoodStatus].
  factory StatusBadge.fromFoodStatus(
    FoodStatus status, {
    Key? key,
    bool compact = false,
  }) {
    final (variant, icon) = switch (status) {
      FoodStatus.stored => (
          StatusBadgeVariant.safe,
          Icons.kitchen_outlined,
        ),
      FoodStatus.offered => (
          StatusBadgeVariant.owner,
          Icons.volunteer_activism_outlined,
        ),
      FoodStatus.consumed => (
          StatusBadgeVariant.neutral,
          Icons.check_circle_outline_rounded,
        ),
    };
    return StatusBadge(
      key: key,
      label: status.label,
      variant: variant,
      icon: icon,
      compact: compact,
    );
  }

  /// Creates a badge from a [FoodItem]'s overall expiration state and countdown.
  factory StatusBadge.fromFoodItem(
    FoodItem item, {
    Key? key,
    bool compact = false,
  }) {
    return switch (item.expirationState) {
      ExpirationState.consumed => StatusBadge(
          key: key,
          label: item.statusLabel,
          variant: StatusBadgeVariant.neutral,
          icon: Icons.check_circle_outline_rounded,
          compact: compact,
        ),
      ExpirationState.expired => StatusBadge(
          key: key,
          label: item.statusLabel,
          variant: StatusBadgeVariant.danger,
          icon: Icons.error_outline_rounded,
          compact: compact,
        ),
      ExpirationState.expiresToday => StatusBadge(
          key: key,
          label: item.statusLabel,
          variant: StatusBadgeVariant.danger,
          icon: Icons.priority_high_rounded,
          compact: compact,
        ),
      ExpirationState.fresh => StatusBadge.fromUrgency(
          item.urgency,
          item.statusLabel,
          key: key,
          compact: compact,
        ),
    };
  }

  /// Creates an `H-7`, `H-3`, or `H-1` reminder stage badge.
  factory StatusBadge.reminderDay(
    int? reminderDays, {
    Key? key,
    bool compact = false,
  }) {
    final (variant, label) = switch (reminderDays) {
      1 => (StatusBadgeVariant.danger, 'H-1'),
      3 => (StatusBadgeVariant.warning, 'H-3'),
      7 => (StatusBadgeVariant.info, 'H-7'),
      _ => (StatusBadgeVariant.neutral, 'Pengingat'),
    };
    return StatusBadge(
      key: key,
      label: label,
      variant: variant,
      icon: Icons.notifications_active_outlined,
      compact: compact,
    );
  }

  /// Creates a badge representing [EmailStatus] delivery state.
  factory StatusBadge.fromEmailStatus(
    EmailStatus status, {
    Key? key,
    bool compact = false,
  }) {
    final (variant, icon) = switch (status) {
      EmailStatus.sent => (
          StatusBadgeVariant.safe,
          Icons.mark_email_read_outlined,
        ),
      EmailStatus.pending || EmailStatus.sending => (
          StatusBadgeVariant.warning,
          Icons.schedule_send_outlined,
        ),
      EmailStatus.failed => (
          StatusBadgeVariant.danger,
          Icons.error_outline_rounded,
        ),
      EmailStatus.skipped => (
          StatusBadgeVariant.neutral,
          Icons.mail_lock_outlined,
        ),
    };
    return StatusBadge(
      key: key,
      label: status.label,
      variant: variant,
      icon: icon,
      compact: compact,
    );
  }

  final String label;
  final StatusBadgeVariant variant;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, Color? borderColor) = switch (variant) {
      StatusBadgeVariant.safe => (
          AppColors.olive,
          AppColors.oliveDark,
          null,
        ),
      StatusBadgeVariant.warning => (
          AppColors.warningBg,
          AppColors.warningFg,
          null,
        ),
      StatusBadgeVariant.danger => (
          AppColors.dangerBg,
          AppColors.dangerFg,
          null,
        ),
      StatusBadgeVariant.info => (
          AppColors.tealTint,
          AppColors.teal,
          null,
        ),
      StatusBadgeVariant.owner => (
          AppColors.lime.withValues(alpha: 0.35),
          AppColors.tealDeep,
          AppColors.lime,
        ),
      StatusBadgeVariant.neutral => (
          AppColors.canvas,
          AppColors.textSecondary,
          AppColors.border,
        ),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.sm : AppSpacing.md,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        border: borderColor != null ? Border.all(color: borderColor) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: compact ? 12 : 14, color: fg),
            const SizedBox(width: AppSpacing.xs),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.bodyStyle(
                fontSize: compact ? 11 : 12,
                fontWeight: FontWeight.w600,
                color: fg,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
