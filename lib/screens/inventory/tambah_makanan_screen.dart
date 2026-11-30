import 'package:flutter/material.dart';

import '../../models/food_item.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/info_callout.dart';
import '../../widgets/section_header.dart';
import '../../widgets/titik_text_field.dart';

/// Screen 6: Create or edit a tracked food item in personal inventory.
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
  late final TextEditingController _notesController;

  late FoodCategory _category;
  late DateTime _purchasedAt;
  DateTime? _expiresAt;
  late bool _isEstimated;

  bool get _isEditing => widget.initialItem != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialItem;
    final now = DateTime.now();
    _nameController = TextEditingController(text: initial?.name ?? '');
    _notesController = TextEditingController(text: initial?.notes ?? '');
    _category = initial?.category ?? FoodCategory.sayuran;
    _purchasedAt =
        initial?.purchasedAt ?? DateTime(now.year, now.month, now.day);
    _expiresAt = initial?.expiresAt;
    _isEstimated = initial?.isEstimated ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickPurchasedDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _purchasedAt,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: 'Pilih tanggal beli',
    );
    if (picked == null) return;
    setState(() {
      _purchasedAt = DateTime(picked.year, picked.month, picked.day);
    });
  }

  Future<void> _pickExpiryDate() async {
    final now = DateTime.now();
    final initialDate =
        _expiresAt ?? DateTime(now.year, now.month, now.day).add(const Duration(days: 3));
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: 'Pilih tanggal kedaluwarsa',
    );
    if (picked == null) return;
    setState(() {
      _expiresAt = DateTime(picked.year, picked.month, picked.day);
      _isEstimated = false;
    });
  }

  void _applyExpiryPreset(int daysFromToday) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      _expiresAt = today.add(Duration(days: daysFromToday));
      _isEstimated = true;
    });
  }

  void _clearExpiryDate() {
    setState(() {
      _expiresAt = null;
      _isEstimated = false;
    });
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final state = AppStateScope.read(context);
    final trimmedName = _nameController.text.trim();
    final trimmedNotes = _notesController.text.trim();

    if (_isEditing) {
      final updated = widget.initialItem!.copyWith(
        name: trimmedName,
        category: _category,
        purchasedAt: _purchasedAt,
        expiresAt: _expiresAt,
        clearExpiresAt: _expiresAt == null,
        isEstimated: _isEstimated,
        notes: trimmedNotes,
      );
      state.updateFood(updated);
    } else {
      state.addFood(
        name: trimmedName,
        category: _category,
        purchasedAt: _purchasedAt,
        expiresAt: _expiresAt,
        isEstimated: _isEstimated,
        notes: trimmedNotes,
      );
    }

    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();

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
                    'Catat informasi dasar. Tanggal kedaluwarsa dapat dibiarkan kosong.',
              ),
              const SizedBox(height: AppSpacing.lg),
              EditorialCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    TitikTextField(
                      label: 'Nama makanan',
                      controller: _nameController,
                      hintText: 'Contoh: Bayam segar',
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Nama makanan tidak boleh kosong.';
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
                    const SizedBox(height: AppSpacing.lg),
                    _DatePickerField(
                      label: 'Tanggal kedaluwarsa (opsional)',
                      valueText: _expiresAt != null
                          ? '${formatIndonesianDate(_expiresAt!)}${_isEstimated ? ' · perkiraan' : ''}'
                          : 'Belum ditentukan',
                      isPlaceholder: _expiresAt == null,
                      icon: Icons.event_available_outlined,
                      onTap: _pickExpiryDate,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: <Widget>[
                        _PresetDateChip(
                          label: '+2 hari',
                          onTap: () => _applyExpiryPreset(2),
                        ),
                        _PresetDateChip(
                          label: '+5 hari',
                          onTap: () => _applyExpiryPreset(5),
                        ),
                        _PresetDateChip(
                          label: '+7 hari',
                          onTap: () => _applyExpiryPreset(7),
                        ),
                        _PresetDateChip(
                          label: 'Kosongkan',
                          isNeutral: true,
                          onTap: _clearExpiryDate,
                        ),
                      ],
                    ),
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
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _submit,
                      child: Text(
                        _isEditing ? 'Simpan perubahan' : 'Tambah makanan',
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
    this.isPlaceholder = false,
  });

  final String label;
  final String valueText;
  final IconData icon;
  final VoidCallback onTap;
  final bool isPlaceholder;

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
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: <Widget>[
                  Icon(icon, size: 18, color: AppColors.teal),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      valueText,
                      style: AppTheme.bodyStyle(
                        fontSize: 15,
                        color: isPlaceholder
                            ? AppColors.textSecondary
                            : AppColors.textPrimary,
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
    this.isNeutral = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool isNeutral;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(label),
      onPressed: onTap,
      backgroundColor: isNeutral ? AppColors.canvas : AppColors.tealTint,
      side: BorderSide(
        color: isNeutral
            ? AppColors.border
            : AppColors.teal.withValues(alpha: 0.25),
      ),
      labelStyle: AppTheme.bodyStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: isNeutral ? AppColors.textSecondary : AppColors.teal,
      ),
    );
  }
}
