import 'package:flutter/material.dart';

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
import '../../widgets/titik_text_field.dart';

/// Screen 6: Create or edit a tracked food item aligned with `FoodItemForm` & `FoodItemSerializer`.
class TambahMakananScreen extends StatefulWidget {
  const TambahMakananScreen({
    super.key,
    this.initialItem,
  });

  final FoodItem? initialItem;

  @override
  State<TambahMakananScreen> createState() => _TambahMakananScreenState();
}

class _TambahMakananScreenState extends State<TambahMakananScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _imageUrlController;
  late final TextEditingController _notesController;

  late FoodCategory _category;
  late DateTime _purchasedAt;
  late DateTime _expiresAt;
  late bool _isEstimated;

  bool _isSubmitting = false;
  String? _submitError;
  String? _dateRangeError;
  Map<String, String> _serverFieldErrors = const <String, String>{};

  bool get _isEditing => widget.initialItem != null;

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.initialItem;
    final today = _today;
    _nameController = TextEditingController(text: initial?.name ?? '');
    _imageUrlController = TextEditingController(text: initial?.imageUrl ?? '');
    _notesController = TextEditingController(text: initial?.notes ?? '');
    _category = initial?.category ?? FoodCategory.vegetable;
    _purchasedAt = initial != null
        ? DateTime(
            initial.purchasedAt.year,
            initial.purchasedAt.month,
            initial.purchasedAt.day,
          )
        : today;
    _expiresAt = initial != null
        ? DateTime(
            initial.expiresAt.year,
            initial.expiresAt.month,
            initial.expiresAt.day,
          )
        : today;
    _isEstimated = initial?.isEstimated ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _imageUrlController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String _stripTags(String input) {
    return input.replaceAll(RegExp(r'<[^>]*>'), '').trim();
  }

  bool _isValidHttpUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return true;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return false;
    final scheme = uri.scheme.toLowerCase();
    return (scheme == 'http' || scheme == 'https') && uri.host.isNotEmpty;
  }

  bool _isDriveLink(String raw) {
    final uri = Uri.tryParse(raw.trim());
    return uri != null && uri.host.toLowerCase() == 'drive.google.com';
  }

  bool _validateDateRange() {
    if (_expiresAt.isBefore(_purchasedAt)) {
      setState(() {
        _dateRangeError =
            'Tanggal kedaluwarsa harus sama dengan atau setelah tanggal beli.';
      });
      return false;
    }
    if (_dateRangeError != null) {
      setState(() => _dateRangeError = null);
    }
    return true;
  }

  Future<void> _pickPurchasedDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _purchasedAt,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: 'Pilih tanggal beli',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _purchasedAt = DateTime(picked.year, picked.month, picked.day);
      _serverFieldErrors = const <String, String>{};
    });
    _validateDateRange();
  }

  void _setPurchasedToday() {
    setState(() {
      _purchasedAt = _today;
      _serverFieldErrors = const <String, String>{};
    });
    _validateDateRange();
  }

  Future<void> _pickExpiryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiresAt,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: 'Pilih tanggal kedaluwarsa',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _expiresAt = DateTime(picked.year, picked.month, picked.day);
      _isEstimated = false;
      _serverFieldErrors = const <String, String>{};
    });
    _validateDateRange();
  }

  void _applyExpiryPreset(int daysFromToday) {
    setState(() {
      _expiresAt = _today.add(Duration(days: daysFromToday));
      _isEstimated = daysFromToday > 0;
      _serverFieldErrors = const <String, String>{};
    });
    _validateDateRange();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    setState(() {
      _submitError = null;
      _serverFieldErrors = const <String, String>{};
    });

    final formValid = _formKey.currentState?.validate() ?? false;
    final dateValid = _validateDateRange();
    if (!formValid || !dateValid) return;

    final cleanedName = _stripTags(_nameController.text);
    final cleanedImageUrl = _imageUrlController.text.trim();
    final cleanedNotes = _notesController.text.trim();

    if (cleanedName.isEmpty) {
      setState(() {
        _serverFieldErrors = const <String, String>{
          'name': 'Nama makanan tidak boleh kosong.',
        };
      });
      return;
    }

    setState(() => _isSubmitting = true);
    final state = AppStateScope.read(context);

    try {
      if (_isEditing) {
        final updated = widget.initialItem!.copyWith(
          name: cleanedName,
          category: _category,
          purchasedAt: _purchasedAt,
          expiresAt: _expiresAt,
          imageUrl: cleanedImageUrl,
          notes: cleanedNotes,
          isEstimated: _isEstimated,
        );
        await state.updateFood(updated);
      } else {
        await state.addFood(
          name: cleanedName,
          category: _category,
          purchasedAt: _purchasedAt,
          expiresAt: _expiresAt,
          imageUrl: cleanedImageUrl,
          notes: cleanedNotes,
          isEstimated: _isEstimated,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (err) {
      if (!mounted) return;
      final mappedErrors = <String, String>{};
      for (final entry in err.fieldErrors.entries) {
        if (entry.value.isNotEmpty) {
          mappedErrors[entry.key] = entry.value.first;
        }
      }
      setState(() {
        _serverFieldErrors = mappedErrors;
        _dateRangeError = mappedErrors['expiration_date'] ?? _dateRangeError;
        _submitError = err.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitError = 'Gagal menyimpan makanan. Silakan coba lagi.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    final today = _today;
    final wasExpired = _isEditing && widget.initialItem!.isExpired;
    final becomesExpired = _expiresAt.isBefore(today);
    final showExpiredCloseOfferNote =
        _isEditing && (wasExpired || becomesExpired);

    final rawImageUrl = _imageUrlController.text.trim();
    final normalizedPreviewUrl = normalizePhotoUrl(rawImageUrl);
    final showDriveNote =
        rawImageUrl.isNotEmpty &&
        normalizedPreviewUrl != null &&
        _isDriveLink(rawImageUrl);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: canPop ? AppBar() : null,
      body: SafeArea(
        top: !canPop,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: AppSpacing.pagePadding.copyWith(bottom: AppSpacing.xxxl),
            children: <Widget>[
              SectionHeader(
                title: _isEditing ? 'Edit Makanan' : 'Tambah Makanan',
                subtitle:
                    'Catat bahan makananmu dengan kategori, tanggal kedaluwarsa, dan foto opsional.',
              ),
              const SizedBox(height: AppSpacing.lg),
              if (showExpiredCloseOfferNote) ...<Widget>[
                const InfoCallout(
                  title: 'Penawaran Aktif Akan Ditutup Otomatis',
                  body:
                      'Makanan ini sudah atau akan berstatus kedaluwarsa. Saat perubahan disimpan, semua penawaran aktif pada Papan Berbagi akan ditutup otomatis.',
                  icon: Icons.warning_amber_rounded,
                  tone: InfoCalloutTone.warning,
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              if (_submitError != null) ...<Widget>[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.dangerBg,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(
                      color: AppColors.dangerFg.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 18,
                        color: AppColors.dangerFg,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          _submitError!,
                          style: AppTheme.bodyStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.dangerFg,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              EditorialCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    TitikTextField(
                      label: 'Nama makanan',
                      controller: _nameController,
                      hintText: 'Contoh: Bayam segar',
                      errorText: _serverFieldErrors['name'],
                      textInputAction: TextInputAction.next,
                      onChanged: (_) {
                        if (_serverFieldErrors.containsKey('name')) {
                          setState(() {
                            _serverFieldErrors = Map<String, String>.from(
                              _serverFieldErrors,
                            )..remove('name');
                          });
                        }
                      },
                      validator: (value) {
                        final cleaned = _stripTags(value ?? '');
                        if (cleaned.isEmpty) {
                          return 'Nama makanan tidak boleh kosong.';
                        }
                        if (cleaned.length > 150) {
                          return 'Nama makanan maksimal 150 karakter.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Kategori',
                      style: AppTheme.bodyStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: FoodCategory.values.map((category) {
                        final isSelected = _category == category;
                        return ChoiceChip(
                          avatar: Icon(
                            category.icon,
                            size: 16,
                            color: isSelected
                                ? AppColors.teal
                                : AppColors.textSecondary,
                          ),
                          label: Text(category.label),
                          selected: isSelected,
                          showCheckmark: false,
                          selectedColor: AppColors.tealTint,
                          backgroundColor: AppColors.surface,
                          side: BorderSide(
                            color:
                                isSelected ? AppColors.teal : AppColors.border,
                          ),
                          labelStyle: AppTheme.bodyStyle(
                            fontSize: 13,
                            fontWeight:
                                isSelected ? FontWeight.w600 : FontWeight.w500,
                            color: isSelected
                                ? AppColors.teal
                                : AppColors.textPrimary,
                          ),
                          onSelected: (_) =>
                              setState(() => _category = category),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _DatePickerField(
                      label: 'Tanggal beli',
                      valueText: formatIndonesianDate(_purchasedAt),
                      icon: Icons.calendar_today_outlined,
                      onTap: _pickPurchasedDate,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: <Widget>[
                        _PresetDateChip(
                          label: 'Hari ini',
                          onTap: _setPurchasedToday,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _DatePickerField(
                      label: 'Tanggal kedaluwarsa',
                      valueText:
                          '${formatIndonesianDate(_expiresAt)}${_isEstimated ? ' · perkiraan' : ''}',
                      icon: Icons.event_available_outlined,
                      hasError: _dateRangeError != null,
                      onTap: _pickExpiryDate,
                    ),
                    if (_dateRangeError != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        _dateRangeError!,
                        style: AppTheme.bodyStyle(
                          fontSize: 12,
                          color: AppColors.dangerFg,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: <Widget>[
                        _PresetDateChip(
                          label: 'Hari ini',
                          onTap: () => _applyExpiryPreset(0),
                        ),
                        _PresetDateChip(
                          label: '+3 hari',
                          onTap: () => _applyExpiryPreset(3),
                        ),
                        _PresetDateChip(
                          label: '+7 hari',
                          onTap: () => _applyExpiryPreset(7),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    TitikTextField(
                      label: 'URL Foto (opsional)',
                      controller: _imageUrlController,
                      hintText: 'https://... atau tautan Google Drive',
                      helperText:
                          'Mendukung URL HTTP/HTTPS atau tautan berbagi Google Drive.',
                      errorText: _serverFieldErrors['image_url'],
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() {
                        if (_serverFieldErrors.containsKey('image_url')) {
                          _serverFieldErrors = Map<String, String>.from(
                            _serverFieldErrors,
                          )..remove('image_url');
                        }
                      }),
                      validator: (value) {
                        final raw = value?.trim() ?? '';
                        if (raw.isEmpty) return null;
                        if (!_isValidHttpUrl(raw)) {
                          return 'Gunakan URL foto HTTP/HTTPS yang valid.';
                        }
                        return null;
                      },
                    ),
                    if (showDriveNote) ...<Widget>[
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: AppColors.tealTint,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusSm),
                        ),
                        child: Text(
                          'Tautan Google Drive dikonversi otomatis ke thumbnail: $normalizedPreviewUrl',
                          style: AppTheme.bodyStyle(
                            fontSize: 12,
                            color: AppColors.tealDeep,
                          ),
                        ),
                      ),
                    ],
                    if (normalizedPreviewUrl != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.md),
                      FoodArtwork(
                        category: _category,
                        photoUrl: normalizedPreviewUrl,
                        height: 124,
                        badgeText: 'Pratinjau',
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    TitikTextField(
                      label: 'Catatan kondisi (opsional)',
                      controller: _notesController,
                      hintText:
                          'Contoh: Sudah dibuka separuh, simpan di rak dingin',
                      maxLines: 3,
                      textInputAction: TextInputAction.done,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const InfoCallout(
                title: 'Tips & Trik Penyimpanan',
                body:
                    'Simpan sayuran hijau dalam wadah kedap udara dengan tisu di bawahnya agar tetap segar lebih lama!',
                icon: Icons.tips_and_updates_outlined,
                tone: InfoCalloutTone.olive,
              ),
              const SizedBox(height: AppSpacing.xl),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _isSubmitting ? null : _submit,
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.surface,
                              ),
                            )
                          : Text(
                              _isEditing
                                  ? 'Simpan perubahan'
                                  : 'Tambah makanan',
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DatePickerField extends StatelessWidget {
  const _DatePickerField({
    required this.label,
    required this.valueText,
    required this.icon,
    required this.onTap,
    this.hasError = false,
  });

  final String label;
  final String valueText;
  final IconData icon;
  final VoidCallback onTap;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: AppTheme.bodyStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: 14,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(
                  color: hasError ? AppColors.dangerFg : AppColors.border,
                  width: hasError ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    icon,
                    size: 18,
                    color: hasError ? AppColors.dangerFg : AppColors.teal,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      valueText,
                      style: AppTheme.bodyStyle(
                        fontSize: 15,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PresetDateChip extends StatelessWidget {
  const _PresetDateChip({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(label),
      onPressed: onTap,
      backgroundColor: AppColors.tealTint,
      side: BorderSide(
        color: AppColors.teal.withValues(alpha: 0.25),
      ),
      labelStyle: AppTheme.bodyStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.teal,
      ),
    );
  }
}
