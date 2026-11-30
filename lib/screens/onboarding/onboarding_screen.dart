import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/titik_brand.dart';
import '../profile/server_settings_sheet.dart';

/// Entry onboarding screen introducing TitikLapar's fridge tracking and
/// neighborhood food-sharing workflow.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.onRegister,
    required this.onLogin,
    required this.onPreview,
  });

  final VoidCallback onRegister;
  final VoidCallback onLogin;
  final VoidCallback onPreview;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final PageController _pageController;
  int _currentPage = 0;
  bool _isEnteringPreview = false;

  static const List<_OnboardingHighlight> _highlights = <_OnboardingHighlight>[
    _OnboardingHighlight(
      stepLabel: '01 · INVENTARIS',
      title: 'Catat isi kulkas',
      description:
          'Pantau tanggal beli dan perkiraan kedaluwarsa bahan makananmu dalam satu tempat yang rapi.',
      icon: Icons.kitchen_outlined,
      accentColor: AppColors.teal,
      surfaceTint: AppColors.tealTint,
      pillText: 'Simpan & pantau',
    ),
    _OnboardingHighlight(
      stepLabel: '02 · PENGINGAT',
      title: 'Pengingat tepat waktu',
      description:
          'Tahu lebih awal makanan mana yang perlu segera dikonsumsi sebelum terlupakan di rak kulkas.',
      icon: Icons.notifications_active_outlined,
      accentColor: AppColors.warningFg,
      surfaceTint: AppColors.warningBg,
      pillText: 'Prioritas harian',
    ),
    _OnboardingHighlight(
      stepLabel: '03 · KOMUNITAS KOS',
      title: 'Papan & peta berbagi',
      description:
          'Bagikan makanan layak yang berlebih ke tetangga kos atau kampus sekitar tanpa transaksi.',
      icon: Icons.volunteer_activism_outlined,
      accentColor: AppColors.oliveDark,
      surfaceTint: AppColors.olive,
      pillText: 'Gratis & aman',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 0.94);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _handlePreview() async {
    if (_isEnteringPreview) return;
    setState(() => _isEnteringPreview = true);
    try {
      await AppStateScope.read(context).enterPreview();
      if (mounted) {
        widget.onPreview();
      }
    } finally {
      if (mounted) {
        setState(() => _isEnteringPreview = false);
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
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xs,
                            children: <Widget>[
                              const TitikBrand(fontSize: 22, dotSize: 14),
                              _ServerModePill(
                                isLocalDemo: isLocalDemo,
                                onTap: () => showServerSettingsSheet(context),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xxl),
                        Text(
                          'Selamatkan makanan sebelum terlupakan.',
                          style: AppTheme.editorialStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                            height: 1.18,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Bantu penghuni kos dan sekitar kampus mencatat isi kulkas, mengenali bahan yang hampir habis masa simpannya, serta berbagi makanan berlebih secara aman.',
                          style: AppTheme.bodyStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Column(
                      children: <Widget>[
                        SizedBox(
                          height: 224,
                          child: PageView.builder(
                            controller: _pageController,
                            itemCount: _highlights.length,
                            onPageChanged: (index) {
                              setState(() {
                                _currentPage = index;
                              });
                            },
                            itemBuilder: (context, index) {
                              final item = _highlights[index];
                              return Padding(
                                padding: const EdgeInsets.only(
                                  right: AppSpacing.sm,
                                  bottom: AppSpacing.xs,
                                ),
                                child: _HighlightSlideCard(
                                  item: item,
                                  isActive: index == _currentPage,
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List<Widget>.generate(
                            _highlights.length,
                            (index) {
                              final isActive = index == _currentPage;
                              return GestureDetector(
                                onTap: () {
                                  _pageController.animateToPage(
                                    index,
                                    duration: const Duration(milliseconds: 260),
                                    curve: Curves.easeOutCubic,
                                  );
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.xs,
                                  ),
                                  width: isActive ? 24 : 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: isActive
                                        ? AppColors.teal
                                        : AppColors.border,
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.radiusPill,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        FilledButton(
                          onPressed: _isEnteringPreview ? null : widget.onRegister,
                          child: const Text('Mulai Sekarang'),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        OutlinedButton(
                          onPressed: _isEnteringPreview ? null : widget.onLogin,
                          child: const Text('Masuk'),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Center(
                          child: TextButton(
                            onPressed: _isEnteringPreview ? null : _handlePreview,
                            child: _isEnteringPreview
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.teal,
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Text(
                                        'Memuat pratinjau...',
                                        style: AppTheme.bodyStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  )
                                : Text(
                                    'Lihat Pratinjau Aplikasi',
                                    style: AppTheme.bodyStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                          ),
                        ),
                      ],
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

class _ServerModePill extends StatelessWidget {
  const _ServerModePill({
    required this.isLocalDemo,
    required this.onTap,
  });

  final bool isLocalDemo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = isLocalDemo ? AppColors.olive : AppColors.tealTint;
    final fg = isLocalDemo ? AppColors.oliveDark : AppColors.teal;
    final label = isLocalDemo ? 'Mode: Demo Lokal' : 'Server Live';

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      child: InkWell(
        key: const Key('onboarding-server-mode-btn'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            border: Border.all(
              color: fg.withValues(alpha: 0.25),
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
                color: fg,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                label,
                style: AppTheme.bodyStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.tune_rounded,
                size: 13,
                color: fg,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingHighlight {
  const _OnboardingHighlight({
    required this.stepLabel,
    required this.title,
    required this.description,
    required this.icon,
    required this.accentColor,
    required this.surfaceTint,
    required this.pillText,
  });

  final String stepLabel;
  final String title;
  final String description;
  final IconData icon;
  final Color accentColor;
  final Color surfaceTint;
  final String pillText;
}

class _HighlightSlideCard extends StatelessWidget {
  const _HighlightSlideCard({
    required this.item,
    required this.isActive,
  });

  final _OnboardingHighlight item;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return EditorialCard(
      highlighted: isActive,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: item.surfaceTint,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                ),
                child: Icon(
                  item.icon,
                  color: item.accentColor,
                  size: 22,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: item.surfaceTint,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                ),
                child: Text(
                  item.pillText,
                  style: AppTheme.bodyStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: item.accentColor,
                  ),
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                item.stepLabel,
                style: AppTheme.bodyStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.teal,
                  letterSpacing: 0.7,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.editorialStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                item.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.bodyStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
