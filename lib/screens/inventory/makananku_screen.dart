import 'package:flutter/material.dart';

import '../../app_routes.dart';
import '../../models/food_item.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';

enum _InventoryFilter {
  semua('Semua'),
  mendesak('Mendesak'),
  aman('Aman');

  const _InventoryFilter(this.label);
  final String label;
}

/// Screen 5: Personal refrigerator/pantry inventory sorted by nearest expiry.
class MakanankuScreen extends StatefulWidget {
  const MakanankuScreen({
    super.key,
    required this.callbacks,
  });

  final TitikRouteCallbacks callbacks;

  @override
  State<MakanankuScreen> createState() => _MakanankuScreenState();
}

class _MakanankuScreenState extends State<MakanankuScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  _InventoryFilter _selectedFilter = _InventoryFilter.semua;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<FoodItem> _filterAndSortFoods(List<FoodItem> source) {
    final normalizedQuery = _query.trim().toLowerCase();
    final filtered = source.where((item) {
      final matchesFilter = switch (_selectedFilter) {
        _InventoryFilter.semua => true,
        _InventoryFilter.mendesak =>
          item.urgency == ExpiryUrgency.bahaya ||
              item.urgency == ExpiryUrgency.mendesak,
        _InventoryFilter.aman => item.urgency == ExpiryUrgency.aman,
      };
      if (!matchesFilter) return false;
      if (normalizedQuery.isEmpty) return true;
      return item.name.toLowerCase().contains(normalizedQuery) ||
          item.category.label.toLowerCase().contains(normalizedQuery) ||
          item.notes.toLowerCase().contains(normalizedQuery);
    }).toList();

    filtered.sort((a, b) {
      final aDays = a.daysRemaining;
      final bDays = b.daysRemaining;
      if (aDays == null && bDays == null) {
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      }
      if (aDays == null) return 1;
      if (bDays == null) return -1;
      final dayCompare = aDays.compareTo(bDays);
      if (dayCompare != 0) return dayCompare;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    return filtered;
  }

  void _handleConsume(AppState state, FoodItem item) {
    final originalIndex = state.foods.indexWhere((e) => e.id == item.id);
    final removed = state.consumeFood(item.id);
    if (removed == null || !mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${removed.name} ditandai sudah dikonsumsi.'),
          action: SnackBarAction(
            label: 'Urungkan',
            onPressed: () {
              state.restoreFood(
                removed,
                index: originalIndex < 0 ? 0 : originalIndex,
              );
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final allFoods = state.foods;
    final visibleFoods = _filterAndSortFoods(allFoods);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: AppSpacing.pagePadding.copyWith(bottom: AppSpacing.xxxl),
          children: <Widget>[
            SectionHeader(
              title: 'Makananku',
              subtitle:
                  'Pantau inventori pribadi, diurutkan dari perkiraan tanggal terdekat.',
              trailing: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  StatusBadge(
                    label: '${allFoods.length} makanan',
                    variant: StatusBadgeVariant.info,
                  ),
                  if (widget.callbacks.onOpenAddFood != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    TextButton.icon(
                      onPressed: widget.callbacks.onOpenAddFood,
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text('Tambah'),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xs,
                        ),
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              textInputAction: TextInputAction.search,
              style: AppTheme.bodyStyle(
                fontSize: 14,
                color: AppColors.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: 'Cari di kulkasmu...',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppColors.textSecondary,
                ),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        tooltip: 'Hapus pencarian',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppColors.textSecondary,
                          size: 18,
                        ),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: _InventoryFilter.values.map((filter) {
                final isSelected = _selectedFilter == filter;
                return ChoiceChip(
                  label: Text(filter.label),
                  selected: isSelected,
                  showCheckmark: false,
                  labelStyle: AppTheme.bodyStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected ? AppColors.teal : AppColors.textPrimary,
                  ),
                  selectedColor: AppColors.tealTint,
                  backgroundColor: AppColors.surface,
                  side: BorderSide(
                    color: isSelected ? AppColors.teal : AppColors.border,
                  ),
                  onSelected: (_) => setState(() => _selectedFilter = filter),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (visibleFoods.isEmpty)
              _InventoryEmptyState(
                hasActiveFilter:
                    _query.trim().isNotEmpty ||
                    _selectedFilter != _InventoryFilter.semua,
                onResetFilters: () {
                  _searchController.clear();
                  setState(() {
                    _query = '';
                    _selectedFilter = _InventoryFilter.semua;
                  });
                },
                onAddFood: widget.callbacks.onOpenAddFood,
              )
            else
              ...visibleFoods.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: _FoodInventoryCard(
                    item: item,
                    onConsume: () => _handleConsume(state, item),
                    onShare: widget.callbacks.onShareFood != null
                        ? () => widget.callbacks.onShareFood!(item)
                        : null,
                    onEdit: widget.callbacks.onEditFood != null
                        ? () => widget.callbacks.onEditFood!(item)
                        : null,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FoodInventoryCard extends StatelessWidget {
  const _FoodInventoryCard({
    required this.item,
    required this.onConsume,
    this.onShare,
    this.onEdit,
  });

  final FoodItem item;
  final VoidCallback onConsume;
  final VoidCallback? onShare;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    return EditorialCard(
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
                  item.category.icon,
                  size: 22,
                  color: AppColors.oliveDark,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      item.name,
                      style: AppTheme.editorialStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.category.label} · dibeli ${item.purchasedLabel}',
                      style: AppTheme.bodyStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              StatusBadge.fromUrgency(item.urgency, item.statusLabel),
              if (item.isShared)
                const StatusBadge(
                  label: 'Sedang dibagikan',
                  variant: StatusBadgeVariant.owner,
                  icon: Icons.volunteer_activism_outlined,
                ),
              if (item.expiresAt != null)
                Text(
                  'Perkiraan: ${item.expiresLabel}',
                  style: AppTheme.bodyStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
          if (item.notes.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              item.notes,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.bodyStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              FilledButton.icon(
                onPressed: onConsume,
                icon: const Icon(Icons.check_rounded, size: 16),
                label: const Text('Konsumsi'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.tealTint,
                  foregroundColor: AppColors.tealDeep,
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 8,
                  ),
                  textStyle: AppTheme.bodyStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onShare,
                icon: const Icon(Icons.ios_share_rounded, size: 16),
                label: const Text('Bagikan'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.teal,
                  side: const BorderSide(color: AppColors.teal, width: 1),
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 8,
                  ),
                  textStyle: AppTheme.bodyStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Edit'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 8,
                  ),
                  textStyle: AppTheme.bodyStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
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

class _InventoryEmptyState extends StatelessWidget {
  const _InventoryEmptyState({
    required this.hasActiveFilter,
    required this.onResetFilters,
    this.onAddFood,
  });

  final bool hasActiveFilter;
  final VoidCallback onResetFilters;
  final VoidCallback? onAddFood;

  @override
  Widget build(BuildContext context) {
    return EditorialCard(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        children: <Widget>[
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: AppColors.olive,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.kitchen_outlined,
              size: 28,
              color: AppColors.oliveDark,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            hasActiveFilter
                ? 'Tidak ada makanan yang cocok'
                : 'Kulkasmu masih kosong',
            textAlign: TextAlign.center,
            style: AppTheme.editorialStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            hasActiveFilter
                ? 'Coba ubah kata kunci pencarian atau pilih filter lain untuk melihat daftar makananmu.'
                : 'Catat makanan yang baru dibeli supaya lebih mudah dipantau dan tidak terbuang.',
            textAlign: TextAlign.center,
            style: AppTheme.bodyStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (hasActiveFilter)
            OutlinedButton(
              onPressed: onResetFilters,
              child: const Text('Tampilkan semua'),
            )
          else if (onAddFood != null)
            FilledButton.icon(
              onPressed: onAddFood,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Tambah makanan'),
            ),
        ],
      ),
    );
  }
}
