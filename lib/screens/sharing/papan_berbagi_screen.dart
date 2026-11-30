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
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';
import 'buat_penawaran_screen.dart';

enum _OfferSortMode {
  nearest('Terdekat'),
  soonestDeadline('Batas waktu terdekat');

  const _OfferSortMode(this.label);

  final String label;
}

enum _BoardSegment {
  all,
  mine,
}

/// Community food-sharing board with search, radius/sort filters, and owner actions.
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
  int _radiusMeters = 2000;
  _OfferSortMode _sortMode = _OfferSortMode.nearest;
  FoodCategory? _selectedCategory;
  _BoardSegment _segment = _BoardSegment.all;

  static const List<int> _radiusOptions = <int>[500, 1000, 2000, 5000];
  static const List<FoodCategory> _filterCategories = <FoodCategory>[
    FoodCategory.roti,
    FoodCategory.sayuran,
    FoodCategory.minuman,
    FoodCategory.buah,
    FoodCategory.nasi,
    FoodCategory.lauk,
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _formatRadiusLabel(int meters) {
    if (meters < 1000) return '$meters m';
    final km = meters ~/ 1000;
    return '$km km';
  }

  int _deadlineRankMinutes(String label) {
    final lower = label.toLowerCase();
    final jamMatch = RegExp(r'(\d+)\s*jam').firstMatch(lower);
    if (jamMatch != null) {
      return (int.tryParse(jamMatch.group(1)!) ?? 4) * 60;
    }
    if (lower.contains('hari ini') || lower.contains('sampai 19') || lower.contains('.')) {
      return 8 * 60;
    }
    if (lower.contains('besok')) {
      return 24 * 60;
    }
    final hariMatch = RegExp(r'(\d+)\s*hari').firstMatch(lower);
    if (hariMatch != null) {
      return (int.tryParse(hariMatch.group(1)!) ?? 2) * 24 * 60;
    }
    return 48 * 60;
  }

  List<FoodOffer> _applyFilters(
    List<FoodOffer> source, {
    required bool onlyMine,
  }) {
    final query = _searchQuery.trim().toLowerCase();
    final filtered = source.where((offer) {
      if (onlyMine && !offer.isMine) return false;
      if (!offer.isMine && offer.distanceMeters > _radiusMeters) return false;
      if (_selectedCategory != null && offer.category != _selectedCategory) {
        return false;
      }
      if (query.isNotEmpty) {
        final haystack =
            '${offer.title} ${offer.description} ${offer.areaLabel} ${offer.category.label}'
                .toLowerCase();
        if (!haystack.contains(query)) return false;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      if (_sortMode == _OfferSortMode.nearest) {
        return a.distanceMeters.compareTo(b.distanceMeters);
      }
      final rankCmp = _deadlineRankMinutes(a.deadlineLabel)
          .compareTo(_deadlineRankMinutes(b.deadlineLabel));
      if (rankCmp != 0) return rankCmp;
      return a.distanceMeters.compareTo(b.distanceMeters);
    });

    return filtered;
  }

  void _openCreateOffer() {
    if (widget.callbacks.onOpenCreateOffer != null) {
      widget.callbacks.onOpenCreateOffer!();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const BuatPenawaranScreen(),
      ),
    );
  }

  void _openEditOffer(FoodOffer offer) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BuatPenawaranScreen(initialOffer: offer),
      ),
    );
  }

  Future<void> _showRadiusSheet() async {
    final selected = await showModalBottomSheet<int>(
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
                  'Tampilkan penawaran makanan di sekitar area Anda.',
                  style: AppTheme.bodyStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                ..._radiusOptions.map((meters) {
                  final isSelected = meters == _radiusMeters;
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
                      _formatRadiusLabel(meters),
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
                    onTap: () => Navigator.of(sheetContext).pop(meters),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );

    if (selected != null && mounted) {
      setState(() => _radiusMeters = selected);
    }
  }

  Future<void> _showSortSheet() async {
    final selected = await showModalBottomSheet<_OfferSortMode>(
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
                ..._OfferSortMode.values.map((mode) {
                  final isSelected = mode == _sortMode;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    tileColor: isSelected ? AppColors.tealTint : null,
                    leading: Icon(
                      mode == _OfferSortMode.nearest
                          ? Icons.near_me_outlined
                          : Icons.schedule_rounded,
                      color:
                          isSelected ? AppColors.teal : AppColors.textSecondary,
                    ),
                    title: Text(
                      mode.label,
                      style: AppTheme.bodyStyle(
                        fontSize: 15,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                    trailing: isSelected
                        ? const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.teal,
                          )
                        : null,
                    onTap: () => Navigator.of(sheetContext).pop(mode),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );

    if (selected != null && mounted) {
      setState(() => _sortMode = selected);
    }
  }

  Future<void> _showClaimSheet(FoodOffer offer) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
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
                  offer.isClaimed
                      ? 'Detail klaim penawaran'
                      : 'Klaim makanan ini?',
                  style: AppTheme.editorialStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  offer.title,
                  style: AppTheme.bodyStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.tealDeep,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${offer.areaLabel} · ${offer.distanceLabel} · ${offer.deadlineLabel}',
                  style: AppTheme.bodyStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.olive,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Cara pengambilan',
                        style: AppTheme.bodyStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.oliveDark,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        offer.pickupInstruction,
                        style: AppTheme.bodyStyle(
                          fontSize: 13,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        '${offer.ownerName} · ${offer.ownerContact}',
                        style: AppTheme.bodyStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.teal,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(sheetContext).pop(false),
                        child: const Text('Tutup'),
                      ),
                    ),
                    if (!offer.isClaimed) ...<Widget>[
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.of(sheetContext).pop(true),
                          child: const Text('Konfirmasi klaim'),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (confirmed == true && mounted) {
      AppStateScope.read(context).claimOffer(offer.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Penawaran "${offer.title}" diklaim. Silakan hubungi ${offer.ownerName}.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmDeleteOffer(FoodOffer offer) async {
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
                  'Penawaran "${offer.title}" akan dihapus dari papan berbagi dan peta komunitas.',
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

    if (confirmed == true && mounted) {
      AppStateScope.read(context).deleteOffer(offer.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Penawaran "${offer.title}" dihapus.'),
        ),
      );
    }
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _radiusMeters = 5000;
      _selectedCategory = null;
      _sortMode = _OfferSortMode.nearest;
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final allFiltered = _applyFilters(appState.offers, onlyMine: false);
    final myFiltered = _applyFilters(appState.offers, onlyMine: true);
    final displayedOffers =
        _segment == _BoardSegment.all ? allFiltered : myFiltered;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: <Widget>[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.lg,
                AppSpacing.xl,
                AppSpacing.md,
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SectionHeader(
                      title: 'Papan Berbagi',
                      subtitle:
                          'Yang berlebih di kosmu, mungkin dibutuhkan di sebelah.',
                      titleFontSize: 26,
                      trailing: _CreateOfferPillButton(
                        onTap: _openCreateOffer,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    TextField(
                      controller: _searchController,
                      onChanged: (value) =>
                          setState(() => _searchQuery = value),
                      style: AppTheme.bodyStyle(
                        fontSize: 14,
                        color: AppColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Cari makanan atau lokasi...',
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: AppColors.textSecondary,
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
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                          vertical: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: <Widget>[
                        _ControlPill(
                          icon: Icons.radar_rounded,
                          label: 'Radius ${_formatRadiusLabel(_radiusMeters)}',
                          onTap: _showRadiusSheet,
                        ),
                        _ControlPill(
                          icon: Icons.swap_vert_rounded,
                          label: _sortMode.label,
                          onTap: _showSortSheet,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 40,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                  scrollDirection: Axis.horizontal,
                  itemCount: _filterCategories.length + 1,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return _CategoryFilterChip(
                        label: 'Semua',
                        selected: _selectedCategory == null,
                        onTap: () => setState(() => _selectedCategory = null),
                      );
                    }
                    final category = _filterCategories[index - 1];
                    return _CategoryFilterChip(
                      label: category.label,
                      icon: category.icon,
                      selected: _selectedCategory == category,
                      onTap: () => setState(() {
                        _selectedCategory =
                            _selectedCategory == category ? null : category;
                      }),
                    );
                  },
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.lg,
                AppSpacing.xl,
                AppSpacing.md,
              ),
              sliver: SliverToBoxAdapter(
                child: _SegmentedBoardTabs(
                  allCount: allFiltered.length,
                  selectedSegment: _segment,
                  onChanged: (next) => setState(() => _segment = next),
                ),
              ),
            ),
            if (displayedOffers.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.sm,
                  AppSpacing.xl,
                  AppSpacing.xxxl,
                ),
                sliver: SliverToBoxAdapter(
                  child: EditorialCard(
                    child: Column(
                      children: <Widget>[
                        Container(
                          width: 48,
                          height: 48,
                          decoration: const BoxDecoration(
                            color: AppColors.olive,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.volunteer_activism_outlined,
                            color: AppColors.oliveDark,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          _segment == _BoardSegment.mine
                              ? 'Belum ada penawaran Anda'
                              : 'Tidak ada penawaran yang cocok',
                          textAlign: TextAlign.center,
                          style: AppTheme.editorialStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          _segment == _BoardSegment.mine
                              ? 'Bagikan makanan berlebih dari kosmu agar tidak terbuang.'
                              : 'Coba perluas radius atau ubah kata kunci pencarian.',
                          textAlign: TextAlign.center,
                          style: AppTheme.bodyStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        if (_segment == _BoardSegment.mine)
                          FilledButton.icon(
                            onPressed: _openCreateOffer,
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Buat penawaran'),
                          )
                        else
                          OutlinedButton(
                            onPressed: _resetFilters,
                            child: const Text('Atur ulang filter'),
                          ),
                      ],
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  0,
                  AppSpacing.xl,
                  AppSpacing.xxxl,
                ),
                sliver: SliverList.separated(
                  itemCount: displayedOffers.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) {
                    final offer = displayedOffers[index];
                    return _OfferCard(
                      offer: offer,
                      onTap: () => widget.callbacks.onOpenOfferDetail?.call(
                        offer,
                      ),
                      onClaimTap: () => _showClaimSheet(offer),
                      onMarkPickedUpTap: () {
                        AppStateScope.read(context).markOfferPickedUp(offer.id);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Penawaran "${offer.title}" ditandai sudah diambil.',
                            ),
                          ),
                        );
                      },
                      onEditTap: () => _openEditOffer(offer),
                      onDeleteTap: () => _confirmDeleteOffer(offer),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CreateOfferPillButton extends StatelessWidget {
  const _CreateOfferPillButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.teal,
      borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 9,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.add_rounded,
                size: 16,
                color: AppColors.surface,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Tawarkan',
                style: AppTheme.bodyStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.surface,
                ),
              ),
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
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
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
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 16, color: AppColors.teal),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTheme.bodyStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 2),
              const Icon(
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
    required this.onTap,
    required this.onClaimTap,
    required this.onMarkPickedUpTap,
    required this.onEditTap,
    required this.onDeleteTap,
  });

  final FoodOffer offer;
  final VoidCallback onTap;
  final VoidCallback onClaimTap;
  final VoidCallback onMarkPickedUpTap;
  final VoidCallback onEditTap;
  final VoidCallback onDeleteTap;

  @override
  Widget build(BuildContext context) {
    return EditorialCard(
      highlighted: offer.isMine,
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          FoodArtwork(
            category: offer.category,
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
                      label: offer.condition,
                      variant: StatusBadgeVariant.neutral,
                      compact: true,
                    ),
                    if (offer.isPickedUp)
                      const StatusBadge(
                        label: 'Sudah diambil',
                        variant: StatusBadgeVariant.safe,
                        icon: Icons.check_circle_outline_rounded,
                        compact: true,
                      )
                    else if (offer.isClaimed)
                      const StatusBadge(
                        label: 'Sudah diklaim',
                        variant: StatusBadgeVariant.info,
                        icon: Icons.handshake_outlined,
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
                        offer.isMine
                            ? '${offer.areaLabel} · 0 m (lokasi saya)'
                            : '${offer.areaLabel} · ${offer.distanceLabel}',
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
                        label: offer.isPickedUp
                            ? 'Sudah Diambil'
                            : 'Tandai Sudah Diambil',
                        icon: Icons.check_circle_outline_rounded,
                        backgroundColor: offer.isPickedUp
                            ? AppColors.olive
                            : AppColors.teal,
                        foregroundColor: offer.isPickedUp
                            ? AppColors.oliveDark
                            : AppColors.surface,
                        onTap: offer.isPickedUp ? null : onMarkPickedUpTap,
                      ),
                      _ActionPill(
                        label: 'Edit',
                        icon: Icons.edit_outlined,
                        backgroundColor: AppColors.surface,
                        foregroundColor: AppColors.tealDeep,
                        borderColor: AppColors.border,
                        onTap: onEditTap,
                      ),
                      _ActionPill(
                        label: 'Hapus',
                        icon: Icons.delete_outline_rounded,
                        backgroundColor: AppColors.dangerBg,
                        foregroundColor: AppColors.dangerFg,
                        onTap: onDeleteTap,
                      ),
                    ],
                  )
                else
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Ketuk kartu untuk detail pengambilan',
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
                        label: offer.isClaimed ? 'Diklaim' : 'Klaim',
                        icon: offer.isClaimed
                            ? Icons.check_rounded
                            : Icons.volunteer_activism_outlined,
                        backgroundColor: offer.isClaimed
                            ? AppColors.tealTint
                            : AppColors.teal,
                        foregroundColor: offer.isClaimed
                            ? AppColors.teal
                            : AppColors.surface,
                        onTap: onClaimTap,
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
