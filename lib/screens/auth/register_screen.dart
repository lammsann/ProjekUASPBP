import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/titik_brand.dart';
import '../../widgets/titik_text_field.dart';
import '../profile/server_settings_sheet.dart';

/// Editorial registration screen aligned with Django `RegistrationForm`.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.onRegisterSuccess,
    required this.onGoToLogin,
    this.onBack,
  });

  final VoidCallback onRegisterSuccess;
  final VoidCallback onGoToLogin;
  final VoidCallback? onBack;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  static final RegExp _usernameRegex = RegExp(r'^[a-zA-Z0-9@.+\-_]+$');
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _digitsOnlyRegex = RegExp(r'^\d+$');

  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _password1Controller = TextEditingController();
  final _password2Controller = TextEditingController();

  bool _obscurePassword1 = true;
  bool _obscurePassword2 = true;
  bool _isSubmitting = false;
  String? _errorMessage;
  Map<String, String> _fieldErrors = <String, String>{};

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _password1Controller.dispose();
    _password2Controller.dispose();
    super.dispose();
  }

  void _clearFieldError(String key) {
    if (_errorMessage == null && !_fieldErrors.containsKey(key)) return;
    setState(() {
      _errorMessage = null;
      _fieldErrors = Map<String, String>.from(_fieldErrors)..remove(key);
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    setState(() {
      _errorMessage = null;
      _fieldErrors = <String, String>{};
    });

    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() => _isSubmitting = true);

    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final password1 = _password1Controller.text;
    final password2 = _password2Controller.text;
    final state = AppStateScope.read(context);

    try {
      await state.register(
        username: username,
        email: email,
        password1: password1,
        password2: password2,
      );
      if (!mounted) return;
      try {
        await state.login(
          username: username,
          password: password1,
        );
        if (!mounted) return;
        widget.onRegisterSuccess();
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.maybeOf(context)
          ?..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Akun berhasil dibuat. Silakan masuk dengan akun barumu.',
              ),
            ),
          );
        widget.onGoToLogin();
      }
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
            'Pendaftaran gagal. Periksa isianmu dan koneksi server.',
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLocalDemo = AppStateScope.of(context).apiConfig.isLocalDemo;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.lg,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - AppSpacing.xxxl)
                      .clamp(0.0, double.infinity),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        if (widget.onBack != null) ...<Widget>[
                          IconButton(
                            onPressed: _isSubmitting ? null : widget.onBack,
                            tooltip: 'Kembali',
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.surface,
                              side: const BorderSide(color: AppColors.border),
                            ),
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              size: 20,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                        ],
                        const Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: TitikBrand(fontSize: 20, dotSize: 14),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Material(
                          color: isLocalDemo ? AppColors.olive : AppColors.tealTint,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusPill),
                          child: InkWell(
                            key: const Key('register-server-mode-btn'),
                            onTap: _isSubmitting
                                ? null
                                : () => showServerSettingsSheet(context),
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusPill),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                borderRadius:
                                    BorderRadius.circular(AppSpacing.radiusPill),
                                border: Border.all(
                                  color: (isLocalDemo
                                          ? AppColors.oliveDark
                                          : AppColors.teal)
                                      .withValues(alpha: 0.25),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    isLocalDemo
                                        ? Icons.offline_bolt_outlined
                                        : Icons.cloud_done_outlined,
                                    size: 14,
                                    color: isLocalDemo
                                        ? AppColors.oliveDark
                                        : AppColors.teal,
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  Text(
                                    isLocalDemo ? 'Demo Lokal' : 'Server Live',
                                    style: AppTheme.bodyStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: isLocalDemo
                                          ? AppColors.oliveDark
                                          : AppColors.teal,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xl,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: EditorialCard(
                            padding: const EdgeInsets.all(AppSpacing.xxl),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  Text(
                                    'Daftar ke TitikLapar',
                                    style: AppTheme.editorialStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                      height: 1.22,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    'Mulai catat bahan makananmu dan terhubung dengan tetangga sekitar.',
                                    style: AppTheme.bodyStyle(
                                      fontSize: 14,
                                      color: AppColors.textSecondary,
                                      height: 1.45,
                                    ),
                                  ),
                                  if (_errorMessage != null &&
                                      _fieldErrors.isEmpty) ...<Widget>[
                                    const SizedBox(height: AppSpacing.lg),
                                    Container(
                                      padding: const EdgeInsets.all(AppSpacing.md),
                                      decoration: BoxDecoration(
                                        color: AppColors.dangerBg,
                                        borderRadius: BorderRadius.circular(
                                          AppSpacing.radiusMd,
                                        ),
                                        border: Border.all(
                                          color: AppColors.dangerFg
                                              .withValues(alpha: 0.3),
                                        ),
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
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
                                                height: 1.4,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: AppSpacing.xl),
                                  TitikTextField(
                                    label: 'Nama pengguna',
                                    controller: _usernameController,
                                    hintText: 'cth. nadia_putri',
                                    helperText:
                                        'Maksimal 150 karakter. Huruf, angka, dan @ . + - _',
                                    errorText: _fieldErrors['username'],
                                    textInputAction: TextInputAction.next,
                                    onChanged: (_) =>
                                        _clearFieldError('username'),
                                    prefixIcon: const Icon(
                                      Icons.alternate_email_rounded,
                                      size: 18,
                                      color: AppColors.textSecondary,
                                    ),
                                    validator: (value) {
                                      final trimmed = value?.trim() ?? '';
                                      if (trimmed.isEmpty) {
                                        return 'Nama pengguna wajib diisi.';
                                      }
                                      if (trimmed.length > 150) {
                                        return 'Nama pengguna maksimal 150 karakter.';
                                      }
                                      if (!_usernameRegex.hasMatch(trimmed)) {
                                        return 'Hanya boleh huruf, angka, dan karakter @ . + - _.';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: AppSpacing.lg),
                                  TitikTextField(
                                    label: 'Email',
                                    controller: _emailController,
                                    hintText: 'cth. nadia@ui.ac.id',
                                    helperText:
                                        'Pengingat kedaluwarsa dikirim ke email ini. Tidak ditampilkan kepada donor atau penerima.',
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
                                        return 'Email wajib diisi.';
                                      }
                                      if (!_emailRegex.hasMatch(trimmed)) {
                                        return 'Masukkan alamat email yang valid.';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: AppSpacing.lg),
                                  TitikTextField(
                                    label: 'Kata sandi',
                                    controller: _password1Controller,
                                    hintText: 'Minimal 8 karakter',
                                    errorText: _fieldErrors['password1'],
                                    obscureText: _obscurePassword1,
                                    textInputAction: TextInputAction.next,
                                    onChanged: (_) =>
                                        _clearFieldError('password1'),
                                    prefixIcon: const Icon(
                                      Icons.lock_outline_rounded,
                                      size: 18,
                                      color: AppColors.textSecondary,
                                    ),
                                    suffixIcon: IconButton(
                                      onPressed: () {
                                        setState(() {
                                          _obscurePassword1 =
                                              !_obscurePassword1;
                                        });
                                      },
                                      tooltip: _obscurePassword1
                                          ? 'Tampilkan kata sandi'
                                          : 'Sembunyikan kata sandi',
                                      icon: Icon(
                                        _obscurePassword1
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        size: 20,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Kata sandi wajib diisi.';
                                      }
                                      if (value.length < 8) {
                                        return 'Kata sandi minimal 8 karakter.';
                                      }
                                      if (_digitsOnlyRegex.hasMatch(value)) {
                                        return 'Kata sandi tidak boleh hanya berisi angka.';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: AppSpacing.lg),
                                  TitikTextField(
                                    label: 'Ulangi kata sandi',
                                    controller: _password2Controller,
                                    hintText: 'Ulangi kata sandi',
                                    errorText: _fieldErrors['password2'],
                                    obscureText: _obscurePassword2,
                                    textInputAction: TextInputAction.done,
                                    onChanged: (_) =>
                                        _clearFieldError('password2'),
                                    prefixIcon: const Icon(
                                      Icons.verified_user_outlined,
                                      size: 18,
                                      color: AppColors.textSecondary,
                                    ),
                                    suffixIcon: IconButton(
                                      onPressed: () {
                                        setState(() {
                                          _obscurePassword2 =
                                              !_obscurePassword2;
                                        });
                                      },
                                      tooltip: _obscurePassword2
                                          ? 'Tampilkan kata sandi'
                                          : 'Sembunyikan kata sandi',
                                      icon: Icon(
                                        _obscurePassword2
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        size: 20,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Konfirmasi kata sandi wajib diisi.';
                                      }
                                      if (value != _password1Controller.text) {
                                        return 'Kata sandi tidak cocok.';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: AppSpacing.xxl),
                                  FilledButton(
                                    onPressed: _isSubmitting ? null : _submit,
                                    child: _isSubmitting
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.2,
                                              color: AppColors.surface,
                                            ),
                                          )
                                        : const Text('Daftar'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Center(
                      child: TextButton(
                        onPressed: _isSubmitting ? null : widget.onGoToLogin,
                        child: Text.rich(
                          TextSpan(
                            text: 'Sudah punya akun? ',
                            style: AppTheme.bodyStyle(
                              fontSize: 14,
                              color: AppColors.textSecondary,
                            ),
                            children: <InlineSpan>[
                              TextSpan(
                                text: 'Masuk',
                                style: AppTheme.bodyStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.teal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
