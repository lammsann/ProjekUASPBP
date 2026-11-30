import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_routes.dart';
import '../../models/food_item.dart';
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
import 'tambah_makanan_screen.dart';

enum _InventoryFilter {
  all('Semua', null),
  stored('Tersimpan', FoodStatus.stored),
  offered('Ditawarkan', FoodStatus.offered),
  consumed('Sudah habis', FoodStatus.consumed);

  const _InventoryFilter(this.label, this.status);

  final String label;
  final FoodStatus? status;
}

enum _InventorySort {
  expiryAsc('Kedaluwarsa terdekat'),
  expiryDesc('Kedaluwarsa terjauh'),
  nameAsc('Nama A–Z'),
  newest('Terbaru');

  const _InventorySort(this.label);

  final String label;
}

/// Opens the food detail modal bottom sheet matching `FoodItem/views.py` transitions.
Future<void> showFoodDetailSheet(
  BuildContext context,
  FoodItem item,
  TitikRouteCallbacks callbacks,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => _FoodDetailSheet(
      initialItem: item,
      callbacks: callbacks,
    ),
  );
}

/// Screen 5: Personal refrigerator/pantry inventory aligned with `FoodItem/views.py`.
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
  _InventoryFilter _selectedFilter = _InventoryFilter.all;
  _InventorySort _selectedSort = _InventorySort.expiryAsc;
  String? _busyFoodId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<FoodItem> _filterAndSortFoods(List<FoodItem> source) {
    final normalizedQuery = _query.trim().toLowerCase();
    final filtered = source.where((item) {
      final filterStatus = _selectedFilter.status;
      if (filterStatus != null && item.status != filterStatus) {
        return false;
      }
      if (normalizedQuery.isEmpty) return true;
      return item.name.toLowerCase().contains(normalizedQuery) ||
          item.category.label.toLowerCase().contains(normalizedQuery) ||
          item.notes.toLowerCase().contains(normalizedQuery);
    }).toList();

    filtered.sort((a, b) {
      return switch (_selectedSort) {
        _InventorySort.expiryAsc => _compareByExpiry(a, b, ascending: true),
        _InventorySort.expiryDesc => _compareByExpiry(a, b, ascending: false),
        _InventorySort.nameAsc =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        _InventorySort.newest => _compareNewest(a, b),
      };
    });

    return filtered;
  }

  int _compareByExpiry(FoodItem a, FoodItem b, {required bool ascending}) {
    final cmp = ascending
        ? a.expiresAt.compareTo(b.expiresAt)
        : b.expiresAt.compareTo(a.expiresAt);
    if (cmp != 0) return cmp;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  int _compareNewest(FoodItem a, FoodItem b) {
    final cmp = b.createdAt.compareTo(a.createdAt);
    if (cmp != 0) return cmp;
    return b.id.compareTo(a.id);
  }

  void _openFoodDetail(FoodItem item) {
    if (widget.callbacks.onOpenFoodDetail != null) {
      widget.callbacks.onOpenFoodDetail!(item);
      return;
    }
    showFoodDetailSheet(context, item, widget.callbacks);
  }

  void _openEditFood(FoodItem item) {
    if (widget.callbacks.onEditFood != null) {
      widget.callbacks.onEditFood!(item);
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => TambahMakananScreen(initialItem: item),
      ),
    );
  }

  Future<void> _handleRefresh(AppState state) async {
    try {
      await state.refreshFoods();
    } on ApiException catch (err) {
      _showSnack(err.message);
    } catch (_) {
      _showSnack('Gagal memperbarui daftar makanan.');
    }
  }

  Future<void> _handleToggleConsumed(AppState state, FoodItem item) async {
    if (_busyFoodId != null) return;
    final previousStatus = item.status;
    final targetStatus = previousStatus == FoodStatus.consumed
        ? FoodStatus.stored
        : FoodStatus.consumed;

    if (previousStatus == FoodStatus.offered &&
        targetStatus == FoodStatus.consumed) {
      final confirmed = await _confirmStatusChange(
        title: 'Tandai sudah habis?',
        message:
            'Makanan "${item.name}" sedang ditawarkan di Papan Berbagi. Penawaran aktifnya akan ditutup otomatis.',
        confirmLabel: 'Tandai habis',
      );
      if (!confirmed || !mounted) return;
    }

    setState(() => _busyFoodId = item.id);
    try {
      await state.changeFoodStatus(item.id, targetStatus);
      if (!mounted) return;
      final message = targetStatus == FoodStatus.consumed
          ? '${item.name} ditandai sudah habis.'
          : '${item.name} disimpan kembali.';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            action: previousStatus == FoodStatus.stored &&
                    targetStatus == FoodStatus.consumed
                ? SnackBarAction(
                    label: 'Urungkan',
                    onPressed: () {
                      state
                          .changeFoodStatus(item.id, FoodStatus.stored)
                          .catchError((_) => item);
                    },
                  )
                : null,
          ),
        );
    } on ApiException catch (err) {
      _showSnack(err.message);
    } catch (_) {
      _showSnack('Gagal memperbarui status makanan.');
    } finally {
      if (mounted) {
        setState(() => _busyFoodId = null);
      }
    }
  }

  Future<bool> _confirmStatusChange({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          title,
          style: AppTheme.editorialStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Text(
          message,
          style: AppTheme.bodyStyle(
            fontSize: 14,
            color: AppColors.textSecondary,
            height: 1.45,
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result ?? false;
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
    final allFoods = state.foods;
    final visibleFoods = _filterAndSortFoods(allFoods);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.teal,
          onRefresh: () => _handleRefresh(state),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: AppSpacing.pagePadding.copyWith(bottom: AppSpacing.xxxl),
            children: <Widget>[
              SectionHeader(
                title: 'Makananku',
                subtitle:
                    'Pantau inventori pribadi dan kelola makanan sebelum kedaluwarsa.',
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
                  hintText: 'Cari makanan...',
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
              DropdownButtonFormField<_InventorySort>(
                initialValue: _selectedSort,
                isExpanded: true,
                decoration: InputDecoration(
                  prefixIcon: const Icon(
                    Icons.sort_rounded,
                    color: AppColors.teal,
                    size: 20,
                  ),
                  labelText: 'Urutkan',
                  labelStyle: AppTheme.bodyStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 12,
                  ),
                ),
                style: AppTheme.bodyStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
                dropdownColor: AppColors.surface,
                items: _InventorySort.values
                    .map(
                      (sort) => DropdownMenuItem<_InventorySort>(
                        value: sort,
                        child: Text(
                          sort.label,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _selectedSort = value);
                },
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
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w500,
                      color:
                          isSelected ? AppColors.teal : AppColors.textPrimary,
                    ),
                    selectedColor: AppColors.tealTint,
                    backgroundColor: AppColors.surface,
                    side: BorderSide(
                      color: isSelected ? AppColors.teal : AppColors.border,
                    ),
                    onSelected: (_) =>
                        setState(() => _selectedFilter = filter),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (visibleFoods.isEmpty)
                _InventoryEmptyState(
                  hasActiveFilter: _query.trim().isNotEmpty ||
                      _selectedFilter != _InventoryFilter.all,
                  onResetFilters: () {
                    _searchController.clear();
                    setState(() {
                      _query = '';
                      _selectedFilter = _InventoryFilter.all;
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
                      isBusy: _busyFoodId == item.id,
                      onTap: () => _openFoodDetail(item),
                      onToggleConsumed: () =>
                          _handleToggleConsumed(state, item),
                      onShare: item.status == FoodStatus.stored &&
                              !item.isExpired &&
                              widget.callbacks.onShareFood != null
                          ? () => widget.callbacks.onShareFood!(item)
                          : null,
                      onEdit: () => _openEditFood(item),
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

class _FoodInventoryCard extends StatelessWidget {
  const _FoodInventoryCard({
    required this.item,
    required this.isBusy,
    required this.onTap,
    required this.onToggleConsumed,
    required this.onEdit,
    this.onShare,
  });

  final FoodItem item;
  final bool isBusy;
  final VoidCallback onTap;
  final VoidCallback onToggleConsumed;
  final VoidCallback? onShare;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final isConsumed = item.status == FoodStatus.consumed;

    return EditorialCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width: 140,
                      height: 140,
                      child: FoodArtwork(
                        category: item.category,
                        photoUrl: item.normalizedPhotoUrl,
                        height: 140,
                      ),
                    ),
                  ),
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
                    const SizedBox(height: 3),
                    Text(
                      '${item.category.label} · dibeli ${item.purchasedLabel}',
                      style: AppTheme.bodyStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Kedaluwarsa: ${item.expiresLabel}',
                      style: AppTheme.bodyStyle(
                        fontSize: 12,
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
              StatusBadge.fromFoodStatus(item.status),
              StatusBadge.fromFoodItem(item),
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
                onPressed: isBusy ? null : onToggleConsumed,
                icon: isBusy
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        isConsumed
                            ? Icons.restore_rounded
                            : Icons.check_rounded,
                        size: 16,
                      ),
                label: Text(isConsumed ? 'Simpan Kembali' : 'Konsumsi'),
                style: FilledButton.styleFrom(
                  backgroundColor:
                      isConsumed ? AppColors.olive : AppColors.tealTint,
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
              if (onShare != null)
                OutlinedButton.icon(
                  onPressed: isBusy ? null : onShare,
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
                onPressed: onTap,
                icon: const Icon(Icons.visibility_outlined, size: 16),
                label: const Text('Detail'),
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

class _FoodDetailSheet extends StatefulWidget {
  const _FoodDetailSheet({
    required this.initialItem,
    required this.callbacks,
  });

  final FoodItem initialItem;
  final TitikRouteCallbacks callbacks;

  @override
  State<_FoodDetailSheet> createState() => _FoodDetailSheetState();
}

class _FoodDetailSheetState extends State<_FoodDetailSheet> {
  bool _isMutating = false;
  String? _errorMessage;

  String _expirationStateLabel(FoodItem item) {
    return switch (item.expirationState) {
      ExpirationState.consumed => 'Sudah habis (CONSUMED)',
      ExpirationState.expired =>
        'Lewat ${item.daysUntilExpiration.abs()} hari (EXPIRED)',
      ExpirationState.expiresToday =>
        'Kedaluwarsa hari ini (EXPIRES_TODAY)',
      ExpirationState.fresh =>
        '${item.daysUntilExpiration} hari lagi (FRESH)',
    };
  }

  Future<void> _openPhotoDialog(String photoUrl) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          'Foto Makanan',
          style: AppTheme.editorialStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (FoodArtwork.enableNetworkImages)
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  child: SizedBox(
                    width: double.infinity,
                    height: 200,
                    child: Image.network(
                      photoUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: AppColors.canvas,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Text(
                          'Pratinjau gambar tidak dapat dimuat.',
                          textAlign: TextAlign.center,
                          style: AppTheme.bodyStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (FoodArtwork.enableNetworkImages)
                const SizedBox(height: AppSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.canvas,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  border: Border.all(color: AppColors.border),
                ),
                child: SelectableText(
                  photoUrl,
                  style: AppTheme.bodyStyle(
                    fontSize: 12,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: photoUrl));
              if (!dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              if (!mounted) return;
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  const SnackBar(content: Text('URL foto disalin.')),
                );
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Salin URL'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Future<void> _changeStatus(
    AppState state,
    FoodItem item,
    FoodStatus targetStatus,
  ) async {
    if (_isMutating) return;

    if (item.status == FoodStatus.offered &&
        targetStatus == FoodStatus.stored) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(
            'Simpan kembali makanan?',
            style: AppTheme.editorialStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          content: Text(
            'Makanan ini sedang ditawarkan di Papan Berbagi. Menyimpan kembali akan menonaktifkan penawaran aktif tersebut.',
            style: AppTheme.bodyStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Simpan Kembali'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() {
      _isMutating = true;
      _errorMessage = null;
    });
    try {
      await state.changeFoodStatus(item.id, targetStatus);
      if (!mounted) return;
      final label = targetStatus == FoodStatus.consumed
          ? '${item.name} ditandai sudah habis.'
          : '${item.name} disimpan kembali.';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(label)));
    } on ApiException catch (err) {
      if (mounted) {
        setState(() => _errorMessage = err.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = 'Gagal mengubah status makanan.');
      }
    } finally {
      if (mounted) {
        setState(() => _isMutating = false);
      }
    }
  }

  Future<void> _deleteFood(AppState state, FoodItem item) async {
    if (_isMutating) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          'Hapus Makanan?',
          style: AppTheme.editorialStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Text(
          'Makanan "${item.name}" akan dihapus permanen. Semua penawaran berbagi (SharedPost) yang terkait dengan makanan ini juga akan ikut terhapus.',
          style: AppTheme.bodyStyle(
            fontSize: 14,
            color: AppColors.textSecondary,
            height: 1.45,
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.dangerFg,
              foregroundColor: AppColors.surface,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _isMutating = true;
      _errorMessage = null;
    });
    try {
      await state.deleteFood(item.id);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('${item.name} telah dihapus.')),
        );
    } on ApiException catch (err) {
      if (mounted) {
        setState(() {
          _errorMessage = err.message;
          _isMutating = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Gagal menghapus makanan.';
          _isMutating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final current = state.getFoodById(widget.initialItem.id) ?? widget.initialItem;
    final photoUrl = current.normalizedPhotoUrl;
    final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.88;

    return Container(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const SizedBox(height: AppSpacing.sm),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.md,
                AppSpacing.xl,
                AppSpacing.xxl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  FoodArtwork(
                    category: current.category,
                    photoUrl: photoUrl,
                    height: 176,
                    badgeText: current.statusLabel,
                  ),
                  if (photoUrl != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.sm),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        onPressed: () => _openPhotoDialog(photoUrl),
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: const Text('Buka foto'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: 6,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    current.name,
                    style: AppTheme.editorialStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: <Widget>[
                      StatusBadge.fromFoodStatus(current.status),
                      StatusBadge.fromFoodItem(current),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.canvas,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: <Widget>[
                        _DetailInfoRow(
                          label: 'Kategori',
                          value: current.category.label,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _DetailInfoRow(
                          label: 'Tanggal beli',
                          value: current.purchasedLabel,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _DetailInfoRow(
                          label: 'Kedaluwarsa',
                          value:
                              '${current.expiresLabel}${current.isEstimated ? ' (perkiraan)' : ''}',
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _DetailInfoRow(
                          label: 'Status sisa waktu',
                          value: _expirationStateLabel(current),
                        ),
                      ],
                    ),
                  ),
                  if (current.notes.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Catatan kondisi',
                      style: AppTheme.bodyStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      current.notes,
                      style: AppTheme.bodyStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ],
                  if (current.status == FoodStatus.offered) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    const InfoCallout(
                      title: 'Sedang Ditawarkan',
                      body:
                          'Makanan ini memiliki penawaran aktif di Papan Berbagi. Menyimpan kembali atau menandai habis akan menonaktifkan penawaran tersebut.',
                      icon: Icons.volunteer_activism_outlined,
                      tone: InfoCalloutTone.warning,
                    ),
                  ],
                  if (_errorMessage != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.dangerBg,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusMd),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: AppTheme.bodyStyle(
                          fontSize: 13,
                          color: AppColors.dangerFg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  if (current.status == FoodStatus.stored &&
                      !current.isExpired) ...<Widget>[
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _isMutating
                            ? null
                            : () {
                                Navigator.of(context).pop();
                                widget.callbacks.onShareFood?.call(current);
                              },
                        icon: const Icon(Icons.ios_share_rounded, size: 18),
                        label: const Text('Bagikan ke Papan'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  if (current.status == FoodStatus.stored ||
                      current.status == FoodStatus.offered) ...<Widget>[
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _isMutating
                            ? null
                            : () => _changeStatus(
                                state, current, FoodStatus.consumed),
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text('Tandai Sudah Habis'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  if (current.status == FoodStatus.consumed ||
                      current.status == FoodStatus.offered) ...<Widget>[
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _isMutating
                            ? null
                            : () => _changeStatus(
                                state, current, FoodStatus.stored),
                        icon: const Icon(Icons.restore_rounded, size: 18),
                        label: const Text('Simpan Kembali'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isMutating
                              ? null
                              : () {
                                  Navigator.of(context).pop();
                                  if (widget.callbacks.onEditFood != null) {
                                    widget.callbacks.onEditFood!(current);
                                  } else {
                                    Navigator.of(context).push<void>(
                                      MaterialPageRoute<void>(
                                        builder: (_) => TambahMakananScreen(
                                          initialItem: current,
                                        ),
                                      ),
                                    );
                                  }
                                },
                          icon: const Icon(Icons.edit_outlined, size: 17),
                          label: const Text(
                            'Edit Makanan',
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isMutating
                              ? null
                              : () => _deleteFood(state, current),
                          icon: const Icon(Icons.delete_outline_rounded,
                              size: 17),
                          label: const Text(
                            'Hapus Makanan',
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.dangerFg,
                            side: const BorderSide(color: AppColors.dangerFg),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailInfoRow extends StatelessWidget {
  const _DetailInfoRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: AppTheme.bodyStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            value,
            style: AppTheme.bodyStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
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
