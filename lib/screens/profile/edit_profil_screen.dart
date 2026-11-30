import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../../services/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/info_callout.dart';
import '../../widgets/section_header.dart';
import '../../widgets/titik_text_field.dart';

/// Edit profile screen aligned with Django `UserProfileForm` in `ProjekUTSPBP`.
class EditProfilScreen extends StatefulWidget {
  const EditProfilScreen({
    super.key,
    this.onOpenLocations,
  });

  final VoidCallback? onOpenLocations;

  @override
  State<EditProfilScreen> createState() => _EditProfilScreenState();
}

class _EditProfilScreenState extends State<EditProfilScreen> {
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _whatsappController = TextEditingController();
  final TextEditingController _lineIdController = TextEditingController();

  String? _selectedLocationId;
  bool _initialized = false;
  bool _isSaving = false;
  String? _errorMessage;
  Map<String, String> _fieldErrors = <String, String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    final state = AppStateScope.read(context);
    final profile = state.profile;
    _emailController.text = profile.email;
    _whatsappController.text = profile.whatsappNumber;
    _lineIdController.text = profile.lineId;
    _selectedLocationId = profile.defaultLocationId;
    _initialized = true;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _whatsappController.dispose();
    _lineIdController.dispose();
    super.dispose();
  }

  void _clearFieldError(String key) {
    if (_errorMessage == null && !_fieldErrors.containsKey(key)) return;
    setState(() {
      _errorMessage = null;
      _fieldErrors = Map<String, String>.from(_fieldErrors)..remove(key);
    });
  }

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() {
      _errorMessage = null;
      _fieldErrors = <String, String>{};
    });

    if (!(_formKey.currentState?.validate() ?? false)) return;

    FocusScope.of(context).unfocus();
    setState(() => _isSaving = true);

    final state = AppStateScope.read(context);
    final validLocationId = _selectedLocationId != null &&
            state.locations.any((loc) => loc.id == _selectedLocationId)
        ? _selectedLocationId
        : null;

    try {
      await state.updateProfile(
        email: _emailController.text.trim(),
        whatsappNumber: _whatsappController.text.trim(),
        lineId: _lineIdController.text.trim(),
        defaultLocationId: validLocationId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Profil berhasil diperbarui.')),
        );
      Navigator.of(context).pop(true);
    } on ApiException catch (err) {
      if (!mounted) return;
      final parsedFields = <String, String>{};
      for (final entry in err.fieldErrors.entries) {
        if (entry.value.isNotEmpty) {
          parsedFields[entry.key] = entry.value.first;
        }
      }
      setState(() {
        _fieldErrors = parsedFields;
        _errorMessage = err.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _errorMessage =
            'Gagal memperbarui profil. Periksa koneksi dan isianmu.',
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final locations = state.locations;
    final dropdownValue = _selectedLocationId != null &&
            locations.any((loc) => loc.id == _selectedLocationId)
        ? _selectedLocationId
        : null;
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
                    'Perbarui email pengingat, kontak berbagi, dan lokasi bawaan peta.',
              ),
              if (_errorMessage != null && _fieldErrors.isEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.lg),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.dangerBg,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(
                      color: AppColors.dangerFg.withValues(alpha: 0.3),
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
                          _errorMessage!,
                          style: AppTheme.bodyStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.dangerFg,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              EditorialCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    TitikTextField(
                      label: 'Email pengingat',
                      controller: _emailController,
                      hintText: 'cth. nadia@ui.ac.id',
                      helperText:
                          'Dipakai untuk pengingat kedaluwarsa, tidak ditampilkan ke publik.',
                      errorText: _fieldErrors['email'],
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => _clearFieldError('email'),
                      prefixIcon: const Icon(
                        Icons.mail_outline_rounded,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                      validator: (value) {
                        final trimmed = value?.trim() ?? '';
                        if (trimmed.isEmpty) {
                          return 'Email pengingat wajib diisi.';
                        }
                        if (!_emailRegex.hasMatch(trimmed)) {
                          return 'Masukkan alamat email yang valid.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    TitikTextField(
                      label: 'Nomor WhatsApp',
                      controller: _whatsappController,
                      hintText: 'cth. 6281234567890',
                      helperText:
                          'Opsional. 8–15 digit diawali angka 1–9, tanpa + atau spasi.',
                      errorText: _fieldErrors['whatsapp_number'],
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => _clearFieldError('whatsapp_number'),
                      prefixIcon: const Icon(
                        Icons.chat_outlined,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                      validator: (value) {
                        final trimmed = value?.trim() ?? '';
                        if (trimmed.isEmpty) return null;
                        if (!UserProfile.isValidWhatsapp(trimmed)) {
                          return 'Gunakan 8–15 digit angka tanpa + atau spasi (cth. 6281234567890).';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    TitikTextField(
                      label: 'ID Line',
                      controller: _lineIdController,
                      hintText: 'cth. nadia_pbp',
                      helperText: 'Opsional, maksimal 100 karakter.',
                      errorText: _fieldErrors['line_id'],
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => _clearFieldError('line_id'),
                      prefixIcon: const Icon(
                        Icons.alternate_email_rounded,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                      validator: (value) {
                        final trimmed = value?.trim() ?? '';
                        if (trimmed.length > 100) {
                          return 'ID Line maksimal 100 karakter.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Lokasi bawaan peta',
                            style: AppTheme.bodyStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _isSaving ? null : widget.onOpenLocations,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                            ),
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: const Icon(Icons.tune_rounded, size: 15),
                          label: const Text('Kelola lokasi'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    DropdownButtonFormField<String?>(
                      key: ValueKey<String>(
                        'default-loc-${locations.length}-$dropdownValue',
                      ),
                      initialValue: dropdownValue,
                      isExpanded: true,
                      decoration: InputDecoration(
                        errorText: _fieldErrors['default_location'],
                        prefixIcon: const Icon(
                          Icons.location_on_outlined,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      items: <DropdownMenuItem<String?>>[
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text(
                            'Belum memilih lokasi bawaan',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        for (final loc in locations)
                          DropdownMenuItem<String?>(
                            value: loc.id,
                            child: Text(
                              loc.areaName,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _isSaving
                          ? null
                          : (value) {
                              setState(() => _selectedLocationId = value);
                              _clearFieldError('default_location');
                            },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const InfoCallout(
                title: 'Privasi lokasi & kontak',
                body:
                    'Koordinat lokasi bawaan hanya dipakai untuk memusatkan peta dan menghitung jarak. Yang tampil ke pengguna lain tetap area umum.',
                icon: Icons.location_on_outlined,
                tone: InfoCalloutTone.tealTint,
              ),
              const SizedBox(height: AppSpacing.xl),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSaving
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _isSaving ? null : _save,
                      child: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.surface,
                              ),
                            )
                          : const Text('Simpan perubahan'),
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
