import 'package:flutter/material.dart';

import '../../models/app_notification.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';

enum _NotificationFilter {
  semua('Semua'),
  belumDibaca('Belum dibaca');

  const _NotificationFilter(this.label);
  final String label;
}

/// Screen 11: Notification inbox for food expiry reminders.
class NotifikasiScreen extends StatefulWidget {
  const NotifikasiScreen({
    super.key,
    this.onOpenInventory,
  });

  final VoidCallback? onOpenInventory;

  @override
  State<NotifikasiScreen> createState() => _NotifikasiScreenState();
}

class _NotifikasiScreenState extends State<NotifikasiScreen> {
  _NotificationFilter _filter = _NotificationFilter.semua;

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final allNotifications = state.notifications;
    final unreadCount = state.unreadNotificationCount;
    final visibleNotifications = _filter == _NotificationFilter.belumDibaca
        ? allNotifications.where((item) => !item.isRead).toList()
        : allNotifications.toList();
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: canPop ? AppBar() : null,
      body: SafeArea(
        top: !canPop,
        child: ListView(
          padding: AppSpacing.pagePadding.copyWith(bottom: AppSpacing.xxxl),
          children: <Widget>[
            SectionHeader(
              title: 'Notifikasi',
              subtitle:
                  'Pengingat tentang makananmu. Keputusan tetap ada padamu.',
              trailing: StatusBadge(
                label: '$unreadCount belum dibaca',
                variant: unreadCount > 0
                    ? StatusBadgeVariant.info
                    : StatusBadgeVariant.neutral,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: <Widget>[
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: _NotificationFilter.values.map((filter) {
                    final isSelected = _filter == filter;
                    return ChoiceChip(
                      label: Text(filter.label),
                      selected: isSelected,
                      showCheckmark: false,
                      selectedColor: AppColors.tealTint,
                      backgroundColor: AppColors.surface,
                      side: BorderSide(
                        color: isSelected ? AppColors.teal : AppColors.border,
                      ),
                      labelStyle: AppTheme.bodyStyle(
                        fontSize: 13,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w500,
                        color:
                            isSelected ? AppColors.teal : AppColors.textPrimary,
                      ),
                      onSelected: (_) => setState(() => _filter = filter),
                    );
                  }).toList(),
                ),
                if (unreadCount > 0)
                  TextButton(
                    onPressed: state.markAllNotificationsRead,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      minimumSize: const Size(0, 34),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Tandai semua dibaca'),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            if (visibleNotifications.isEmpty)
              EditorialCard(
                padding: const EdgeInsets.all(AppSpacing.xxl),
                child: Column(
                  children: <Widget>[
                    Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        color: AppColors.tealTint,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.notifications_none_rounded,
                        size: 26,
                        color: AppColors.teal,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      _filter == _NotificationFilter.belumDibaca
                          ? 'Semua pengingat sudah dibaca'
                          : 'Belum ada notifikasi',
                      textAlign: TextAlign.center,
                      style: AppTheme.editorialStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Pengingat akan muncul saat makanan di inventori mendekati perkiraan kedaluwarsa.',
                      textAlign: TextAlign.center,
                      style: AppTheme.bodyStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...visibleNotifications.map(
                (notification) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: _NotificationCard(
                    notification: notification,
                    onMarkRead: notification.isRead
                        ? null
                        : () => state.markNotificationRead(notification.id),
                    onOpenInventory: widget.onOpenInventory,
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: Text(
                "Status 'Belum dibaca' menunjukkan pesan baru. Membuka pesan tidak mengubah status makanan.",
                style: AppTheme.bodyStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.notification,
    this.onMarkRead,
    this.onOpenInventory,
  });

  final AppNotification notification;
  final VoidCallback? onMarkRead;
  final VoidCallback? onOpenInventory;

  @override
  Widget build(BuildContext context) {
    final isUnread = !notification.isRead;
    final radius = BorderRadius.circular(AppSpacing.radiusLg);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: radius,
        border: Border.all(
          color: isUnread
              ? AppColors.teal.withValues(alpha: 0.45)
              : AppColors.border,
        ),
        boxShadow: AppColors.cardShadow,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (isUnread)
              Container(
                height: 3,
                color: AppColors.teal,
              ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: isUnread ? AppColors.teal : AppColors.border,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          notification.categoryLabel,
                          style: AppTheme.bodyStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      StatusBadge(
                        label: isUnread ? 'Belum dibaca' : 'Sudah dibaca',
                        variant: isUnread
                            ? StatusBadgeVariant.info
                            : StatusBadgeVariant.neutral,
                        compact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    notification.title,
                    style: AppTheme.bodyStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    notification.body,
                    style: AppTheme.bodyStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Divider(height: 1),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: <Widget>[
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            notification.timeLabel,
                            style: AppTheme.bodyStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          InkWell(
                            onTap: onOpenInventory,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusPill),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.olive,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusPill,
                                ),
                              ),
                              child: Text(
                                notification.foodName,
                                style: AppTheme.bodyStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.oliveDark,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (onMarkRead != null)
                        TextButton(
                          onPressed: onMarkRead,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: AppSpacing.xs,
                            ),
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Tandai sudah dibaca'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
