import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/titik_brand.dart';
import '../../widgets/titik_text_field.dart';

/// Editorial registration screen for new TitikLapar users.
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
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _submit() {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    AppStateScope.read(context).register(
      displayName: '',
      username: _usernameController.text,
      area: '',
      whatsapp: '',
      password: _passwordController.text,
    );
    widget.onRegisterSuccess();
  }

  @override
  Widget build(BuildContext context) {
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
                            onPressed: widget.onBack,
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
                          const SizedBox(width: AppSpacing.md),
                        ],
                        const TitikBrand(fontSize: 20, dotSize: 14),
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
                                  const SizedBox(height: AppSpacing.xl),
                                  TitikTextField(
                                    label: 'Nama pengguna',
                                    controller: _usernameController,
                                    hintText: 'cth. @nadia',
                                    textInputAction: TextInputAction.next,
                                    prefixIcon: const Icon(
                                      Icons.alternate_email_rounded,
                                      size: 18,
                                      color: AppColors.textSecondary,
                                    ),
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'Nama pengguna wajib diisi.';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: AppSpacing.lg),
                                  TitikTextField(
                                    label: 'Kata sandi',
                                    controller: _passwordController,
                                    hintText: 'Buat kata sandi',
                                    obscureText: _obscurePassword,
                                    textInputAction: TextInputAction.next,
                                    prefixIcon: const Icon(
                                      Icons.lock_outline_rounded,
                                      size: 18,
                                      color: AppColors.textSecondary,
                                    ),
                                    suffixIcon: IconButton(
                                      onPressed: () {
                                        setState(() {
                                          _obscurePassword = !_obscurePassword;
                                        });
                                      },
                                      tooltip: _obscurePassword
                                          ? 'Tampilkan kata sandi'
                                          : 'Sembunyikan kata sandi',
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        size: 20,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'Kata sandi wajib diisi.';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: AppSpacing.lg),
                                  TitikTextField(
                                    label: 'Konfirmasi kata sandi',
                                    controller: _confirmPasswordController,
                                    hintText: 'Ulangi kata sandi',
                                    obscureText: _obscureConfirmPassword,
                                    textInputAction: TextInputAction.done,
                                    prefixIcon: const Icon(
                                      Icons.verified_user_outlined,
                                      size: 18,
                                      color: AppColors.textSecondary,
                                    ),
                                    suffixIcon: IconButton(
                                      onPressed: () {
                                        setState(() {
                                          _obscureConfirmPassword =
                                              !_obscureConfirmPassword;
                                        });
                                      },
                                      tooltip: _obscureConfirmPassword
                                          ? 'Tampilkan kata sandi'
                                          : 'Sembunyikan kata sandi',
                                      icon: Icon(
                                        _obscureConfirmPassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        size: 20,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'Konfirmasi kata sandi wajib diisi.';
                                      }
                                      if (value != _passwordController.text) {
                                        return 'Kata sandi tidak cocok.';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: AppSpacing.xxl),
                                  FilledButton(
                                    onPressed: _submit,
                                    child: const Text('Daftar'),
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
                        onPressed: widget.onGoToLogin,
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
