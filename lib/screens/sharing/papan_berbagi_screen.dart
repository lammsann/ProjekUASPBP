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
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';
import '../location/lokasi_tersimpan_screen.dart';
import 'buat_penawaran_screen.dart';
import 'detail_penawaran_screen.dart';

enum _BoardSegment {
  all,
  mine,
}

/// Community food-sharing board with search, radius/sort filters, pagination, and owner actions.
class PapanBerbagiScreen extends StatefulWidget {
  const PapanBerbagiScreen({
    super.key,
    required this.callbacks,
  });

  final TitikRouteCallbacks callbacks;

  @override
  State<PapanBerbagiScreen> createState() => _PapanBerbagiScreenState();
}

class _PapanBerbagiScreenState extends State<PapanBerbagiScreen> {
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';
  int? _radiusKm;
  String _sortBy = 'nearest';
  FoodCategory? _selectedCategory;
  _BoardSegment _segment = _BoardSegment.all;
  int _currentPage = 1;
  String? _busyOfferId;

  static const List<int?> _radiusOptions = <int?>[null, 1, 2, 5, 10];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.dangerFg : null,
        ),
      );
  }

  String _radiusLabel(int? km) {
    if (km == null) return 'Semua area';
    return '$km km';
  }

  String _sortLabel(String sortBy) {
    return sortBy == 'nearest' ? 'Terdekat' : 'Terbaru';
  }

  void _openCreateOffer() {
    if (widget.callbacks.onOpenCreateOffer != null) {
      widget.callbacks.onOpenCreateOffer!();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BuatPenawaranScreen(
          onOpenLocations: _openLocations,
        ),
      ),
    );
  }

  void _openEditOffer(FoodOffer offer) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BuatPenawaranScreen(
          initialOffer: offer,
          onOpenLocations: _openLocations,
        ),
      ),
    );
  }

  void _openOfferDetail(FoodOffer offer) {
    if (widget.callbacks.onOpenOfferDetail != null) {
      widget.callbacks.onOpenOfferDetail!(offer);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetailPenawaranScreen(
          offerId: offer.id,
          onLihatLokasi: (id) {
            Navigator.of(context).popUntil((r) => r.isFirst);
            AppStateScope.read(context).focusOfferOnMap(
              id,
              switchToMapTab: true,
            );
          },
          onEditOffer: _openEditOffer,
        ),
      ),
    );
  }

  void _openLocations() {
    if (widget.callbacks.onOpenLocations != null) {
      widget.callbacks.onOpenLocations!();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const LokasiTersimpanScreen(),
      ),
    );
  }

  Future<void> _showRadiusSheet() async {
    final selected = await showModalBottomSheet<int?>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.lg,
              AppSpacing.xl,
              AppSpacing.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Radius pencarian',
                  style: AppTheme.editorialStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Tampilkan penawaran di sekitar lokasi bawaanmu.',
                  style: AppTheme.bodyStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                ..._radiusOptions.map((km) {
                  final isSelected = km == _radiusKm;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    tileColor: isSelected ? AppColors.tealTint : null,
                    leading: Icon(
                      Icons.radar_rounded,
                      color:
                          isSelected ? AppColors.teal : AppColors.textSecondary,
                    ),
                    title: Text(
                      _radiusLabel(km),
                      style: AppTheme.bodyStyle(
                        fontSize: 15,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w500,
                        color: isSelected
                            ? AppColors.tealDeep
                            : AppColors.textPrimary,
                      ),
                    ),
                    trailing: isSelected
                        ? const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.teal,
                          )
                        : null,
                    onTap: () => Navigator.of(sheetContext).pop(km ?? -1),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );

    if (selected != null && mounted) {
      setState(() {
        _radiusKm = selected == -1 ? null : selected;
        _currentPage = 1;
      });
    }
  }

  Future<void> _showSortSheet({required bool hasDefaultLocation}) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.lg,
              AppSpacing.xl,
              AppSpacing.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Urutkan penawaran',
                  style: AppTheme.editorialStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                ListTile(
                  enabled: hasDefaultLocation,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                  tileColor: hasDefaultLocation && _sortBy == 'nearest'
                      ? AppColors.tealTint
                      : null,
                  leading: Icon(
                    Icons.near_me_outlined,
                    color: hasDefaultLocation && _sortBy == 'nearest'
                        ? AppColors.teal
                        : AppColors.textSecondary,
                  ),
                  title: Text(
                    'Terdekat',
                    style: AppTheme.bodyStyle(
                      fontSize: 15,
                      fontWeight: hasDefaultLocation && _sortBy == 'nearest'
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: hasDefaultLocation
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                  subtitle: !hasDefaultLocation
                      ? Text(
                          'Atur lokasi bawaan terlebih dahulu',
                          style: AppTheme.bodyStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        )
                      : null,
                  trailing: hasDefaultLocation && _sortBy == 'nearest'
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.teal,
                        )
                      : null,
                  onTap: hasDefaultLocation
                      ? () => Navigator.of(sheetContext).pop('nearest')
                      : null,
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                  tileColor: (!hasDefaultLocation || _sortBy == 'newest')
                      ? AppColors.tealTint
                      : null,
                  leading: Icon(
                    Icons.schedule_rounded,
                    color: (!hasDefaultLocation || _sortBy == 'newest')
                        ? AppColors.teal
                        : AppColors.textSecondary,
                  ),
                  title: Text(
                    'Terbaru',
                    style: AppTheme.bodyStyle(
                      fontSize: 15,
                      fontWeight: (!hasDefaultLocation || _sortBy == 'newest')
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
                  ),
                  trailing: (!hasDefaultLocation || _sortBy == 'newest')
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.teal,
                        )
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop('newest'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (selected != null && mounted) {
      setState(() {
        _sortBy = selected;
        _currentPage = 1;
      });
    }
  }

  Future<void> _completeOffer(AppState state, FoodOffer offer) async {
    setState(() => _busyOfferId = offer.id);
    try {
      await state.completeOffer(offer.id);
      _showSnackBar('Penawaran "${offer.title}" ditandai sudah diambil.');
    } on ApiException catch (err) {
      _showSnackBar(err.message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _busyOfferId = null);
      }
    }
  }

  Future<void> _confirmDeleteOffer(AppState state, FoodOffer offer) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.lg,
              AppSpacing.xl,
              AppSpacing.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Hapus penawaran?',
                  style: AppTheme.editorialStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Penawaran "${offer.title}" akan dihapus dari Papan Berbagi dan status makanan dikembalikan menjadi Tersimpan.',
                  style: AppTheme.bodyStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(sheetContext).pop(false),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(sheetContext).pop(true),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.dangerFg,
                          foregroundColor: AppColors.surface,
                        ),
                        child: const Text('Hapus'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busyOfferId = offer.id);
    try {
      await state.deleteOffer(offer.id);
      _showSnackBar(
        'Penawaran "${offer.title}" dihapus dan makanan kembali ke inventori.',
      );
    } on ApiException catch (err) {
      _showSnackBar(err.message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _busyOfferId = null);
      }
    }
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _radiusKm = null;
      _selectedCategory = null;
      _segment = _BoardSegment.all;
      _currentPage = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final hasDefaultLocation = appState.defaultLocation != null;
    final effectiveSort = hasDefaultLocation ? _sortBy : 'newest';
    final effectiveRadius = hasDefaultLocation ? _radiusKm : null;

    final page = appState.getBoardOffers(
      query: _searchQuery,
      category: _selectedCategory,
      mineOnly: _segment == _BoardSegment.mine,
      radiusKm: effectiveRadius,
      sortBy: effectiveSort,
      page: _currentPage,
    );

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.teal,
          onRefresh: () => appState.refreshPosts(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.lg,
              AppSpacing.xl,
              AppSpacing.xxxl,
            ),
            children: <Widget>[
              SectionHeader(
                title: 'Papan Berbagi',
                subtitle: 'Yang berlebih di kosmu, mungkin dibutuhkan di sebelah.',
                titleFontSize: 26,
                trailing: FilledButton.icon(
                  onPressed: _openCreateOffer,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 8,
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('+ Tawarkan'),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: _searchController,
                onChanged: (value) => setState(() {
                  _searchQuery = value;
                  _currentPage = 1;
                }),
                style: AppTheme.bodyStyle(
                  fontSize: 14.5,
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'Cari makanan atau area...',
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppColors.teal,
                    size: 20,
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: 'Hapus pencarian',
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: AppColors.textSecondary,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _searchQuery = '';
                              _currentPage = 1;
                            });
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    _ControlPill(
                      icon: Icons.radar_rounded,
                      label: 'Radius: ${_radiusLabel(effectiveRadius)}',
                      disabled: !hasDefaultLocation,
                      onTap: hasDefaultLocation ? _showRadiusSheet : null,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _ControlPill(
                      icon: Icons.sort_rounded,
                      label: 'Urut: ${_sortLabel(page.effectiveSortBy)}',
                      disabled: false,
                      onTap: () => _showSortSheet(
                        hasDefaultLocation: hasDefaultLocation,
                      ),
                    ),
                  ],
                ),
              ),
              if (!hasDefaultLocation) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                InkWell(
                  onTap: _openLocations,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.tealTint,
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusPill),
                      border: Border.all(
                        color: AppColors.teal.withValues(alpha: 0.28),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.location_searching_rounded,
                          size: 16,
                          color: AppColors.teal,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Atur lokasi bawaan untuk filter radius & jarak terdekat',
                            style: AppTheme.bodyStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.tealDark,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AppColors.teal,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    _CategoryFilterChip(
                      label: 'Semua',
                      selected: _selectedCategory == null,
                      onTap: () => setState(() {
                        _selectedCategory = null;
                        _currentPage = 1;
                      }),
                    ),
                    ...FoodCategory.values.map((category) {
                      return Padding(
                        padding: const EdgeInsets.only(left: AppSpacing.sm),
                        child: _CategoryFilterChip(
                          label: category.label,
                          icon: category.icon,
                          selected: _selectedCategory == category,
                          onTap: () => setState(() {
                            _selectedCategory =
                                _selectedCategory == category ? null : category;
                            _currentPage = 1;
                          }),
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _SegmentedBoardTabs(
                allCount: page.allCount,
                selectedSegment: _segment,
                onChanged: (next) => setState(() {
                  _segment = next;
                  _currentPage = 1;
                }),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (page.offers.isEmpty)
                EditorialCard(
                  child: Column(
                    children: <Widget>[
                      const Icon(
                        Icons.volunteer_activism_outlined,
                        size: 38,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        _segment == _BoardSegment.mine
                            ? 'Belum ada penawaran aktif darimu'
                            : 'Belum ada penawaran yang cocok',
                        textAlign: TextAlign.center,
                        style: AppTheme.editorialStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        _segment == _BoardSegment.mine
                            ? 'Bagikan makanan yang masih layak di kulkasmu agar tidak terbuang.'
                            : 'Coba ubah kata kunci, kategori, atau perluas radius pencarian.',
                        textAlign: TextAlign.center,
                        style: AppTheme.bodyStyle(
                          fontSize: 13.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        alignment: WrapAlignment.center,
                        children: <Widget>[
                          if (_segment == _BoardSegment.mine)
                            FilledButton.icon(
                              onPressed: _openCreateOffer,
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('Tawarkan Makanan'),
                            )
                          else
                            OutlinedButton(
                              onPressed: _resetFilters,
                              child: const Text('Reset Filter'),
                            ),
                        ],
                      ),
                    ],
                  ),
                )
              else ...<Widget>[
                ...page.offers.map(
                  (offer) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                    child: _OfferCard(
                      offer: offer,
                      isBusy: _busyOfferId == offer.id,
                      onTap: () => _openOfferDetail(offer),
                      onDetailTap: () => _openOfferDetail(offer),
                      onCompleteTap: () => _completeOffer(appState, offer),
                      onEditTap: () => _openEditOffer(offer),
                      onDeleteTap: () => _confirmDeleteOffer(appState, offer),
                    ),
                  ),
                ),
                if (page.hasMore)
                  Center(
                    child: OutlinedButton.icon(
                      onPressed: () => setState(() => _currentPage += 1),
                      icon: const Icon(Icons.expand_more_rounded, size: 18),
                      label: const Text('Lihat lebih banyak penawaran'),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ControlPill extends StatelessWidget {
  const _ControlPill({
    required this.icon,
    required this.label,
    required this.disabled,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool disabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: disabled ? AppColors.divider.withValues(alpha: 0.6) : AppColors.surface,
      borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            border: Border.all(
              color: disabled ? AppColors.divider : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                icon,
                size: 16,
                color: disabled ? AppColors.textSecondary : AppColors.teal,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTheme.bodyStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: disabled
                      ? AppColors.textSecondary
                      : AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryFilterChip extends StatelessWidget {
  const _CategoryFilterChip({
    required this.label,
    this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.teal : AppColors.surface,
      borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            border: Border.all(
              color: selected ? AppColors.teal : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(
                  icon,
                  size: 15,
                  color: selected ? AppColors.surface : AppColors.textSecondary,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: AppTheme.bodyStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? AppColors.surface : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SegmentedBoardTabs extends StatelessWidget {
  const _SegmentedBoardTabs({
    required this.allCount,
    required this.selectedSegment,
    required this.onChanged,
  });

  final int allCount;
  final _BoardSegment selectedSegment;
  final ValueChanged<_BoardSegment> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.olive.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _SegmentButton(
              label: 'Semua Penawaran ($allCount)',
              selected: selectedSegment == _BoardSegment.all,
              onTap: () => onChanged(_BoardSegment.all),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _SegmentButton(
              label: 'Penawaran Saya',
              selected: selectedSegment == _BoardSegment.mine,
              onTap: () => onChanged(_BoardSegment.mine),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.surface : Colors.transparent,
      borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      elevation: selected ? 1 : 0,
      shadowColor: AppColors.shadow,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 10,
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTheme.bodyStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppColors.tealDeep : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({
    required this.offer,
    required this.isBusy,
    required this.onTap,
    required this.onDetailTap,
    required this.onCompleteTap,
    required this.onEditTap,
    required this.onDeleteTap,
  });

  final FoodOffer offer;
  final bool isBusy;
  final VoidCallback onTap;
  final VoidCallback onDetailTap;
  final VoidCallback onCompleteTap;
  final VoidCallback onEditTap;
  final VoidCallback onDeleteTap;

  @override
  Widget build(BuildContext context) {
    final locationText = offer.distanceKm != null
        ? '${offer.areaLabel} · ${offer.distanceLabel}'
        : offer.areaLabel;

    return EditorialCard(
      highlighted: offer.isMine,
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          FoodArtwork(
            category: offer.category,
            photoUrl: offer.normalizedPhotoUrl,
            height: 124,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppSpacing.radiusLg - 1),
            ),
            badgeText: offer.deadlineLabel,
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    if (offer.isMine)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.lime,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusPill),
                        ),
                        child: Text(
                          'Penawaran Saya',
                          style: AppTheme.bodyStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.tealDeep,
                          ),
                        ),
                      ),
                    StatusBadge(
                      label: offer.category.label,
                      variant: StatusBadgeVariant.neutral,
                      icon: offer.category.icon,
                      compact: true,
                    ),
                    StatusBadge(
                      label: offer.deadlineLabel,
                      variant: offer.daysUntilExpiration <= 1
                          ? StatusBadgeVariant.danger
                          : offer.daysUntilExpiration <= 3
                              ? StatusBadgeVariant.warning
                              : StatusBadgeVariant.safe,
                      icon: Icons.schedule_rounded,
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  offer.title,
                  style: AppTheme.editorialStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  offer.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.place_outlined,
                      size: 16,
                      color: AppColors.teal,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        locationText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.bodyStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                const Divider(color: AppColors.divider),
                const SizedBox(height: AppSpacing.md),
                if (offer.isMine)
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: <Widget>[
                      _ActionPill(
                        label: 'Tandai Sudah Diambil',
                        icon: Icons.check_circle_outline_rounded,
                        backgroundColor: AppColors.teal,
                        foregroundColor: AppColors.surface,
                        onTap: isBusy ? null : onCompleteTap,
                      ),
                      _ActionPill(
                        label: 'Edit',
                        icon: Icons.edit_outlined,
                        backgroundColor: AppColors.surface,
                        foregroundColor: AppColors.tealDeep,
                        borderColor: AppColors.border,
                        onTap: isBusy ? null : onEditTap,
                      ),
                      _ActionPill(
                        label: 'Hapus',
                        icon: Icons.delete_outline_rounded,
                        backgroundColor: AppColors.dangerBg,
                        foregroundColor: AppColors.dangerFg,
                        onTap: isBusy ? null : onDeleteTap,
                      ),
                    ],
                  )
                else
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Ketuk untuk detail & kontak donor',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.bodyStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      _ActionPill(
                        label: 'Lihat Detail',
                        icon: Icons.volunteer_activism_outlined,
                        backgroundColor: AppColors.teal,
                        foregroundColor: AppColors.surface,
                        onTap: onDetailTap,
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
    this.borderColor,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            border: borderColor != null ? Border.all(color: borderColor!) : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 15, color: foregroundColor),
              const SizedBox(width: 5),
              Text(
                label,
                style: AppTheme.bodyStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: foregroundColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
