import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/info_callout.dart';
import '../../widgets/titik_brand.dart';
import '../../widgets/titik_text_field.dart';
import '../profile/server_settings_sheet.dart';

/// Editorial login screen for returning TitikLapar users.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.onLoginSuccess,
    required this.onGoToRegister,
    this.onBack,
  });

  final VoidCallback onLoginSuccess;
  final VoidCallback onGoToRegister;
  final VoidCallback? onBack;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _clearError() {
    if (_errorMessage == null) return;
    setState(() => _errorMessage = null);
  }

  void _fillDemoCredentials() {
    _usernameController.text = 'nadia';
    _passwordController.text = 'TitikLapar2026!';
    _clearError();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await AppStateScope.read(context).login(
        username: _usernameController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;
      widget.onLoginSuccess();
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() => _errorMessage = err.message);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _errorMessage = 'Gagal masuk. Periksa kembali koneksi dan akunmu.',
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final apiConfig = AppStateScope.of(context).apiConfig;
    final isLocalDemo = apiConfig.isLocalDemo;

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
                        _LoginModePill(
                          isLocalDemo: isLocalDemo,
                          onTap: _isSubmitting
                              ? null
                              : () => showServerSettingsSheet(context),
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
                                    'Masuk ke TitikLapar',
                                    style: AppTheme.editorialStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                      height: 1.22,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    'Kelola isi kulkas dan pantau penawaran berbagi di sekitarmu.',
                                    style: AppTheme.bodyStyle(
                                      fontSize: 14,
                                      color: AppColors.textSecondary,
                                      height: 1.45,
                                    ),
                                  ),
                                  if (_errorMessage != null) ...<Widget>[
                                    const SizedBox(height: AppSpacing.lg),
                                    _InlineErrorBanner(message: _errorMessage!),
                                  ],
                                  const SizedBox(height: AppSpacing.xl),
                                  TitikTextField(
                                    label: 'Nama pengguna',
                                    controller: _usernameController,
                                    hintText: 'cth. nadia',
                                    textInputAction: TextInputAction.next,
                                    onChanged: (_) => _clearError(),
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
                                    hintText: 'Masukkan kata sandi',
                                    obscureText: _obscurePassword,
                                    textInputAction: TextInputAction.done,
                                    onChanged: (_) => _clearError(),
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
                                          value.isEmpty) {
                                        return 'Kata sandi wajib diisi.';
                                      }
                                      return null;
                                    },
                                  ),
                                  if (isLocalDemo) ...<Widget>[
                                    const SizedBox(height: AppSpacing.lg),
                                    InfoCallout(
                                      title: 'Akun Demo Lokal',
                                      body:
                                          'Nama pengguna: nadia · Kata sandi: TitikLapar2026!',
                                      icon: Icons.key_outlined,
                                      tone: InfoCalloutTone.olive,
                                      ctaLabel: 'Isi akun demo otomatis',
                                      onCtaPressed:
                                          _isSubmitting ? null : _fillDemoCredentials,
                                    ),
                                  ],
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
                                        : const Text('Masuk'),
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
                        onPressed: _isSubmitting ? null : widget.onGoToRegister,
                        child: Text.rich(
                          TextSpan(
                            text: 'Belum punya akun? ',
                            style: AppTheme.bodyStyle(
                              fontSize: 14,
                              color: AppColors.textSecondary,
                            ),
                            children: <InlineSpan>[
                              TextSpan(
                                text: 'Daftar',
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

class _LoginModePill extends StatelessWidget {
  const _LoginModePill({
    required this.isLocalDemo,
    this.onTap,
  });

  final bool isLocalDemo;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = isLocalDemo ? AppColors.olive : AppColors.tealTint;
    final fg = isLocalDemo ? AppColors.oliveDark : AppColors.teal;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      child: InkWell(
        key: const Key('login-server-mode-btn'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            border: Border.all(color: fg.withValues(alpha: 0.25)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                isLocalDemo
                    ? Icons.offline_bolt_outlined
                    : Icons.cloud_done_outlined,
                size: 14,
                color: fg,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                isLocalDemo ? 'Demo Lokal' : 'Server Live',
                style: AppTheme.bodyStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineErrorBanner extends StatelessWidget {
  const _InlineErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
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
              message,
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
    );
  }
}
