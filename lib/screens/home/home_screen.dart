import 'package:flutter/material.dart';

import '../../app_routes.dart';
import '../../models/food_item.dart';
import '../../models/food_offer.dart';
import '../../services/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/food_artwork.dart';
import '../../widgets/info_callout.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';
import '../profile/server_settings_sheet.dart';

/// Home dashboard tab aligned with `TitikLapar/views.py` dashboard KPIs and feeds.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.callbacks,
    required this.onSwitchTab,
  });

  final TitikRouteCallbacks callbacks;
  final ValueChanged<int> onSwitchTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final Set<String> _busyFoodIds = <String>{};

  Future<void> _handleConsumeFood(AppState state, FoodItem food) async {
    if (_busyFoodIds.contains(food.id)) return;
    setState(() => _busyFoodIds.add(food.id));

    final previousStatus = food.status;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await state.changeFoodStatus(food.id, FoodStatus.consumed);
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text('${food.name} ditandai sudah dikonsumsi.'),
          action: previousStatus == FoodStatus.stored
              ? SnackBarAction(
                  label: 'Urungkan',
                  onPressed: () {
                    state.changeFoodStatus(food.id, FoodStatus.stored);
                  },
                )
              : null,
        ),
      );
    } on ApiException catch (err) {
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err.message)));
    } catch (_) {
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Gagal memperbarui status makanan.')),
        );
    } finally {
      if (mounted) {
        setState(() => _busyFoodIds.remove(food.id));
      }
    }
  }

  void _openServerSettings() {
    if (widget.callbacks.onOpenServerSettings != null) {
      widget.callbacks.onOpenServerSettings!();
      return;
    }
    showServerSettingsSheet(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final profile = state.profile;
    final attentionFoods = state.attentionFoods.take(3).toList(growable: false);
    final previewOffers = state.offers
        .where((offer) => offer.isActive && !offer.isExpired)
        .take(4)
        .toList(growable: false);
    final unreadCount = state.unreadNotificationCount;
    final quickNotifications = state.quickNotifications;

    return ColoredBox(
      color: AppColors.canvas,
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.teal,
          onRefresh: state.loadAll,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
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
                  isLocalDemo: state.apiConfig.isLocalDemo,
                  onOpenLocations: widget.callbacks.onOpenLocations,
                  onOpenServerSettings: _openServerSettings,
                  onOpenNotifications: widget.callbacks.onOpenNotifications,
                  onOpenProfile: widget.callbacks.onOpenProfile,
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
                  unreadCount: unreadCount,
                  quickNotificationsCount: quickNotifications.length,
                  latestTitle: quickNotifications.isNotEmpty
                      ? quickNotifications.first.title
                      : null,
                  attentionCount: state.attentionCount,
                  onTap: widget.callbacks.onOpenNotifications,
                ),
                const SizedBox(height: AppSpacing.xl),
                _HomeKpiRow(
                  storedCount: state.storedCount,
                  attentionCount: state.attentionCount,
                  sharedCount: state.sharedCount,
                  onTapInventory: () => widget.onSwitchTab(1),
                  onTapSharing: () => widget.onSwitchTab(2),
                ),
                const SizedBox(height: AppSpacing.xxl),
                SectionHeader(
                  title: 'Perlu Segera Diperhatikan',
                  titleFontSize: 20,
                  trailing: TextButton(
                    onPressed: () => widget.onSwitchTab(1),
                    child: const Text('Lihat semua'),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (attentionFoods.isEmpty)
                  InfoCallout(
                    title: 'Semua bahan makanan aman',
                    body:
                        'Belum ada bahan yang kedaluwarsa dalam 0–3 hari ke depan.',
                    icon: Icons.check_circle_outline_rounded,
                    tone: InfoCalloutTone.olive,
                    ctaLabel: 'Lihat semua isi kulkas',
                    onCtaPressed: () => widget.onSwitchTab(1),
                  )
                else
                  Column(
                    children: attentionFoods
                        .map(
                          (food) => Padding(
                            padding:
                                const EdgeInsets.only(bottom: AppSpacing.md),
                            child: _UrgentFoodCard(
                              food: food,
                              isBusy: _busyFoodIds.contains(food.id),
                              onTap: widget.callbacks.onOpenFoodDetail != null
                                  ? () => widget.callbacks.onOpenFoodDetail!(food)
                                  : null,
                              onConsume: () => _handleConsumeFood(state, food),
                              onShare: food.status == FoodStatus.stored &&
                                      !food.isExpired &&
                                      widget.callbacks.onShareFood != null
                                  ? () => widget.callbacks.onShareFood!(food)
                                  : null,
                            ),
                          ),
                        )
                        .toList(growable: false),
                  ),
                const SizedBox(height: AppSpacing.xl),
                if (state.defaultLocation == null) ...<Widget>[
                  InfoCallout(
                    title: 'Lokasi bawaan belum dipilih',
                    body:
                        'Simpan dan pilih lokasi bawaan agar jarak penawaran terdekat dapat dihitung otomatis.',
                    icon: Icons.add_location_alt_outlined,
                    tone: InfoCalloutTone.tealTint,
                    ctaLabel: 'Kelola Lokasi',
                    onCtaPressed: widget.callbacks.onOpenLocations,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],
                SectionHeader(
                  title: 'Penawaran Aktif & Terdekat',
                  titleFontSize: 20,
                  trailing: TextButton(
                    onPressed: () => widget.onSwitchTab(2),
                    child: const Text('Lihat semua'),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (previewOffers.isEmpty)
                  const InfoCallout(
                    title: 'Belum ada penawaran aktif',
                    body:
                        'Penawaran berbagi dari tetangga kos akan muncul di sini.',
                    icon: Icons.storefront_outlined,
                    tone: InfoCalloutTone.tealTint,
                  )
                else
                  SizedBox(
                    height: 244,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      itemCount: previewOffers.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(width: AppSpacing.md),
                      itemBuilder: (context, index) {
                        final offer = previewOffers[index];
                        return SizedBox(
                          width: 232,
                          child: _NearbyOfferCard(
                            offer: offer,
                            onTap: widget.callbacks.onOpenOfferDetail != null
                                ? () => widget.callbacks.onOpenOfferDetail!(offer)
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
      ),
    );
  }
}

class _HomeTopBar extends StatelessWidget {
  const _HomeTopBar({
    required this.area,
    required this.initials,
    required this.unreadCount,
    required this.isLocalDemo,
    this.onOpenLocations,
    this.onOpenServerSettings,
    this.onOpenNotifications,
    this.onOpenProfile,
  });

  final String area;
  final String initials;
  final int unreadCount;
  final bool isLocalDemo;
  final VoidCallback? onOpenLocations;
  final VoidCallback? onOpenServerSettings;
  final VoidCallback? onOpenNotifications;
  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final modeBg = isLocalDemo ? AppColors.olive : AppColors.tealTint;
    final modeFg = isLocalDemo ? AppColors.oliveDark : AppColors.teal;

    return Row(
      children: <Widget>[
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Material(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
              child: InkWell(
                key: const Key('home-location-pill'),
                onTap: onOpenLocations,
                borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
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
                      if (onOpenLocations != null) ...<Widget>[
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Material(
          color: modeBg,
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
          child: InkWell(
            key: const Key('home-server-mode-chip'),
            onTap: onOpenServerSettings,
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                border: Border.all(color: modeFg.withValues(alpha: 0.25)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    isLocalDemo
                        ? Icons.offline_bolt_outlined
                        : Icons.cloud_done_outlined,
                    size: 13,
                    color: modeFg,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    isLocalDemo ? 'Demo' : 'Live',
                    style: AppTheme.bodyStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: modeFg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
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
                width: 40,
                height: 40,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    const Icon(
                      Icons.notifications_none_rounded,
                      size: 21,
                      color: AppColors.textPrimary,
                    ),
                    if (unreadCount > 0)
                      Positioned(
                        right: 5,
                        top: 5,
                        child: IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            constraints: const BoxConstraints(
                              minWidth: 16,
                              minHeight: 16,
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
        const SizedBox(width: AppSpacing.xs),
        Material(
          color: AppColors.olive,
          shape: const CircleBorder(
            side: BorderSide(color: AppColors.border),
          ),
          child: InkWell(
            key: const Key('home-profile-btn'),
            onTap: onOpenProfile,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 40,
              height: 40,
              child: Center(
                child: Text(
                  initials,
                  style: AppTheme.bodyStyle(
                    fontSize: 13,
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
    required this.unreadCount,
    required this.quickNotificationsCount,
    required this.attentionCount,
    this.latestTitle,
    this.onTap,
  });

  final int unreadCount;
  final int quickNotificationsCount;
  final int attentionCount;
  final String? latestTitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final String title;
    final String subtitle;

    if (unreadCount > 0) {
      title = '$unreadCount pengingat baru belum dibaca';
      subtitle = latestTitle != null
          ? '$latestTitle · Ketuk untuk melihat detail.'
          : 'Ketuk untuk melihat pengingat kedaluwarsa terbaru.';
    } else if (attentionCount > 0) {
      title = '$attentionCount bahan perlu diperhatikan (0–3 hari)';
      subtitle = 'Segera konsumsi atau bagikan sebelum melewati batas simpan.';
    } else {
      title = 'Semua makanan terpantau aman';
      subtitle = quickNotificationsCount > 0
          ? '$quickNotificationsCount pengingat tersimpan · Ketuk untuk cek.'
          : 'Pantau kondisi bahan agar tidak ada yang terbuang.';
    }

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
              unreadCount > 0 || attentionCount > 0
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
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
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
    required this.storedCount,
    required this.attentionCount,
    required this.sharedCount,
    required this.onTapInventory,
    required this.onTapSharing,
  });

  final int storedCount;
  final int attentionCount;
  final int sharedCount;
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
              value: '$storedCount',
              label: 'Makanan tersimpan',
              caption: 'Status STORED',
              valueColor: AppColors.teal,
              onTap: onTapInventory,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _KpiCard(
              value: '$attentionCount',
              label: 'Perlu diperhatikan',
              caption: 'Kedaluwarsa 0–3 hari',
              valueColor:
                  attentionCount > 0 ? AppColors.warningFg : AppColors.oliveDark,
              onTap: onTapInventory,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _KpiCard(
              value: '$sharedCount',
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
    required this.isBusy,
    required this.onConsume,
    this.onShare,
    this.onTap,
  });

  final FoodItem food;
  final bool isBusy;
  final VoidCallback onConsume;
  final VoidCallback? onShare;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final canShare = food.status == FoodStatus.stored && !food.isExpired;
    final shareLabel = food.status == FoodStatus.offered
        ? 'Dibagikan'
        : (food.isExpired ? 'Kedaluwarsa' : 'Bagikan');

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
              StatusBadge.fromFoodItem(food, compact: true),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isBusy ? null : onConsume,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                  ),
                  icon: isBusy
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_rounded, size: 16),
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
                  onPressed: !isBusy && canShare ? onShare : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                  ),
                  icon: const Icon(Icons.volunteer_activism_outlined, size: 16),
                  label: Text(
                    shareLabel,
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
            photoUrl: offer.normalizedPhotoUrl,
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
                  '${offer.areaLabel} · ${offer.isMine ? 'Milikmu' : offer.ownerName}',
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
              Flexible(
                child: StatusBadge(
                  label: offer.deadlineLabel,
                  variant: offer.isMine
                      ? StatusBadgeVariant.owner
                      : StatusBadgeVariant.info,
                  icon: Icons.schedule_rounded,
                  compact: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
