import 'package:flutter/material.dart';

import '../../app_routes.dart';
import '../../models/food_item.dart';
import '../../models/food_offer.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/food_artwork.dart';
import '../../widgets/info_callout.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';

/// Home dashboard tab showing reminder summary, KPI stats, urgent fridge items,
/// and nearby community food-sharing previews.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.callbacks,
    required this.onSwitchTab,
  });

  final TitikRouteCallbacks callbacks;
  final ValueChanged<int> onSwitchTab;

  void _handleConsumeFood(BuildContext context, AppState state, FoodItem food) {
    final originalIndex = state.foods.indexWhere((item) => item.id == food.id);
    final removed = state.consumeFood(food.id);
    if (removed == null) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text('${removed.name} ditandai sudah dikonsumsi.'),
        action: SnackBarAction(
          label: 'Urungkan',
          onPressed: () {
            state.restoreFood(
              removed,
              index: originalIndex >= 0 ? originalIndex : null,
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final profile = state.profile;
    final urgentFoods = state.urgentFoods;
    final communityOffers = state.communityOffers;
    final unreadCount = state.unreadNotificationCount;

    return ColoredBox(
      color: AppColors.canvas,
      child: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.xxxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _HomeTopBar(
                area: profile.area,
                initials: profile.initials,
                unreadCount: unreadCount,
                onOpenNotifications: callbacks.onOpenNotifications,
                onOpenProfile: callbacks.onOpenProfile,
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                'Selamat Datang, ${profile.displayName}',
                style: AppTheme.editorialStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                  height: 1.2,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Satu tempat untuk melihat makananmu dan hal penting hari ini.',
                style: AppTheme.bodyStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                  height: 1.48,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              _QuickReminderBanner(
                urgentCount: urgentFoods.length,
                unreadCount: unreadCount,
                onTap: callbacks.onOpenNotifications,
              ),
              const SizedBox(height: AppSpacing.xl),
              _HomeKpiRow(
                savedFoodCount: state.foods.length,
                urgentCount: urgentFoods.length,
                activeShareCount: state.myOffers.length,
                onTapInventory: () => onSwitchTab(1),
                onTapSharing: () => onSwitchTab(2),
              ),
              const SizedBox(height: AppSpacing.xxl),
              SectionHeader(
                title: 'Perlu Segera Diperhatikan',
                titleFontSize: 20,
                trailing: TextButton(
                  onPressed: () => onSwitchTab(1),
                  child: const Text('Lihat semua'),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (urgentFoods.isEmpty)
                InfoCallout(
                  title: 'Semua bahan makanan aman',
                  body:
                      'Belum ada bahan yang mendekati perkiraan kedaluwarsa saat ini.',
                  icon: Icons.check_circle_outline_rounded,
                  tone: InfoCalloutTone.olive,
                  ctaLabel: 'Lihat semua isi kulkas',
                  onCtaPressed: () => onSwitchTab(1),
                )
              else
                Column(
                  children: urgentFoods
                      .take(3)
                      .map(
                        (food) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: _UrgentFoodCard(
                            food: food,
                            onTap: callbacks.onEditFood != null
                                ? () => callbacks.onEditFood!(food)
                                : null,
                            onConsume: () =>
                                _handleConsumeFood(context, state, food),
                            onShare: callbacks.onShareFood != null
                                ? () => callbacks.onShareFood!(food)
                                : null,
                          ),
                        ),
                      )
                      .toList(growable: false),
                ),
              const SizedBox(height: AppSpacing.xl),
              SectionHeader(
                title: 'Penawaran Terdekat',
                titleFontSize: 20,
                trailing: TextButton(
                  onPressed: () => onSwitchTab(2),
                  child: const Text('Lihat semua'),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (communityOffers.isEmpty)
                const InfoCallout(
                  title: 'Belum ada penawaran terdekat',
                  body:
                      'Penawaran berbagi dari tetangga kos akan muncul di sini.',
                  icon: Icons.storefront_outlined,
                  tone: InfoCalloutTone.tealTint,
                )
              else
                SizedBox(
                  height: 236,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    itemCount: communityOffers.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(width: AppSpacing.md),
                    itemBuilder: (context, index) {
                      final offer = communityOffers[index];
                      return SizedBox(
                        width: 232,
                        child: _NearbyOfferCard(
                          offer: offer,
                          onTap: callbacks.onOpenOfferDetail != null
                              ? () => callbacks.onOpenOfferDetail!(offer)
                              : null,
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeTopBar extends StatelessWidget {
  const _HomeTopBar({
    required this.area,
    required this.initials,
    required this.unreadCount,
    this.onOpenNotifications,
    this.onOpenProfile,
  });

  final String area;
  final String initials;
  final int unreadCount;
  final VoidCallback? onOpenNotifications;
  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                border: Border.all(color: AppColors.border),
                boxShadow: AppColors.cardShadow,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    Icons.location_on_outlined,
                    size: 16,
                    color: AppColors.teal,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Text(
                      area,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.bodyStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Tooltip(
          message: 'Notifikasi',
          child: Material(
            color: AppColors.surface,
            shape: const CircleBorder(
              side: BorderSide(color: AppColors.border),
            ),
            child: InkWell(
              key: const Key('home-notifications-btn'),
              onTap: onOpenNotifications,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 42,
                height: 42,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    const Icon(
                      Icons.notifications_none_rounded,
                      size: 22,
                      color: AppColors.textPrimary,
                    ),
                    if (unreadCount > 0)
                      Positioned(
                        right: 6,
                        top: 6,
                        child: IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            constraints: const BoxConstraints(
                              minWidth: 17,
                              minHeight: 17,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.dangerFg,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusPill,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              unreadCount > 9 ? '9+' : '$unreadCount',
                              style: AppTheme.bodyStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.surface,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Material(
          color: AppColors.olive,
          shape: const CircleBorder(
            side: BorderSide(color: AppColors.border),
          ),
          child: InkWell(
            onTap: onOpenProfile,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 42,
              height: 42,
              child: Center(
                child: Text(
                  initials,
                  style: AppTheme.bodyStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.oliveDark,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickReminderBanner extends StatelessWidget {
  const _QuickReminderBanner({
    required this.urgentCount,
    required this.unreadCount,
    this.onTap,
  });

  final int urgentCount;
  final int unreadCount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final title = urgentCount > 0
        ? '$urgentCount makanan mendekati perkiraan kedaluwarsa'
        : 'Semua makanan aman';
    final subtitle = unreadCount > 0
        ? '$unreadCount pengingat baru · Ketuk untuk melihat detail.'
        : 'Pantau kondisi bahan agar tidak ada yang terbuang.';

    return EditorialCard(
      backgroundColor: AppColors.olive,
      padding: const EdgeInsets.all(AppSpacing.lg),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            ),
            child: Icon(
              urgentCount > 0
                  ? Icons.notifications_active_outlined
                  : Icons.eco_outlined,
              size: 20,
              color: AppColors.oliveDark,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: AppTheme.bodyStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  subtitle,
                  style: AppTheme.bodyStyle(
                    fontSize: 12,
                    color: AppColors.oliveDark,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          const Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: AppColors.oliveDark,
          ),
        ],
      ),
    );
  }
}

class _HomeKpiRow extends StatelessWidget {
  const _HomeKpiRow({
    required this.savedFoodCount,
    required this.urgentCount,
    required this.activeShareCount,
    required this.onTapInventory,
    required this.onTapSharing,
  });

  final int savedFoodCount;
  final int urgentCount;
  final int activeShareCount;
  final VoidCallback onTapInventory;
  final VoidCallback onTapSharing;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: _KpiCard(
              value: '$savedFoodCount',
              label: 'Makanan tersimpan',
              caption: 'Tercatat di kulkasmu',
              valueColor: AppColors.teal,
              onTap: onTapInventory,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _KpiCard(
              value: '$urgentCount',
              label: 'Perlu diperhatikan',
              caption: 'Mendekati kedaluwarsa',
              valueColor:
                  urgentCount > 0 ? AppColors.warningFg : AppColors.oliveDark,
              onTap: onTapInventory,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _KpiCard(
              value: '$activeShareCount',
              label: 'Sedang dibagikan',
              caption: 'Penawaran aktif',
              valueColor: AppColors.tealDeep,
              onTap: onTapSharing,
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.value,
    required this.label,
    required this.caption,
    required this.valueColor,
    required this.onTap,
  });

  final String value;
  final String label;
  final String caption;
  final Color valueColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return EditorialCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      radius: AppSpacing.radiusMd,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            value,
            style: AppTheme.editorialStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: valueColor,
              height: 1.1,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: AppTheme.bodyStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                caption,
                style: AppTheme.bodyStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UrgentFoodCard extends StatelessWidget {
  const _UrgentFoodCard({
    required this.food,
    required this.onConsume,
    this.onShare,
    this.onTap,
  });

  final FoodItem food;
  final VoidCallback onConsume;
  final VoidCallback? onShare;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return EditorialCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.olive,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                ),
                child: Icon(
                  food.category.icon,
                  size: 20,
                  color: AppColors.oliveDark,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      food.name,
                      style: AppTheme.bodyStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${food.category.label} · Beli ${food.purchasedLabel}',
                      style: AppTheme.bodyStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              StatusBadge.fromUrgency(
                food.urgency,
                food.statusLabel,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onConsume,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                  ),
                  icon: const Icon(Icons.check_rounded, size: 16),
                  label: const Text(
                    'Konsumsi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FilledButton.icon(
                  onPressed: food.isShared ? null : onShare,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                  ),
                  icon: const Icon(Icons.volunteer_activism_outlined, size: 16),
                  label: Text(
                    food.isShared ? 'Dibagikan' : 'Bagikan',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NearbyOfferCard extends StatelessWidget {
  const _NearbyOfferCard({
    required this.offer,
    this.onTap,
  });

  final FoodOffer offer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return EditorialCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          FoodArtwork(
            category: offer.category,
            height: 92,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            badgeText: offer.distanceLabel,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            offer.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.bodyStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
              height: 1.3,
            ),
          ),
          const Spacer(),
          Row(
            children: <Widget>[
              const Icon(
                Icons.place_outlined,
                size: 14,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  offer.areaLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: <Widget>[
              StatusBadge(
                label: offer.isClaimed ? 'Sudah diklaim' : offer.deadlineLabel,
                variant: offer.isClaimed
                    ? StatusBadgeVariant.neutral
                    : StatusBadgeVariant.info,
                icon: offer.isClaimed
                    ? Icons.check_circle_outline_rounded
                    : Icons.schedule_rounded,
                compact: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
