import 'package:flutter/material.dart';

import '../../app_routes.dart';
import '../../services/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/titik_text_field.dart';
import 'server_settings_sheet.dart';

/// User profile, neighborhood settings, server mode, and account deletion screen.
class ProfilScreen extends StatefulWidget {
  const ProfilScreen({
    super.key,
    required this.callbacks,
  });

  final TitikRouteCallbacks callbacks;

  @override
  State<ProfilScreen> createState() => _ProfilScreenState();
}

class _ProfilScreenState extends State<ProfilScreen> {
  bool _isLoggingOut = false;

  Future<void> _handleLogout(AppState state) async {
    if (_isLoggingOut) return;
    setState(() => _isLoggingOut = true);
    try {
      await state.logout();
      if (!mounted) return;
      widget.callbacks.onOpenLogin?.call();
    } finally {
      if (mounted) {
        setState(() => _isLoggingOut = false);
      }
    }
  }

  Future<void> _showDeleteAccountSheet(AppState state) async {
    final deleted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DeleteAccountSheet(state: state),
    );

    if (deleted == true && mounted) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Akun berhasil dihapus permanen.')),
        );
      final doneCallback =
          widget.callbacks.onDeleteAccountDone ?? widget.callbacks.onOpenLogin;
      doneCallback?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final profile = state.profile;
    final defaultLocationLabel =
        state.defaultLocation?.areaName ?? 'Belum memilih lokasi bawaan';
    final canPop = Navigator.of(context).canPop();
    final isLocalDemo = state.apiConfig.isLocalDemo;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: canPop ? AppBar() : null,
      body: SafeArea(
        top: !canPop,
        child: ListView(
          padding: AppSpacing.pagePadding.copyWith(bottom: AppSpacing.xxxl),
          children: <Widget>[
            const SectionHeader(
              title: 'Profil',
              subtitle:
                  'Identitas, kontak berbagi, lokasi bawaan, dan pengaturan server.',
            ),
            const SizedBox(height: AppSpacing.lg),
            EditorialCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        width: 64,
                        height: 64,
                        decoration: const BoxDecoration(
                          color: AppColors.olive,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          profile.initials,
                          style: AppTheme.editorialStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            color: AppColors.oliveDark,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              profile.displayName,
                              style: AppTheme.editorialStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '@${profile.username} · ${profile.joinedLabel}',
                              style: AppTheme.bodyStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: <Widget>[
                      StatusBadge(
                        label: 'Tersimpan: ${state.storedCount}',
                        variant: StatusBadgeVariant.safe,
                        icon: Icons.kitchen_outlined,
                      ),
                      StatusBadge(
                        label: 'Dibagikan: ${state.sharedCount}',
                        variant: StatusBadgeVariant.info,
                        icon: Icons.volunteer_activism_outlined,
                      ),
                      StatusBadge(
                        label: 'Aktif: ${state.myActiveOffers.length}',
                        variant: StatusBadgeVariant.owner,
                        icon: Icons.local_offer_outlined,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            EditorialCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Ringkasan akun',
                    style: AppTheme.editorialStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _AccountSummaryRow(
                    label: 'Nama pengguna',
                    value: '@${profile.username}',
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Divider(height: 1),
                  ),
                  _AccountSummaryRow(
                    label: 'Email',
                    value: profile.email.isNotEmpty
                        ? profile.email
                        : 'Belum diatur',
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Divider(height: 1),
                  ),
                  _AccountSummaryRow(
                    label: 'WhatsApp',
                    value: profile.whatsappNumber.isNotEmpty
                        ? profile.whatsappNumber
                        : 'Belum diatur',
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Divider(height: 1),
                  ),
                  _AccountSummaryRow(
                    label: 'ID Line',
                    value: profile.lineId.isNotEmpty
                        ? profile.lineId
                        : 'Belum diatur',
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Divider(height: 1),
                  ),
                  _AccountSummaryRow(
                    label: 'Lokasi bawaan',
                    value: defaultLocationLabel,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            EditorialCard(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: SwitchListTile(
                value: profile.expiryRemindersEnabled,
                onChanged: state.toggleReminders,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                title: Text(
                  'Pengingat kedaluwarsa',
                  style: AppTheme.bodyStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'Ingatkan saat makanan di kulkas mendekati perkiraan tanggal kedaluwarsa.',
                  style: AppTheme.bodyStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            EditorialCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  _ProfileMenuTile(
                    key: const Key('profile-edit-btn'),
                    icon: Icons.edit_outlined,
                    title: 'Edit Profil',
                    subtitle: 'Email pengingat, WhatsApp, ID Line, lokasi bawaan',
                    onTap: widget.callbacks.onOpenEditProfile,
                  ),
                  const Divider(height: 1),
                  _ProfileMenuTile(
                    key: const Key('profile-locations-btn'),
                    icon: Icons.location_on_outlined,
                    title: 'Kelola Lokasi Tersimpan',
                    subtitle: '${state.locations.length} titik lokasi tersimpan',
                    onTap: widget.callbacks.onOpenLocations,
                  ),
                  const Divider(height: 1),
                  _ProfileMenuTile(
                    key: const Key('profile-server-settings-btn'),
                    icon: isLocalDemo
                        ? Icons.offline_bolt_outlined
                        : Icons.dns_outlined,
                    title:
                        'Pengaturan Server & Mode (${isLocalDemo ? 'Demo Lokal' : 'Backend Live'})',
                    subtitle: isLocalDemo
                        ? 'Mode offline parity aktif'
                        : state.apiConfig.normalizedBaseUrl,
                    onTap: () => showServerSettingsSheet(context),
                  ),
                  const Divider(height: 1),
                  _ProfileMenuTile(
                    key: const Key('profile-onboarding-btn'),
                    icon: Icons.auto_stories_outlined,
                    title: 'Lihat Onboarding',
                    subtitle: 'Tinjau ulang panduan singkat TitikLapar',
                    onTap: widget.callbacks.onOpenOnboarding,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: const Key('profile-logout-btn'),
                onPressed: _isLoggingOut ? null : () => _handleLogout(state),
                icon: _isLoggingOut
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Keluar'),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            EditorialCard(
              backgroundColor: AppColors.dangerBg.withValues(alpha: 0.55),
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.warning_amber_rounded,
                        size: 20,
                        color: AppColors.dangerFg,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Zona Berbahaya',
                          style: AppTheme.bodyStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.dangerFg,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Menghapus akun akan menghapus permanen seluruh makanan, penawaran berbagi, lokasi tersimpan, dan riwayat notifikasimu.',
                    style: AppTheme.bodyStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    key: const Key('profile-delete-account-btn'),
                    onPressed: _isLoggingOut
                        ? null
                        : () => _showDeleteAccountSheet(state),
                    icon: const Icon(Icons.delete_forever_outlined, size: 18),
                    label: const Text('Hapus Akun'),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.dangerBg,
                      foregroundColor: AppColors.dangerFg,
                      side: BorderSide(
                        color: AppColors.dangerFg.withValues(alpha: 0.35),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  const _ProfileMenuTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xs,
      ),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.olive,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        child: Icon(icon, size: 19, color: AppColors.oliveDark),
      ),
      title: Text(
        title,
        style: AppTheme.bodyStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTheme.bodyStyle(
          fontSize: 12,
          color: AppColors.textSecondary,
        ),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppColors.textSecondary,
      ),
    );
  }
}

class _AccountSummaryRow extends StatelessWidget {
  const _AccountSummaryRow({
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
          width: 108,
          child: Text(
            label,
            style: AppTheme.bodyStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            value,
            style: AppTheme.bodyStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _DeleteAccountSheet extends StatefulWidget {
  const _DeleteAccountSheet({required this.state});

  final AppState state;

  @override
  State<_DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<_DeleteAccountSheet> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _confirmChecked = false;
  bool _isDeleting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submitDelete() async {
    if (_isDeleting) return;
    setState(() => _errorMessage = null);

    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_confirmChecked) {
      setState(() {
        _errorMessage =
            'Centang kotak konfirmasi penghapusan permanen terlebih dahulu.';
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isDeleting = true);
    try {
      await widget.state.deleteAccount(
        password: _passwordController.text,
        confirm: true,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() => _errorMessage = err.message);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _errorMessage = 'Gagal menghapus akun. Silakan coba lagi.',
      );
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Material(
      color: AppColors.canvas,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.md,
          AppSpacing.xl,
          AppSpacing.xl + bottomInset,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Hapus Akun Permanen',
                      style: AppTheme.editorialStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: AppColors.dangerFg,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed:
                        _isDeleting ? null : () => Navigator.of(context).pop(false),
                    tooltip: 'Tutup',
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Masukkan kata sandimu untuk mengonfirmasi penghapusan akun ini.',
                style: AppTheme.bodyStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
              if (_errorMessage != null) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.dangerBg,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(
                      color: AppColors.dangerFg.withValues(alpha: 0.3),
                    ),
                  ),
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
              const SizedBox(height: AppSpacing.lg),
              TitikTextField(
                label: 'Kata sandi saat ini',
                controller: _passwordController,
                hintText: 'Masukkan kata sandi',
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                onChanged: (_) {
                  if (_errorMessage != null) {
                    setState(() => _errorMessage = null);
                  }
                },
                prefixIcon: const Icon(
                  Icons.lock_outline_rounded,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                suffixIcon: IconButton(
                  onPressed: () {
                    setState(() => _obscurePassword = !_obscurePassword);
                  },
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Kata sandi wajib diisi untuk konfirmasi.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              CheckboxListTile(
                value: _confirmChecked,
                onChanged: _isDeleting
                    ? null
                    : (val) {
                        setState(() {
                          _confirmChecked = val ?? false;
                          _errorMessage = null;
                        });
                      },
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                activeColor: AppColors.dangerFg,
                title: Text(
                  'Saya memahami bahwa akun, profil, makanan, penawaran, lokasi, dan notifikasi saya akan dihapus permanen.',
                  style: AppTheme.bodyStyle(
                    fontSize: 12,
                    color: AppColors.textPrimary,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isDeleting
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _isDeleting ? null : _submitDelete,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.dangerFg,
                        foregroundColor: AppColors.surface,
                      ),
                      child: _isDeleting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.surface,
                              ),
                            )
                          : const Text('Hapus Akun Permanen'),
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
