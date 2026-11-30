import 'package:flutter/material.dart';

import '../../app_routes.dart';
import '../../models/food_offer.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/food_artwork.dart';
import '../../widgets/status_badge.dart';

/// Interactive neighborhood food-sharing map centered on Kukusan/Beji/UI Depok.
class PetaBerbagiScreen extends StatefulWidget {
  const PetaBerbagiScreen({
    super.key,
    required this.callbacks,
  });

  final TitikRouteCallbacks callbacks;

  @override
  State<PetaBerbagiScreen> createState() => _PetaBerbagiScreenState();
}

class _PetaBerbagiScreenState extends State<PetaBerbagiScreen> {
  static const double _mapCanvasWidth = 860;
  static const double _mapCanvasHeight = 860;
  static const List<int> _radiusOptions = <int>[500, 1000, 2000, 5000];

  final TransformationController _mapController = TransformationController();
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';
  int _radiusMeters = 2000;
  String? _selectedOfferId;
  String? _lastHandledFocusId;
  bool _initialCentered = false;

  @override
  void dispose() {
    _mapController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = AppStateScope.of(context);
    final focusedId = appState.focusedOfferIdForMap;

    if (focusedId != null && focusedId != _lastHandledFocusId) {
      _lastHandledFocusId = focusedId;
      final target = appState.getOfferById(focusedId);
      if (target != null) {
        _selectedOfferId = target.id;
        if (!target.isMine && target.distanceMeters > _radiusMeters) {
          _radiusMeters = 5000;
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _centerOnNormalizedPoint(target.mapPosition);
          }
        });
      }
    }
  }

  void _centerOnNormalizedPoint(Offset normalized) {
    final renderBox = context.findRenderObject();
    final viewportSize = renderBox is RenderBox && renderBox.hasSize
        ? renderBox.size
        : const Size(390, 760);

    const scale = 1.05;
    final targetX = normalized.dx * _mapCanvasWidth;
    final targetY = normalized.dy * _mapCanvasHeight;

    final tx = (viewportSize.width / 2) - (targetX * scale);
    final ty = (viewportSize.height * 0.44) - (targetY * scale);

    final minTx = viewportSize.width - (_mapCanvasWidth * scale);
    final minTy = viewportSize.height - (_mapCanvasHeight * scale);

    final clampedTx = tx.clamp(minTx < 0 ? minTx : 0.0, 0.0);
    final clampedTy = ty.clamp(minTy < 0 ? minTy : 0.0, 0.0);

    _mapController.value = Matrix4.identity()
      ..translateByDouble(clampedTx, clampedTy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  String _formatRadius(int meters) {
    if (meters < 1000) return '$meters m';
    final km = meters ~/ 1000;
    return '$km km';
  }

  List<FoodOffer> _filteredOffers(List<FoodOffer> offers) {
    final query = _searchQuery.trim().toLowerCase();
    return offers.where((offer) {
      if (!offer.isMine && offer.distanceMeters > _radiusMeters) return false;
      if (query.isNotEmpty) {
        final haystack =
            '${offer.title} ${offer.areaLabel} ${offer.description} ${offer.category.label}'
                .toLowerCase();
        if (!haystack.contains(query)) return false;
      }
      return true;
    }).toList(growable: false);
  }

  Future<void> _showRadiusSheet() async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.surface,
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
                  'Radius peta berbagi',
                  style: AppTheme.editorialStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                ..._radiusOptions.map((meters) {
                  final isSelected = meters == _radiusMeters;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    tileColor: isSelected ? AppColors.tealTint : null,
                    leading: Icon(
                      Icons.radar_rounded,
                      color:
                          isSelected ? AppColors.teal : AppColors.textSecondary,
                    ),
                    title: Text(
                      _formatRadius(meters),
                      style: AppTheme.bodyStyle(
                        fontSize: 15,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                    trailing: isSelected
                        ? const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.teal,
                          )
                        : null,
                    onTap: () => Navigator.of(sheetContext).pop(meters),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );

    if (selected != null && mounted) {
      setState(() => _radiusMeters = selected);
    }
  }

  void _showPrivacyInfo() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Privasi terjaga: pin peta hanya menampilkan area umum (radius sekitar kos/kampus), bukan alamat rumah.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final visibleOffers = _filteredOffers(appState.offers);

    FoodOffer? selectedOffer;
    if (visibleOffers.isNotEmpty) {
      selectedOffer = visibleOffers.firstWhere(
        (offer) => offer.id == _selectedOfferId,
        orElse: () => visibleOffers.first,
      );
      _selectedOfferId = selectedOffer.id;
    }

    if (!_initialCentered) {
      _initialCentered = true;
      final anchor = selectedOffer?.mapPosition ?? const Offset(0.48, 0.48);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _centerOnNormalizedPoint(anchor);
        }
      });
    }

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: InteractiveViewer(
              transformationController: _mapController,
              constrained: false,
              boundaryMargin: const EdgeInsets.all(48),
              minScale: 0.75,
              maxScale: 2.6,
              child: SizedBox(
                width: _mapCanvasWidth,
                height: _mapCanvasHeight,
                child: Stack(
                  children: <Widget>[
                    CustomPaint(
                      size: const Size(_mapCanvasWidth, _mapCanvasHeight),
                      painter: _DepokNeighborhoodMapPainter(
                        radiusMeters: _radiusMeters,
                      ),
                    ),
                    // User general area marker
                    Positioned(
                      left: _mapCanvasWidth * 0.50 - 10,
                      top: _mapCanvasHeight * 0.48 - 10,
                      child: IgnorePointer(
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: AppColors.lime,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.tealDeep,
                              width: 2.5,
                            ),
                            boxShadow: AppColors.cardShadow,
                          ),
                        ),
                      ),
                    ),
                    ...visibleOffers.map((offer) {
                      final isSelected = selectedOffer?.id == offer.id;
                      final left = offer.mapPosition.dx * _mapCanvasWidth;
                      final top = offer.mapPosition.dy * _mapCanvasHeight;
                      return Positioned(
                        left: left - (isSelected ? 26 : 20),
                        top: top - (isSelected ? 26 : 20),
                        child: _MapOfferPin(
                          offer: offer,
                          selected: isSelected,
                          onTap: () {
                            setState(() {
                              _selectedOfferId = offer.id;
                              _lastHandledFocusId = offer.id;
                            });
                            appState.focusOfferOnMap(offer.id);
                          },
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ),

          // Top overlay: search bar and filter chips
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusPill),
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppColors.cardShadow,
                      ),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (value) =>
                            setState(() => _searchQuery = value),
                        style: AppTheme.bodyStyle(
                          fontSize: 14,
                          color: AppColors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Masukkan alamat atau nama tempat',
                          fillColor: Colors.transparent,
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: AppColors.teal,
                            size: 20,
                          ),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Hapus pencarian',
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: AppColors.textSecondary,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : IconButton(
                                  tooltip: 'Pusatkan peta',
                                  icon: const Icon(
                                    Icons.my_location_rounded,
                                    size: 18,
                                    color: AppColors.textSecondary,
                                  ),
                                  onPressed: () => _centerOnNormalizedPoint(
                                    selectedOffer?.mapPosition ??
                                        const Offset(0.50, 0.48),
                                  ),
                                ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          _MapOverlayChip(
                            icon: Icons.radar_rounded,
                            label: 'Radius ${_formatRadius(_radiusMeters)}',
                            backgroundColor: AppColors.surface,
                            foregroundColor: AppColors.textPrimary,
                            onTap: _showRadiusSheet,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          _MapOverlayChip(
                            icon: Icons.shield_outlined,
                            label: 'Pin menunjukkan area umum',
                            backgroundColor: AppColors.olive,
                            foregroundColor: AppColors.oliveDark,
                            onTap: _showPrivacyInfo,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Bottom floating offer preview card
          Positioned(
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            bottom: AppSpacing.lg,
            child: SafeArea(
              top: false,
              child: selectedOffer == null
                  ? EditorialCard(
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.location_off_outlined,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Text(
                              'Tidak ada penawaran di area atau radius ini.',
                              style: AppTheme.bodyStyle(
                                fontSize: 13.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = '';
                                _radiusMeters = 5000;
                              });
                            },
                            child: const Text('Reset'),
                          ),
                        ],
                      ),
                    )
                  : _SelectedOfferPreviewCard(
                      offer: selectedOffer,
                      onDetailPressed: () =>
                          widget.callbacks.onOpenOfferDetail?.call(
                        selectedOffer!,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapOverlayChip extends StatelessWidget {
  const _MapOverlayChip({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      elevation: 1,
      shadowColor: AppColors.shadow,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 15, color: foregroundColor),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTheme.bodyStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: foregroundColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapOfferPin extends StatelessWidget {
  const _MapOfferPin({
    required this.offer,
    required this.selected,
    required this.onTap,
  });

  final FoodOffer offer;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final size = selected ? 52.0 : 40.0;
    final coreSize = selected ? 40.0 : 34.0;

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: size,
        height: size,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: selected ? 48 : 36,
            height: selected ? 48 : 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected
                  ? AppColors.surface.withValues(alpha: 0.94)
                  : Colors.transparent,
              border: selected
                  ? Border.all(color: AppColors.teal, width: 2.5)
                  : null,
              boxShadow: selected ? AppColors.cardShadow : null,
            ),
            child: Center(
              child: Container(
                width: coreSize,
                height: coreSize,
                decoration: BoxDecoration(
                  color: offer.isMine ? AppColors.tealHero : AppColors.teal,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: offer.isMine ? AppColors.lime : AppColors.surface,
                    width: 2,
                  ),
                  boxShadow: AppColors.cardShadow,
                ),
                alignment: Alignment.center,
                child: Text(
                  '${offer.pinNumber}',
                  style: AppTheme.bodyStyle(
                    fontSize: selected ? 14 : 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.surface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectedOfferPreviewCard extends StatelessWidget {
  const _SelectedOfferPreviewCard({
    required this.offer,
    required this.onDetailPressed,
  });

  final FoodOffer offer;
  final VoidCallback onDetailPressed;

  @override
  Widget build(BuildContext context) {
    final distanceText = offer.isMine
        ? '0 m (lokasi saya)'
        : '${offer.distanceLabel} dari lokasi Anda';

    return EditorialCard(
      highlighted: offer.isMine,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: SizedBox(
              width: 82,
              height: 92,
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: 150,
                  height: 150,
                  child: FoodArtwork(
                    category: offer.category,
                    height: 150,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    StatusBadge(
                      label: 'Pin #${offer.pinNumber}',
                      variant: offer.isMine
                          ? StatusBadgeVariant.owner
                          : StatusBadgeVariant.info,
                      compact: true,
                    ),
                    Text(
                      offer.deadlineLabel,
                      style: AppTheme.bodyStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  offer.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.editorialStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  distanceText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.teal,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  offer.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: onDetailPressed,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: 8,
                      ),
                    ),
                    child: const Text('Detail'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DepokNeighborhoodMapPainter extends CustomPainter {
  const _DepokNeighborhoodMapPainter({required this.radiusMeters});

  final int radiusMeters;

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Warm editorial land base
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFF3F3EA),
    );

    // 2. Soft green campus & neighborhood park zones (UI Forest, Kukusan, Beji)
    final parkPaint = Paint()..color = AppColors.olive;
    final deepParkPaint = Paint()..color = const Color(0xFFD9E4C7);

    final uiForest = Path()
      ..moveTo(size.width * 0.42, size.height * 0.44)
      ..quadraticBezierTo(
        size.width * 0.56,
        size.height * 0.36,
        size.width * 0.78,
        size.height * 0.44,
      )
      ..lineTo(size.width * 0.84, size.height * 0.80)
      ..quadraticBezierTo(
        size.width * 0.62,
        size.height * 0.86,
        size.width * 0.44,
        size.height * 0.78,
      )
      ..close();
    canvas.drawPath(uiForest, parkPaint);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.08,
          size.height * 0.14,
          size.width * 0.24,
          size.height * 0.18,
        ),
        const Radius.circular(28),
      ),
      deepParkPaint,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.52,
          size.height * 0.52,
          size.width * 0.24,
          size.height * 0.24,
        ),
        const Radius.circular(36),
      ),
      deepParkPaint,
    );

    // 3. Subtle urban residential blocks (Beji, Kukusan, Pondok Cina)
    final blockPaint = Paint()..color = const Color(0xFFE9EBE0);
    final blocks = <Rect>[
      Rect.fromLTWH(size.width * 0.10, size.height * 0.38, 120, 88),
      Rect.fromLTWH(size.width * 0.28, size.height * 0.28, 110, 80),
      Rect.fromLTWH(size.width * 0.12, size.height * 0.54, 130, 96),
      Rect.fromLTWH(size.width * 0.18, size.height * 0.70, 140, 86),
      Rect.fromLTWH(size.width * 0.62, size.height * 0.16, 130, 92),
      Rect.fromLTWH(size.width * 0.76, size.height * 0.28, 120, 90),
      Rect.fromLTWH(size.width * 0.42, size.height * 0.14, 118, 78),
    ];
    for (final rect in blocks) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(14)),
        blockPaint,
      );
    }

    // 4. Danau UI / Danau Mahoni water bodies
    final waterPaint = Paint()..color = const Color(0xFFCDE6E4);
    final waterEdgePaint = Paint()
      ..color = AppColors.teal.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final danauUi = Path()
      ..moveTo(size.width * 0.57, size.height * 0.56)
      ..cubicTo(
        size.width * 0.66,
        size.height * 0.52,
        size.width * 0.73,
        size.height * 0.60,
        size.width * 0.68,
        size.height * 0.68,
      )
      ..cubicTo(
        size.width * 0.62,
        size.height * 0.74,
        size.width * 0.53,
        size.height * 0.66,
        size.width * 0.57,
        size.height * 0.56,
      )
      ..close();
    canvas.drawPath(danauUi, waterPaint);
    canvas.drawPath(danauUi, waterEdgePaint);

    final danauSalam = Path()
      ..addOval(
        Rect.fromCenter(
          center: Offset(size.width * 0.49, size.height * 0.66),
          width: 72,
          height: 44,
        ),
      );
    canvas.drawPath(danauSalam, waterPaint);
    canvas.drawPath(danauSalam, waterEdgePaint);

    // 5. Road network (casing + warm white core)
    final secondaryRoads = <List<Offset>>[
      <Offset>[
        Offset(size.width * 0.04, size.height * 0.34),
        Offset(size.width * 0.44, size.height * 0.36),
        Offset(size.width * 0.68, size.height * 0.26),
      ],
      <Offset>[
        Offset(size.width * 0.06, size.height * 0.58),
        Offset(size.width * 0.38, size.height * 0.54),
        Offset(size.width * 0.54, size.height * 0.46),
      ],
      <Offset>[
        Offset(size.width * 0.24, size.height * 0.08),
        Offset(size.width * 0.26, size.height * 0.52),
        Offset(size.width * 0.32, size.height * 0.90),
      ],
      <Offset>[
        Offset(size.width * 0.40, size.height * 0.10),
        Offset(size.width * 0.42, size.height * 0.48),
        Offset(size.width * 0.42, size.height * 0.84),
      ],
    ];

    final majorRoads = <List<Offset>>[
      // Jl. Margonda Raya (east corridor)
      <Offset>[
        Offset(size.width * 0.78, size.height * 0.04),
        Offset(size.width * 0.75, size.height * 0.42),
        Offset(size.width * 0.80, size.height * 0.94),
      ],
      // Jl. Kukusan Raya -> Beji
      <Offset>[
        Offset(size.width * 0.04, size.height * 0.74),
        Offset(size.width * 0.36, size.height * 0.68),
        Offset(size.width * 0.52, size.height * 0.46),
        Offset(size.width * 0.76, size.height * 0.38),
      ],
      // Jl. Nusantara / Beji Utara
      <Offset>[
        Offset(size.width * 0.08, size.height * 0.20),
        Offset(size.width * 0.52, size.height * 0.22),
        Offset(size.width * 0.92, size.height * 0.18),
      ],
    ];

    void drawRoadPolylines(
      List<List<Offset>> lines,
      double casingWidth,
      double innerWidth,
    ) {
      final casingPaint = Paint()
        ..color = AppColors.border
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = casingWidth;
      final fillPaint = Paint()
        ..color = AppColors.surface
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = innerWidth;

      for (final points in lines) {
        final path = Path()..moveTo(points.first.dx, points.first.dy);
        for (var i = 1; i < points.length; i++) {
          path.lineTo(points[i].dx, points[i].dy);
        }
        canvas.drawPath(path, casingPaint);
        canvas.drawPath(path, fillPaint);
      }
    }

    drawRoadPolylines(secondaryRoads, 9, 6);
    drawRoadPolylines(majorRoads, 14, 10);

    // 6. KRL Pondok Cina – UI railway line
    final railPaint = Paint()
      ..color = AppColors.textSecondary.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final railStart = Offset(size.width * 0.72, size.height * 0.04);
    final railEnd = Offset(size.width * 0.70, size.height * 0.94);
    canvas.drawLine(railStart, railEnd, railPaint);

    // 7. Radius ring centered on user's general area (0.50, 0.48)
    final radiusFraction = switch (radiusMeters) {
      <= 500 => 0.11,
      <= 1000 => 0.19,
      <= 2000 => 0.28,
      _ => 0.40,
    };
    final center = Offset(size.width * 0.50, size.height * 0.48);
    final ringRadius = size.width * radiusFraction;

    canvas.drawCircle(
      center,
      ringRadius,
      Paint()..color = AppColors.teal.withValues(alpha: 0.06),
    );
    canvas.drawCircle(
      center,
      ringRadius,
      Paint()
        ..color = AppColors.teal.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // 8. Neighborhood & street labels
    _drawLabel(
      canvas,
      'Beji',
      Offset(size.width * 0.36, size.height * 0.24),
      fontSize: 13,
      bold: true,
    );
    _drawLabel(
      canvas,
      'Kukusan',
      Offset(size.width * 0.16, size.height * 0.49),
      fontSize: 13,
      bold: true,
    );
    _drawLabel(
      canvas,
      'Kukusan Teknik',
      Offset(size.width * 0.18, size.height * 0.79),
      fontSize: 12,
    );
    _drawLabel(
      canvas,
      'Kampus UI',
      Offset(size.width * 0.50, size.height * 0.41),
      fontSize: 13,
      bold: true,
    );
    _drawLabel(
      canvas,
      'Danau UI',
      Offset(size.width * 0.58, size.height * 0.62),
      fontSize: 11.5,
      color: AppColors.tealDark,
    );
    _drawLabel(
      canvas,
      'Pondok Cina',
      Offset(size.width * 0.67, size.height * 0.20),
      fontSize: 12.5,
      bold: true,
    );
    _drawLabel(
      canvas,
      'Jl. Margonda Raya',
      Offset(size.width * 0.77, size.height * 0.48),
      fontSize: 11,
    );
  }

  void _drawLabel(
    Canvas canvas,
    String text,
    Offset offset, {
    double fontSize = 12,
    bool bold = false,
    Color color = AppColors.textSecondary,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          color: color.withValues(alpha: 0.82),
          letterSpacing: 0.2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _DepokNeighborhoodMapPainter oldDelegate) {
    return oldDelegate.radiusMeters != radiusMeters;
  }
}
