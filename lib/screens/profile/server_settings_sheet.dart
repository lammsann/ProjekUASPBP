import 'package:flutter/material.dart';

import '../../services/api_config.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/info_callout.dart';
import '../../widgets/titik_text_field.dart';

/// Opens the reusable server & runtime mode configuration bottom sheet.
Future<void> showServerSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext sheetContext) {
      return const ServerSettingsSheet();
    },
  );
}

/// Modal bottom sheet allowing users to switch between offline local demo
/// parity and a live Django DRF backend URL.
class ServerSettingsSheet extends StatefulWidget {
  const ServerSettingsSheet({super.key});

  @override
  State<ServerSettingsSheet> createState() => _ServerSettingsSheetState();
}

class _ServerSettingsSheetState extends State<ServerSettingsSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _urlController;
  late ApiMode _selectedMode;
  bool _initialized = false;
  bool _isSaving = false;

  static const List<({String label, String url})> _presets =
      <({String label, String url})>[
    (label: 'PWS', url: ApiConfig.pwsUrl),
    (label: 'Localhost', url: ApiConfig.localHostUrl),
    (label: 'Android Emulator', url: ApiConfig.androidEmulatorUrl),
  ];

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    final config = AppStateScope.read(context).apiConfig;
    _selectedMode = config.mode;
    _urlController.text = config.normalizedBaseUrl;
    _initialized = true;
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  bool get _isCustomUrl {
    final current = _normalizeUrl(_urlController.text);
    return !_presets.any((preset) => preset.url == current);
  }

  String _normalizeUrl(String raw) {
    var trimmed = raw.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  String? _validateUrl(String? value) {
    if (_selectedMode == ApiMode.localDemo) return null;
    final cleaned = _normalizeUrl(value ?? '');
    if (cleaned.isEmpty) {
      return 'URL server wajib diisi saat menggunakan Backend Live.';
    }
    final uri = Uri.tryParse(cleaned);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.trim().isEmpty) {
      return 'Gunakan URL valid diawali http:// atau https://.';
    }
    return null;
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (_selectedMode == ApiMode.liveBackend &&
        !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final state = AppStateScope.read(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    final nextUrl = _selectedMode == ApiMode.liveBackend
        ? _normalizeUrl(_urlController.text)
        : state.apiConfig.normalizedBaseUrl;
    final nextConfig = ApiConfig(
      mode: _selectedMode,
      baseUrl: nextUrl,
    );

    setState(() => _isSaving = true);
    try {
      await state.switchConfig(nextConfig);
      if (!mounted) return;
      navigator.pop();
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              nextConfig.isLocalDemo
                  ? 'Mode Demo Lokal — Offline Parity aktif. Sesi login direset.'
                  : 'Terhubung ke Server Backend (${nextConfig.normalizedBaseUrl}). Silakan masuk.',
            ),
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Pengaturan Server & Mode',
                          style: AppTheme.editorialStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Pilih antara demo offline penuh atau server Django DRF aktif.',
                          style: AppTheme.bodyStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
                    tooltip: 'Tutup',
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              _ModeOptionCard(
                title: 'Mode Demo Lokal — Offline Parity',
                subtitle:
                    'Data contoh lengkap (7 penawaran, kluster Beji, pengingat H-1/H-3/H-7) tanpa internet.',
                icon: Icons.offline_bolt_outlined,
                selected: _selectedMode == ApiMode.localDemo,
                onTap: _isSaving
                    ? null
                    : () => setState(() => _selectedMode = ApiMode.localDemo),
              ),
              const SizedBox(height: AppSpacing.md),
              _ModeOptionCard(
                title: 'Server Backend Django DRF',
                subtitle:
                    'Sinkronisasi langsung dengan REST API TitikLapar melalui token DRF.',
                icon: Icons.dns_outlined,
                selected: _selectedMode == ApiMode.liveBackend,
                onTap: _isSaving
                    ? null
                    : () => setState(() => _selectedMode = ApiMode.liveBackend),
              ),
              if (_selectedMode == ApiMode.liveBackend) ...<Widget>[
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Preset URL Server',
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
                  children: <Widget>[
                    for (final preset in _presets)
                      ChoiceChip(
                        label: Text(preset.label),
                        selected:
                            _normalizeUrl(_urlController.text) == preset.url,
                        selectedColor: AppColors.tealTint,
                        backgroundColor: AppColors.surface,
                        side: BorderSide(
                          color: _normalizeUrl(_urlController.text) == preset.url
                              ? AppColors.teal
                              : AppColors.border,
                        ),
                        labelStyle: AppTheme.bodyStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _normalizeUrl(_urlController.text) == preset.url
                              ? AppColors.teal
                              : AppColors.textPrimary,
                        ),
                        onSelected: _isSaving
                            ? null
                            : (_) {
                                setState(() {
                                  _urlController.text = preset.url;
                                });
                              },
                      ),
                    ChoiceChip(
                      label: const Text('Custom URL'),
                      selected: _isCustomUrl,
                      selectedColor: AppColors.olive,
                      backgroundColor: AppColors.surface,
                      side: BorderSide(
                        color: _isCustomUrl ? AppColors.oliveDark : AppColors.border,
                      ),
                      labelStyle: AppTheme.bodyStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _isCustomUrl
                            ? AppColors.oliveDark
                            : AppColors.textPrimary,
                      ),
                      onSelected: _isSaving
                          ? null
                          : (_) {
                              setState(() {
                                if (!_isCustomUrl) {
                                  _urlController.clear();
                                }
                              });
                            },
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                TitikTextField(
                  label: 'Custom URL',
                  controller: _urlController,
                  hintText: 'https://justin-evan-titiklapar.pws.cs.ui.ac.id',
                  helperText:
                      'Contoh: ${ApiConfig.pwsUrl} atau ${ApiConfig.androidEmulatorUrl}',
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.done,
                  prefixIcon: const Icon(
                    Icons.link_rounded,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: _validateUrl,
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              const InfoCallout(
                title: 'Perubahan mode mereset sesi aktif',
                body:
                    'Saat mode atau alamat server diubah, sesi autentikasi saat ini ditutup agar data lokal dan server tidak tercampur.',
                icon: Icons.security_update_good_outlined,
                tone: InfoCalloutTone.olive,
              ),
              const SizedBox(height: AppSpacing.xl),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed:
                          _isSaving ? null : () => Navigator.of(context).pop(),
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
                          : const Text('Terapkan Pengaturan'),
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

class _ModeOptionCard extends StatelessWidget {
  const _ModeOptionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return EditorialCard(
      highlighted: selected,
      backgroundColor: selected ? AppColors.tealTint.withValues(alpha: 0.45) : AppColors.surface,
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: selected ? AppColors.teal : AppColors.olive,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            ),
            child: Icon(
              icon,
              size: 20,
              color: selected ? AppColors.surface : AppColors.oliveDark,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: AppTheme.bodyStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTheme.bodyStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Icon(
            selected
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_off_rounded,
            color: selected ? AppColors.teal : AppColors.textSecondary,
            size: 20,
          ),
        ],
      ),
    );
  }
}
