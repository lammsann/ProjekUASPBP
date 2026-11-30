import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/info_callout.dart';
import '../../widgets/section_header.dart';
import '../../widgets/titik_text_field.dart';

/// Screen 13: Edit user display name, neighborhood area, and WhatsApp contact.
class EditProfilScreen extends StatefulWidget {
  const EditProfilScreen({super.key});

  @override
  State<EditProfilScreen> createState() => _EditProfilScreenState();
}

class _EditProfilScreenState extends State<EditProfilScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _areaController = TextEditingController();
  final TextEditingController _whatsappController = TextEditingController();
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    final profile = AppStateScope.read(context).profile;
    _nameController.text = profile.displayName;
    _areaController.text = profile.area;
    _whatsappController.text = profile.whatsapp;
    _initialized = true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _areaController.dispose();
    _whatsappController.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final state = AppStateScope.read(context);
    state.updateProfile(
      state.profile.copyWith(
        displayName: _nameController.text.trim(),
        area: _areaController.text.trim(),
        whatsapp: _whatsappController.text.trim(),
      ),
    );

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Profil berhasil diperbarui.')),
      );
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
              const SectionHeader(
                title: 'Edit profil',
                subtitle:
                    'Perbarui informasi yang dipakai saat berbagi makanan.',
              ),
              const SizedBox(height: AppSpacing.lg),
              EditorialCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    TitikTextField(
                      label: 'Nama tampilan',
                      controller: _nameController,
                      hintText: 'Contoh: Jane Doe',
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Nama tampilan tidak boleh kosong.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    TitikTextField(
                      label: 'Area umum',
                      controller: _areaController,
                      hintText: 'Contoh: Beji, Depok',
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Area umum tidak boleh kosong.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    TitikTextField(
                      label: 'Kontak WhatsApp',
                      controller: _whatsappController,
                      hintText: 'Contoh: 0812-3456-7890',
                      helperText:
                          'Kontak tampil sebagai tautan hanya pada penawaran aktif.',
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.done,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Kontak WhatsApp tidak boleh kosong.';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const InfoCallout(
                title: 'Lokasi bawaan',
                body:
                    'Koordinat pribadi dapat membantu memusatkan peta. Yang ditampilkan kepada pengguna lain tetap area umum.',
                icon: Icons.location_on_outlined,
                tone: InfoCalloutTone.tealTint,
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
                      onPressed: _save,
                      child: const Text('Simpan perubahan'),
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
