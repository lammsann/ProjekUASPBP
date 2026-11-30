import 'package:flutter/material.dart';

import '../../models/food_item.dart';
import '../../models/food_offer.dart';
import '../../models/saved_location.dart';
import '../../services/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/info_callout.dart';
import '../../widgets/section_header.dart';
import '../../widgets/titik_text_field.dart';
import '../location/lokasi_tersimpan_screen.dart';

/// Form screen for creating or editing a community food-sharing offer.
class BuatPenawaranScreen extends StatefulWidget {
  const BuatPenawaranScreen({
    super.key,
    this.preselectedFoodId,
    this.initialOffer,
    this.onOpenLocations,
  });

  final String? preselectedFoodId;
  final FoodOffer? initialOffer;
  final VoidCallback? onOpenLocations;

  @override
  State<BuatPenawaranScreen> createState() => _BuatPenawaranScreenState();
}

class _BuatPenawaranScreenState extends State<BuatPenawaranScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _descriptionController;

  String? _selectedFoodId;
  String? _selectedLocationId;
  bool _initialized = false;
  bool _isSubmitting = false;

  String? _submitError;
  String? _foodError;
  String? _locationError;
  String? _descriptionError;

  bool get _isEditing => widget.initialOffer != null;

  @override
  void initState() {
    super.initState();
    _descriptionController = TextEditingController(
      text: widget.initialOffer?.description ?? '',
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final state = AppStateScope.read(context);
    final initial = widget.initialOffer;
    if (initial != null) {
      _selectedFoodId = initial.foodItemId;
      if (state.locations.any((l) => l.id == initial.locationId)) {
        _selectedLocationId = initial.locationId;
      } else {
        _selectedLocationId =
            state.defaultLocation?.id ?? state.locations.firstOrNull?.id;
      }
      return;
    }

    final shareable = _eligibleFoods(state);
    if (widget.preselectedFoodId != null &&
        shareable.any((f) => f.id == widget.preselectedFoodId)) {
      _selectedFoodId = widget.preselectedFoodId;
    } else if (shareable.length == 1) {
      _selectedFoodId = shareable.first.id;
    }

    _selectedLocationId =
        state.defaultLocation?.id ?? state.locations.firstOrNull?.id;
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  List<FoodItem> _eligibleFoods(AppState state) {
    final activeFoodIds = state.offers
        .where((o) => o.isActive)
        .map((o) => o.foodItemId)
        .toSet();
    return state.shareableFoods
        .where((item) => !activeFoodIds.contains(item.id))
        .toList(growable: false);
  }

  Future<void> _handleOpenLocations() async {
    if (widget.onOpenLocations != null) {
      widget.onOpenLocations!();
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const LokasiTersimpanScreen(),
      ),
    );
  }

  Future<void> _submit() async {
    setState(() {
      _submitError = null;
      _foodError = null;
      _locationError = null;
      _descriptionError = null;
    });

    if (!(_formKey.currentState?.validate() ?? false)) return;

    final state = AppStateScope.read(context);
    final trimmedDesc = _descriptionController.text.trim();

    if (!_isEditing && (_selectedFoodId == null || _selectedFoodId!.isEmpty)) {
      setState(() => _foodError = 'Pilih makanan yang ingin dibagikan.');
      return;
    }
    if (_selectedLocationId == null || _selectedLocationId!.isEmpty) {
      setState(() => _locationError = 'Pilih lokasi pengambilan terlebih dahulu.');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      if (_isEditing) {
        await state.updateOffer(
          widget.initialOffer!.id,
          locationId: _selectedLocationId!,
          description: trimmedDesc,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'Penawaran "${widget.initialOffer!.title}" berhasil diperbarui.',
              ),
            ),
          );
      } else {
        final created = await state.createOffer(
          foodItemId: _selectedFoodId!,
          locationId: _selectedLocationId!,
          description: trimmedDesc,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'Penawaran "${created.title}" dipublikasikan ke Papan Berbagi.',
              ),
            ),
          );
      }
      Navigator.of(context).pop(true);
    } on ApiException catch (err) {
      if (!mounted) return;
      final fields = err.fieldErrors;
      setState(() {
        _foodError = fields['food_item']?.firstOrNull;
        _locationError = fields['location']?.firstOrNull;
        _descriptionError = fields['description']?.firstOrNull;
        if (err.isRateLimited) {
          final wait = err.retryAfterSeconds;
          _submitError = wait != null
              ? '${err.message} Coba lagi dalam $wait detik.'
              : err.message;
        } else {
          _submitError = err.message;
        }
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(_submitError ?? err.message),
            backgroundColor: AppColors.dangerFg,
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final shareableFoods = _eligibleFoods(state);
    final locations = state.locations;

    final resolvedFoodId = !_isEditing &&
            _selectedFoodId != null &&
            shareableFoods.any((f) => f.id == _selectedFoodId)
        ? _selectedFoodId
        : null;

    final resolvedLocationId = _selectedLocationId != null &&
            locations.any((l) => l.id == _selectedLocationId)
        ? _selectedLocationId
        : (state.defaultLocation?.id ?? locations.firstOrNull?.id);
    if (resolvedLocationId != _selectedLocationId) {
      _selectedLocationId = resolvedLocationId;
    }

    final lockedOffer = widget.initialOffer;
    final canSubmit = !_isSubmitting &&
        locations.isNotEmpty &&
        (_isEditing || shareableFoods.isNotEmpty);
    final trimmedLen = _descriptionController.text.trim().length;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Penawaran' : 'Buat Penawaran'),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.sm,
            AppSpacing.xl,
            AppSpacing.xxxl,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SectionHeader(
                  title: _isEditing ? 'Edit Penawaran' : 'Buat Penawaran',
                  subtitle: _isEditing
                      ? 'Perbarui lokasi pengambilan atau petunjuk untuk penerima.'
                      : 'Pilih makanan dari inventori dan atur titik pengambilannya.',
                  titleFontSize: 24,
                ),
                const SizedBox(height: AppSpacing.lg),

                // 1. Food item selector (or locked card in edit mode)
                EditorialCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Makanan yang dibagikan',
                        style: AppTheme.bodyStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (_isEditing && lockedOffer != null) ...<Widget>[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.canvas,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusMd),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: <Widget>[
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: AppColors.olive,
                                child: Icon(
                                  lockedOffer.category.icon,
                                  size: 18,
                                  color: AppColors.oliveDark,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      lockedOffer.title,
                                      style: AppTheme.bodyStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${lockedOffer.category.label} · ${lockedOffer.deadlineLabel}',
                                      style: AppTheme.bodyStyle(
                                        fontSize: 12.5,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.lock_outline_rounded,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Item makanan tidak dapat diubah saat mengedit penawaran.',
                          style: AppTheme.bodyStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ] else if (shareableFoods.isEmpty) ...<Widget>[
                        const InfoCallout(
                          title: 'Belum ada makanan yang siap dibagikan',
                          body:
                              'Hanya makanan di Makananku yang berstatus Tersimpan (STORED), belum kedaluwarsa, dan belum memiliki penawaran aktif yang dapat dibagikan.',
                          icon: Icons.inventory_2_outlined,
                          tone: InfoCalloutTone.warning,
                        ),
                      ] else ...<Widget>[
                        DropdownButtonFormField<String>(
                          initialValue: resolvedFoodId,
                          isExpanded: true,
                          decoration: InputDecoration(
                            hintText: 'Pilih makanan dari Makananku',
                            errorText: _foodError,
                            prefixIcon: const Icon(
                              Icons.restaurant_outlined,
                              color: AppColors.teal,
                              size: 20,
                            ),
                          ),
                          items: shareableFoods.map((item) {
                            return DropdownMenuItem<String>(
                              value: item.id,
                              child: Text(
                                '${item.name} (${item.category.label} · ${item.statusLabel})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(growable: false),
                          onChanged: (value) {
                            setState(() {
                              _selectedFoodId = value;
                              _foodError = null;
                            });
                          },
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Pilih makanan yang ingin dibagikan.';
                            }
                            return null;
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // 2. Pickup location selector
                EditorialCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: <Widget>[
                            Text(
                              'Lokasi pengambilan',
                              style: AppTheme.bodyStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _handleOpenLocations,
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                ),
                                minimumSize: const Size(0, 32),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              icon: const Icon(
                                Icons.add_location_alt_outlined,
                                size: 16,
                              ),
                              label: const Text('Tambah / Kelola Lokasi'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (locations.isEmpty)
                        InfoCallout(
                          title: 'Belum ada lokasi tersimpan',
                          body:
                              'Tambahkan minimal satu lokasi area (misalnya kos atau titik temu) sebelum membuat penawaran.',
                          icon: Icons.location_off_outlined,
                          tone: InfoCalloutTone.warning,
                          ctaLabel: 'Tambah Lokasi',
                          onCtaPressed: _handleOpenLocations,
                        )
                      else
                        DropdownButtonFormField<String>(
                          initialValue: resolvedLocationId,
                          isExpanded: true,
                          decoration: InputDecoration(
                            hintText: 'Pilih area pengambilan',
                            errorText: _locationError,
                            prefixIcon: const Icon(
                              Icons.place_outlined,
                              color: AppColors.teal,
                              size: 20,
                            ),
                          ),
                          items: locations.map((SavedLocation loc) {
                            final isDefault =
                                loc.id == state.profile.defaultLocationId;
                            return DropdownMenuItem<String>(
                              value: loc.id,
                              child: Text(
                                isDefault
                                    ? '${loc.areaName} (Bawaan)'
                                    : loc.areaName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(growable: false),
                          onChanged: (value) {
                            setState(() {
                              _selectedLocationId = value;
                              _locationError = null;
                            });
                          },
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Pilih lokasi pengambilan.';
                            }
                            return null;
                          },
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // 3. Pickup description (10-1000 chars)
                EditorialCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      TitikTextField(
                        label: 'Petunjuk pengambilan',
                        controller: _descriptionController,
                        hintText:
                            'Contoh: Ambil di pos satpam kos sebelah masjid sebelum pukul 19.00, hubungi WhatsApp dulu ya.',
                        helperText:
                            'Minimal 10 karakter, maksimal 1000 karakter ($trimmedLen/1000).',
                        errorText: _descriptionError,
                        maxLines: 4,
                        textInputAction: TextInputAction.done,
                        onChanged: (_) => setState(() => _descriptionError = null),
                        validator: (value) {
                          final trimmed = value?.trim() ?? '';
                          if (trimmed.length < 10) {
                            return 'Petunjuk pengambilan minimal 10 karakter.';
                          }
                          if (trimmed.length > 1000) {
                            return 'Petunjuk pengambilan maksimal 1000 karakter.';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                const InfoCallout(
                  title: 'Privasi lokasi',
                  body:
                      'Hanya nama area dan koordinat umum yang dibulatkan 3 desimal yang muncul di Papan Berbagi & Peta. Alamat lengkap baru kamu bagikan lewat kontak.',
                  icon: Icons.shield_outlined,
                  tone: InfoCalloutTone.tealTint,
                ),

                if (_submitError != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.dangerBg,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    child: Text(
                      _submitError!,
                      style: AppTheme.bodyStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.dangerFg,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: canSubmit ? _submit : null,
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.surface,
                            ),
                          )
                        : Icon(
                            _isEditing
                                ? Icons.save_outlined
                                : Icons.volunteer_activism_outlined,
                            size: 18,
                          ),
                    label: Text(
                      _isEditing
                          ? 'Simpan Perubahan'
                          : 'Publikasikan Penawaran',
                    ),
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
