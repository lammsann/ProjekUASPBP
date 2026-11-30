import 'package:flutter/material.dart';

import '../../models/food_item.dart';
import '../../models/food_offer.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/info_callout.dart';
import '../../widgets/section_header.dart';
import '../../widgets/titik_text_field.dart';

/// Form screen for creating or editing a community food-sharing offer.
class BuatPenawaranScreen extends StatefulWidget {
  const BuatPenawaranScreen({
    super.key,
    this.preselectedFoodId,
    this.initialOffer,
  });

  final String? preselectedFoodId;
  final FoodOffer? initialOffer;

  @override
  State<BuatPenawaranScreen> createState() => _BuatPenawaranScreenState();
}

class _BuatPenawaranScreenState extends State<BuatPenawaranScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleController;
  late final TextEditingController _conditionController;
  late final TextEditingController _areaController;
  late final TextEditingController _deadlineController;
  late final TextEditingController _pickupController;
  late final TextEditingController _descriptionController;

  FoodCategory _selectedCategory = FoodCategory.roti;
  String? _selectedFoodId;
  bool _initialized = false;

  static const List<String> _conditionSuggestions = <String>[
    'Belum dibuka',
    'Masih segar',
    'Masak hari ini',
    'Tersegel dingin',
  ];

  static const List<String> _deadlineSuggestions = <String>[
    'Hari ini 19.00',
    '4 jam lagi',
    'Besok pagi',
    'Sampai besok',
  ];

  bool get _isEditing => widget.initialOffer != null;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _conditionController = TextEditingController();
    _areaController = TextEditingController();
    _deadlineController = TextEditingController();
    _pickupController = TextEditingController();
    _descriptionController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final appState = AppStateScope.read(context);
    final initialOffer = widget.initialOffer;

    if (initialOffer != null) {
      _selectedFoodId = initialOffer.sourceFoodId;
      _selectedCategory = initialOffer.category;
      _titleController.text = initialOffer.title;
      _conditionController.text = initialOffer.condition;
      _areaController.text = initialOffer.areaLabel;
      _deadlineController.text = initialOffer.deadlineLabel;
      _pickupController.text = initialOffer.pickupInstruction;
      _descriptionController.text = initialOffer.description;
      return;
    }

    _areaController.text = appState.profile.area;
    _conditionController.text = 'Masih segar';
    _deadlineController.text = 'Hari ini 19.00';

    if (widget.preselectedFoodId != null) {
      final preselected = appState.getFoodById(widget.preselectedFoodId!);
      if (preselected != null) {
        _applyInventorySelection(preselected);
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _conditionController.dispose();
    _areaController.dispose();
    _deadlineController.dispose();
    _pickupController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _applyInventorySelection(FoodItem item) {
    _selectedFoodId = item.id;
    _selectedCategory = item.category;
    _titleController.text = item.name;
    if (item.notes.trim().isNotEmpty &&
        _descriptionController.text.trim().isEmpty) {
      _descriptionController.text = item.notes.trim();
    }
    if (item.urgency == ExpiryUrgency.bahaya) {
      _deadlineController.text = '4 jam lagi';
    } else if (item.urgency == ExpiryUrgency.mendesak) {
      _deadlineController.text = 'Besok pagi';
    }
  }

  Future<void> _openInventoryPicker() async {
    final foods = AppStateScope.read(context).foods;

    await showModalBottomSheet<void>(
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
                  'Makanan dari inventori',
                  style: AppTheme.editorialStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Pilih item dari Makananku atau tulis nama makanan baru.',
                  style: AppTheme.bodyStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (foods.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.md,
                    ),
                    child: Text(
                      'Inventori masih kosong. Anda tetap bisa menulis nama makanan secara manual.',
                      style: AppTheme.bodyStyle(
                        fontSize: 13.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: foods.length,
                      separatorBuilder: (_, _) =>
                          const Divider(color: AppColors.divider),
                      itemBuilder: (context, index) {
                        final item = foods[index];
                        final isSelected = item.id == _selectedFoodId;
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusMd),
                          ),
                          tileColor: isSelected ? AppColors.tealTint : null,
                          leading: CircleAvatar(
                            backgroundColor: AppColors.olive,
                            child: Icon(
                              item.category.icon,
                              color: AppColors.oliveDark,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            item.name,
                            style: AppTheme.bodyStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${item.category.label} · ${item.statusLabel}',
                            style: AppTheme.bodyStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          trailing: isSelected
                              ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppColors.teal,
                                )
                              : null,
                          onTap: () {
                            setState(() => _applyInventorySelection(item));
                            Navigator.of(sheetContext).pop();
                          },
                        );
                      },
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      setState(() => _selectedFoodId = null);
                      Navigator.of(sheetContext).pop();
                    },
                    icon: const Icon(Icons.edit_note_rounded, size: 18),
                    label: const Text('Tulis nama makanan manual'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final appState = AppStateScope.read(context);
    final title = _titleController.text.trim();
    final condition = _conditionController.text.trim();
    final area = _areaController.text.trim();
    final deadline = _deadlineController.text.trim();
    final pickup = _pickupController.text.trim();
    final descriptionText = _descriptionController.text.trim().isNotEmpty
        ? _descriptionController.text.trim()
        : (pickup.isNotEmpty
            ? pickup
            : '$condition. Area $area, batas $deadline.');

    if (_isEditing) {
      final updated = widget.initialOffer!.copyWith(
        title: title,
        category: _selectedCategory,
        condition: condition,
        areaLabel: area,
        deadlineLabel: deadline,
        pickupInstruction: pickup.isNotEmpty
            ? pickup
            : widget.initialOffer!.pickupInstruction,
        description: descriptionText,
        sourceFoodId: _selectedFoodId,
        clearSourceFoodId: _selectedFoodId == null,
      );
      appState.updateOffer(updated);
      Navigator.of(context).maybePop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Penawaran "$title" berhasil diperbarui.'),
        ),
      );
      return;
    }

    appState.createOffer(
      title: title,
      category: _selectedCategory,
      condition: condition,
      deadlineLabel: deadline,
      description: descriptionText,
      areaLabel: area,
      pickupInstruction: pickup,
      sourceFoodId: _selectedFoodId,
    );
    Navigator.of(context).maybePop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Penawaran "$title" dipublikasikan ke Papan Berbagi.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final selectedFood =
        _selectedFoodId != null ? appState.getFoodById(_selectedFoodId!) : null;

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
                  subtitle:
                      'Pilih makanan dari inventori dan tulis cara pengambilannya.',
                  titleFontSize: 24,
                ),
                const SizedBox(height: AppSpacing.lg),
                EditorialCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Makanan dari inventori',
                        style: AppTheme.bodyStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      InkWell(
                        onTap: _openInventoryPicker,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.canvas,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusMd),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                selectedFood?.category.icon ??
                                    Icons.kitchen_outlined,
                                size: 20,
                                color: AppColors.teal,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Text(
                                  selectedFood != null
                                      ? '${selectedFood.name} (${selectedFood.statusLabel})'
                                      : 'Pilih dari inventori (opsional)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.bodyStyle(
                                    fontSize: 14.5,
                                    fontWeight: selectedFood != null
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: selectedFood != null
                                        ? AppColors.textPrimary
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: AppColors.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TitikTextField(
                        label: 'Nama / judul makanan',
                        controller: _titleController,
                        hintText: 'Contoh: Roti gandum, masih utuh',
                        textInputAction: TextInputAction.next,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Masukkan nama makanan yang ingin ditawarkan';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Kategori makanan',
                        style: AppTheme.bodyStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: FoodCategory.values.map((category) {
                          final selected = category == _selectedCategory;
                          return ChoiceChip(
                            label: Text(category.label),
                            avatar: Icon(
                              category.icon,
                              size: 16,
                              color: selected
                                  ? AppColors.teal
                                  : AppColors.textSecondary,
                            ),
                            selected: selected,
                            selectedColor: AppColors.tealTint,
                            onSelected: (_) {
                              setState(() => _selectedCategory = category);
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TitikTextField(
                        label: 'Kondisi makanan',
                        controller: _conditionController,
                        hintText: 'Contoh: Belum dibuka',
                        textInputAction: TextInputAction.next,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Tuliskan kondisi makanan saat ini';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: _conditionSuggestions.map((option) {
                          return ActionChip(
                            label: Text(option),
                            onPressed: () {
                              setState(() => _conditionController.text = option);
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TitikTextField(
                        label: 'Area umum',
                        controller: _areaController,
                        hintText: 'Contoh: Beji, Depok',
                        prefixIcon: const Icon(
                          Icons.place_outlined,
                          color: AppColors.teal,
                        ),
                        textInputAction: TextInputAction.next,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Masukkan area umum pengambilan';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TitikTextField(
                        label: 'Batas pengambilan',
                        controller: _deadlineController,
                        hintText: 'Contoh: Hari ini 19.00',
                        prefixIcon: const Icon(
                          Icons.schedule_rounded,
                          color: AppColors.teal,
                        ),
                        textInputAction: TextInputAction.next,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Masukkan perkiraan batas pengambilan';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: _deadlineSuggestions.map((option) {
                          return ActionChip(
                            label: Text(option),
                            onPressed: () {
                              setState(() => _deadlineController.text = option);
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TitikTextField(
                        label: 'Petunjuk pengambilan',
                        controller: _pickupController,
                        hintText:
                            'Contoh: Hubungi saya untuk menentukan waktu bertemu',
                        maxLines: 2,
                        textInputAction: TextInputAction.next,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Tuliskan petunjuk singkat untuk pengambil';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TitikTextField(
                        label: 'Keterangan tambahan (opsional)',
                        controller: _descriptionController,
                        hintText:
                            'Contoh: Beli dua, satu belum dibuka. Ambil di lobi kos.',
                        maxLines: 2,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                const InfoCallout(
                  title: 'Privasi lokasi',
                  body:
                      'Peta publik hanya menampilkan area umum. Lokasi temu disepakati lewat pesan setelah pengguna saling menghubungi.',
                  icon: Icons.shield_outlined,
                  tone: InfoCalloutTone.olive,
                ),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: _submit,
                        child: Text(
                          _isEditing ? 'Simpan perubahan' : 'Buat penawaran',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
