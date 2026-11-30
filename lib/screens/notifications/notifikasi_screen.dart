import 'package:flutter/material.dart';

import '../../app_routes.dart';
import '../../models/app_notification.dart';
import '../../models/food_item.dart';
import '../../services/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/info_callout.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';
import '../inventory/makananku_screen.dart';

enum _NotificationFilter {
  all('Semua'),
  unread('Belum dibaca');

  const _NotificationFilter(this.label);

  final String label;
}

/// Screen 11: Notification inbox aligned with `notification/views.py` & `notification/api.py`.
class NotifikasiScreen extends StatefulWidget {
  const NotifikasiScreen({
    super.key,
    this.onOpenInventory,
    this.onOpenFoodDetail,
    this.onOpenEditProfile,
  });

  final VoidCallback? onOpenInventory;
  final FoodItemCallback? onOpenFoodDetail;
  final VoidCallback? onOpenEditProfile;

  @override
  State<NotifikasiScreen> createState() => _NotifikasiScreenState();
}

class _NotifikasiScreenState extends State<NotifikasiScreen> {
  _NotificationFilter _filter = _NotificationFilter.all;
  bool _didInitialRefresh = false;
  bool _isRefreshing = false;
  String? _busyNotificationId;
  bool _isMarkingAll = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _didInitialRefresh) return;
      _didInitialRefresh = true;
      _refreshReminders(silentError: true);
    });
  }

  Future<void> _refreshReminders({bool silentError = false}) async {
    if (_isRefreshing || !mounted) return;
    final state = AppStateScope.read(context);
    if (!state.isAuthenticated) return;

    setState(() => _isRefreshing = true);
    try {
      await state.refreshNotifications();
    } on ApiException catch (err) {
      if (!silentError) {
        _showSnack(err.message);
      }
    } catch (_) {
      if (!silentError) {
        _showSnack('Gagal memperbarui pengingat.');
      }
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  Future<void> _markRead(AppState state, String id) async {
    if (_busyNotificationId != null || _isMarkingAll) return;
    setState(() => _busyNotificationId = id);
    try {
      await state.markNotificationRead(id);
    } on ApiException catch (err) {
      _showSnack(err.message);
    } catch (_) {
      _showSnack('Gagal menandai notifikasi sudah dibaca.');
    } finally {
      if (mounted) {
        setState(() => _busyNotificationId = null);
      }
    }
  }

  Future<void> _markAllRead(AppState state) async {
    if (_isMarkingAll || _busyNotificationId != null) return;
    setState(() => _isMarkingAll = true);
    try {
      await state.markAllNotificationsRead();
    } on ApiException catch (err) {
      _showSnack(err.message);
    } catch (_) {
      _showSnack('Gagal menandai semua notifikasi.');
    } finally {
      if (mounted) {
        setState(() => _isMarkingAll = false);
      }
    }
  }

  void _openFood(FoodItem food) {
    if (widget.onOpenFoodDetail != null) {
      widget.onOpenFoodDetail!(food);
      return;
    }
    showFoodDetailSheet(context, food, const TitikRouteCallbacks());
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final allNotifications = state.notifications;
    final unreadCount = state.unreadNotificationCount;
    final visibleNotifications = _filter == _NotificationFilter.unread
        ? allNotifications.where((item) => !item.isRead).toList()
        : allNotifications.toList();
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: canPop ? AppBar() : null,
      body: SafeArea(
        top: !canPop,
        child: RefreshIndicator(
          color: AppColors.teal,
          onRefresh: _refreshReminders,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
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
              if (!state.profile.hasValidEmail) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                InfoCallout(
                  title: 'Email Pengingat Belum Aktif',
                  body:
                      'Tambahkan email aktif di Profil agar pengingat kedaluwarsa dapat dikirimkan ke email.',
                  icon: Icons.mark_email_unread_outlined,
                  tone: InfoCalloutTone.warning,
                  ctaLabel: widget.onOpenEditProfile != null
                      ? 'Atur Email di Profil'
                      : null,
                  onCtaPressed: widget.onOpenEditProfile,
                ),
              ],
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
                          color: isSelected
                              ? AppColors.teal
                              : AppColors.textPrimary,
                        ),
                        onSelected: (_) => setState(() => _filter = filter),
                      );
                    }).toList(),
                  ),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      OutlinedButton.icon(
                        onPressed: _isRefreshing ? null : _refreshReminders,
                        icon: _isRefreshing
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.refresh_rounded, size: 16),
                        label: const Text('Perbarui Pengingat'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.teal,
                          side: const BorderSide(color: AppColors.teal),
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: 6,
                          ),
                          textStyle: AppTheme.bodyStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (unreadCount > 0)
                        TextButton(
                          onPressed:
                              _isMarkingAll ? null : () => _markAllRead(state),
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
                        _filter == _NotificationFilter.unread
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
                        'Pengingat H-7, H-3, dan H-1 akan muncul saat makanan di inventori mendekati tanggal kedaluwarsa.',
                        textAlign: TextAlign.center,
                        style: AppTheme.bodyStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (widget.onOpenInventory != null) ...<Widget>[
                        const SizedBox(height: AppSpacing.lg),
                        OutlinedButton(
                          onPressed: widget.onOpenInventory,
                          child: const Text('Buka Makananku'),
                        ),
                      ],
                    ],
                  ),
                )
              else
                ...visibleNotifications.map((notification) {
                  final linkedFood = notification.foodItemId != null
                      ? state.getFoodById(notification.foodItemId!)
                      : null;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: _NotificationCard(
                      notification: notification,
                      linkedFood: linkedFood,
                      isBusy: _busyNotificationId == notification.id,
                      onMarkRead: notification.isRead
                          ? null
                          : () => _markRead(state, notification.id),
                      onOpenFood:
                          linkedFood != null ? () => _openFood(linkedFood) : null,
                    ),
                  );
                }),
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
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.notification,
    required this.linkedFood,
    required this.isBusy,
    this.onMarkRead,
    this.onOpenFood,
  });

  final AppNotification notification;
  final FoodItem? linkedFood;
  final bool isBusy;
  final VoidCallback? onMarkRead;
  final VoidCallback? onOpenFood;

  @override
  Widget build(BuildContext context) {
    final isUnread = !notification.isRead;
    final radius = BorderRadius.circular(AppSpacing.radiusLg);
    final hasActiveFood = notification.foodItemId != null && linkedFood != null;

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
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: isUnread ? AppColors.teal : AppColors.border,
                          shape: BoxShape.circle,
                        ),
                      ),
                      StatusBadge.reminderDay(
                        notification.reminderDays,
                        compact: true,
                      ),
                      StatusBadge.fromEmailStatus(
                        notification.emailStatus,
                        compact: true,
                      ),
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
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.xs,
                    children: <Widget>[
                      if (notification.expiryDate != null)
                        Text(
                          'Kedaluwarsa: ${formatIndonesianDate(notification.expiryDate!)}',
                          style: AppTheme.bodyStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      Text(
                        notification.timeLabel,
                        style: AppTheme.bodyStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Divider(height: 1),
                  const SizedBox(height: AppSpacing.md),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: <Widget>[
                        if (hasActiveFood)
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              InkWell(
                                onTap: onOpenFood,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusPill,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.olive,
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.radiusPill,
                                    ),
                                  ),
                                  child: Text(
                                    linkedFood!.name,
                                    style: AppTheme.bodyStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.oliveDark,
                                    ),
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: onOpenFood,
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm,
                                    vertical: AppSpacing.xs,
                                  ),
                                  minimumSize: const Size(0, 30),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: const Text('Lihat makanan'),
                              ),
                            ],
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.canvas,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusPill,
                              ),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Text(
                              'Makanan telah dihapus',
                              style: AppTheme.bodyStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        if (onMarkRead != null)
                          TextButton(
                            onPressed: isBusy ? null : onMarkRead,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xs,
                              ),
                              minimumSize: const Size(0, 32),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: isBusy
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Tandai sudah dibaca'),
                          ),
                      ],
                    ),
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
