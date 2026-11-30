import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app_routes.dart';
import '../../models/food_offer.dart';
import '../../models/saved_location.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/food_artwork.dart';
import '../../widgets/status_badge.dart';
import '../location/lokasi_tersimpan_screen.dart';
import '../sharing/detail_penawaran_screen.dart';

/// Interactive neighborhood sharing map backed by 3-decimal clustered [MapPin]s.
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
  static const double _fallbackLat = -6.366000;
  static const double _fallbackLon = 106.818000;

  final TransformationController _mapController = TransformationController();

  String? _selectedClusterKey;
  int _selectedPinIndex = 0;
  String? _lastHandledFocusId;
  bool _unavailableBannerDismissed = false;
  bool _initialCentered = false;
  bool _isRefreshing = false;

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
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
    final ty = (viewportSize.height * 0.42) - (targetY * scale);

    final minTx = viewportSize.width - (_mapCanvasWidth * scale);
    final minTy = viewportSize.height - (_mapCanvasHeight * scale);

    final clampedTx = tx.clamp(minTx < 0 ? minTx : 0.0, 0.0);
    final clampedTy = ty.clamp(minTy < 0 ? minTy : 0.0, 0.0);

    _mapController.value = Matrix4.identity()
      ..translateByDouble(clampedTx, clampedTy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  void _openLocations() {
    if (widget.callbacks.onOpenLocations != null) {
      widget.callbacks.onOpenLocations!();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const LokasiTersimpanScreen(),
      ),
    );
  }

  void _openPinDetail(AppState appState, MapPin pin) {
    final offer = appState.getOfferById(pin.id) ??
        FoodOffer(
          id: pin.id,
          foodItemId: pin.id,
          title: pin.title,
          category: pin.foodCategory,
          expirationDate: DateTime.now().add(const Duration(days: 1)),
          areaLabel: pin.areaName,
          latitude: pin.latitude,
          longitude: pin.longitude,
          description: pin.description,
          imageUrl: pin.photoUrl ?? '',
          distanceKm: pin.distanceKm,
        );

    if (widget.callbacks.onOpenOfferDetail != null) {
      widget.callbacks.onOpenOfferDetail!(offer);
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetailPenawaranScreen(
          offerId: offer.id,
          onLihatLokasi: (id) {
            Navigator.of(context).popUntil((r) => r.isFirst);
            AppStateScope.read(context).focusOfferOnMap(id, switchToMapTab: true);
          },
        ),
      ),
    );
  }

  Future<void> _refreshPins(AppState appState) async {
    setState(() => _isRefreshing = true);
    try {
      await appState.refreshMapPins();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Gagal menyegarkan pin peta. Coba lagi sebentar.'),
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  void _showPrivacyInfo() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Privasi terjaga: pin peta dibulatkan ke 3 angka desimal (area umum), bukan alamat lengkap.',
          ),
        ),
      );
  }

  (MapPinCluster? cluster, int pinIndex) _findPinInClusters(
    List<MapPinCluster> clusters,
    String pinId,
  ) {
    for (final cluster in clusters) {
      for (var i = 0; i < cluster.pins.length; i++) {
        if (cluster.pins[i].id == pinId) {
          return (cluster, i);
        }
      }
    }
    return (null, 0);
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final clusters = appState.clusteredMapPins;
    final defaultLoc = appState.defaultLocation;
    final centerLat = defaultLoc?.latitude ?? _fallbackLat;
    final centerLon = defaultLoc?.longitude ?? _fallbackLon;
    final centerLabel = defaultLoc?.areaName ?? 'Area Depok';

    final projection = _MapProjection.fromClusters(
      clusters: clusters,
      centerLat: centerLat,
      centerLon: centerLon,
    );
    final centerNormalized = projection.project(centerLat, centerLon);

    // Handle focusedOfferIdForMap selection & availability.
    final focusedId = appState.focusedOfferIdForMap;
    var showUnavailableBanner = false;

    if (focusedId == null) {
      _lastHandledFocusId = null;
      _unavailableBannerDismissed = false;
    } else {
      final (matchedCluster, matchedIdx) =
          _findPinInClusters(clusters, focusedId);
      if (matchedCluster != null) {
        if (focusedId != _lastHandledFocusId) {
          _lastHandledFocusId = focusedId;
          _selectedClusterKey = matchedCluster.clusterKey;
          _selectedPinIndex = matchedIdx;
          _unavailableBannerDismissed = false;
          final targetPos = projection.project(
            matchedCluster.latitude,
            matchedCluster.longitude,
          );
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _centerOnNormalizedPoint(targetPos);
            }
          });
        }
      } else {
        if (focusedId != _lastHandledFocusId) {
          _lastHandledFocusId = focusedId;
          _unavailableBannerDismissed = false;
        }
        showUnavailableBanner = !_unavailableBannerDismissed;
      }
    }

    MapPinCluster? selectedCluster;
    if (clusters.isNotEmpty) {
      selectedCluster = clusters.firstWhere(
        (c) => c.clusterKey == _selectedClusterKey,
        orElse: () => clusters.first,
      );
      _selectedClusterKey = selectedCluster.clusterKey;
      if (_selectedPinIndex >= selectedCluster.pins.length) {
        _selectedPinIndex = 0;
      }
    }

    if (!_initialCentered) {
      _initialCentered = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _centerOnNormalizedPoint(centerNormalized);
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
              maxScale: 2.8,
              child: SizedBox(
                width: _mapCanvasWidth,
                height: _mapCanvasHeight,
                child: Stack(
                  children: <Widget>[
                    CustomPaint(
                      size: const Size(_mapCanvasWidth, _mapCanvasHeight),
                      painter: _DepokNeighborhoodMapPainter(
                        centerNormalized: centerNormalized,
                      ),
                    ),
                    // User's defaultLocation (or fallback Area Depok) center marker
                    Positioned(
                      left: centerNormalized.dx * _mapCanvasWidth - 11,
                      top: centerNormalized.dy * _mapCanvasHeight - 11,
                      child: IgnorePointer(
                        child: Tooltip(
                          message: 'Pusat: $centerLabel',
                          child: Container(
                            width: 22,
                            height: 22,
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
                    ),
                    // Clustered public map pins
                    for (var i = 0; i < clusters.length; i++)
                      Builder(
                        builder: (context) {
                          final cluster = clusters[i];
                          final isSelected =
                              selectedCluster?.clusterKey == cluster.clusterKey;
                          final pos = projection.project(
                            cluster.latitude,
                            cluster.longitude,
                          );
                          final left = pos.dx * _mapCanvasWidth;
                          final top = pos.dy * _mapCanvasHeight;
                          final hasMine = cluster.pins.any(
                            (p) => appState.getOfferById(p.id)?.isMine ?? false,
                          );

                          return Positioned(
                            left: left - (isSelected ? 28 : 22),
                            top: top - (isSelected ? 28 : 22),
                            child: _MapClusterPin(
                              pinNumber: i + 1,
                              clusterCount: cluster.count,
                              hasMine: hasMine,
                              selected: isSelected,
                              onTap: () {
                                setState(() {
                                  _selectedClusterKey = cluster.clusterKey;
                                  _selectedPinIndex = 0;
                                });
                                appState.focusOfferOnMap(cluster.pins.first.id);
                              },
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),

          // Top overlay: center chip, shortcut to locations, privacy pill, unavailable banner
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
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius:
                                  BorderRadius.circular(AppSpacing.radiusPill),
                              border: Border.all(color: AppColors.border),
                              boxShadow: AppColors.cardShadow,
                            ),
                            child: Row(
                              children: <Widget>[
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: AppColors.lime,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.tealDeep,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Text(
                                    'Pusat: $centerLabel',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.bodyStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Material(
                          color: AppColors.surface,
                          shape: const CircleBorder(),
                          elevation: 1,
                          shadowColor: AppColors.shadow,
                          child: IconButton(
                            tooltip: 'Pusatkan ke lokasi bawaan',
                            onPressed: () =>
                                _centerOnNormalizedPoint(centerNormalized),
                            icon: const Icon(
                              Icons.my_location_rounded,
                              size: 20,
                              color: AppColors.teal,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Material(
                          color: AppColors.surface,
                          shape: const CircleBorder(),
                          elevation: 1,
                          shadowColor: AppColors.shadow,
                          child: IconButton(
                            tooltip: 'Muat ulang pin',
                            onPressed: _isRefreshing
                                ? null
                                : () => _refreshPins(appState),
                            icon: _isRefreshing
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.refresh_rounded,
                                    size: 20,
                                    color: AppColors.teal,
                                  ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          _MapOverlayChip(
                            icon: Icons.edit_location_alt_outlined,
                            label: 'Atur lokasi bawaan',
                            backgroundColor: AppColors.surface,
                            foregroundColor: AppColors.tealDeep,
                            onTap: _openLocations,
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
                    if (showUnavailableBanner) ...<Widget>[
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.warningBg,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusMd),
                          border: Border.all(
                            color: AppColors.warningFg.withValues(alpha: 0.35),
                          ),
                          boxShadow: AppColors.cardShadow,
                        ),
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              Icons.info_outline_rounded,
                              size: 18,
                              color: AppColors.warningFg,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'Penawaran tidak lagi tersedia di peta',
                                style: AppTheme.bodyStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.warningFg,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Tutup pesan',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                              onPressed: () {
                                setState(
                                  () => _unavailableBannerDismissed = true,
                                );
                                appState.focusOfferOnMap(null);
                              },
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: AppColors.warningFg,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // Bottom floating popup card for selected cluster
          Positioned(
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            bottom: AppSpacing.lg,
            child: SafeArea(
              top: false,
              child: selectedCluster == null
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
                              'Belum ada penawaran makanan aktif di peta saat ini.',
                              style: AppTheme.bodyStyle(
                                fontSize: 13.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => _refreshPins(appState),
                            child: const Text('Muat ulang'),
                          ),
                        ],
                      ),
                    )
                  : _SelectedClusterPopupCard(
                      cluster: selectedCluster,
                      selectedPinIndex: _selectedPinIndex,
                      onSelectPinIndex: (idx) =>
                          setState(() => _selectedPinIndex = idx),
                      onDetailPressed: () => _openPinDetail(
                        appState,
                        selectedCluster!.pins[_selectedPinIndex],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapProjection {
  const _MapProjection({
    required this.minLat,
    required this.maxLat,
    required this.minLon,
    required this.maxLon,
  });

  static const double _defaultMinLat = -6.3820;
  static const double _defaultMaxLat = -6.3540;
  static const double _defaultMinLon = 106.8050;
  static const double _defaultMaxLon = 106.8400;

  final double minLat;
  final double maxLat;
  final double minLon;
  final double maxLon;

  factory _MapProjection.fromClusters({
    required List<MapPinCluster> clusters,
    required double centerLat,
    required double centerLon,
  }) {
    var minLat = _defaultMinLat;
    var maxLat = _defaultMaxLat;
    var minLon = _defaultMinLon;
    var maxLon = _defaultMaxLon;

    void include(double lat, double lon) {
      if (lat < minLat) minLat = lat - 0.004;
      if (lat > maxLat) maxLat = lat + 0.004;
      if (lon < minLon) minLon = lon - 0.004;
      if (lon > maxLon) maxLon = lon + 0.004;
    }

    include(centerLat, centerLon);
    for (final c in clusters) {
      include(c.latitude, c.longitude);
    }

    return _MapProjection(
      minLat: minLat,
      maxLat: maxLat,
      minLon: minLon,
      maxLon: maxLon,
    );
  }

  Offset project(double lat, double lon) {
    final lonSpan = math.max(maxLon - minLon, 0.001);
    final latSpan = math.max(maxLat - minLat, 0.001);
    final nx = ((lon - minLon) / lonSpan).clamp(0.08, 0.92);
    final ny = ((maxLat - lat) / latSpan).clamp(0.08, 0.92);
    return Offset(nx, ny);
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

class _MapClusterPin extends StatelessWidget {
  const _MapClusterPin({
    required this.pinNumber,
    required this.clusterCount,
    required this.hasMine,
    required this.selected,
    required this.onTap,
  });

  final int pinNumber;
  final int clusterCount;
  final bool hasMine;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final size = selected ? 56.0 : 44.0;
    final coreSize = selected ? 40.0 : 34.0;

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: <Widget>[
            AnimatedContainer(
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
                    color: hasMine ? AppColors.tealHero : AppColors.teal,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: hasMine ? AppColors.lime : AppColors.surface,
                      width: 2,
                    ),
                    boxShadow: AppColors.cardShadow,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$pinNumber',
                    style: AppTheme.bodyStyle(
                      fontSize: selected ? 14 : 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.surface,
                    ),
                  ),
                ),
              ),
            ),
            if (clusterCount > 1)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.lime,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                    border: Border.all(color: AppColors.tealDeep, width: 1.2),
                  ),
                  child: Text(
                    '$clusterCount',
                    style: AppTheme.bodyStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppColors.tealDeep,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SelectedClusterPopupCard extends StatelessWidget {
  const _SelectedClusterPopupCard({
    required this.cluster,
    required this.selectedPinIndex,
    required this.onSelectPinIndex,
    required this.onDetailPressed,
  });

  final MapPinCluster cluster;
  final int selectedPinIndex;
  final ValueChanged<int> onSelectPinIndex;
  final VoidCallback onDetailPressed;

  @override
  Widget build(BuildContext context) {
    final safeIndex = selectedPinIndex.clamp(0, cluster.pins.length - 1);
    final pin = cluster.pins[safeIndex];
    final hasPhoto =
        FoodArtwork.enableNetworkImages && pin.normalizedPhotoUrl != null;
    final locationText = pin.distanceKm != null
        ? '${pin.areaName} · ${pin.distanceLabel}'
        : pin.areaName;

    return EditorialCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (cluster.count > 1) ...<Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${safeIndex + 1} dari ${cluster.count} penawaran di area ini',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.bodyStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.tealDark,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Penawaran sebelumnya',
                  onPressed: safeIndex > 0
                      ? () => onSelectPinIndex(safeIndex - 1)
                      : null,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  icon: const Icon(Icons.chevron_left_rounded, size: 20),
                ),
                IconButton(
                  tooltip: 'Penawaran berikutnya',
                  onPressed: safeIndex < cluster.count - 1
                      ? () => onSelectPinIndex(safeIndex + 1)
                      : null,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  icon: const Icon(Icons.chevron_right_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  for (var i = 0; i < cluster.pins.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.xs),
                      child: ChoiceChip(
                        label: Text(
                          cluster.pins[i].title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        selected: i == safeIndex,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        selectedColor: AppColors.tealTint,
                        onSelected: (_) => onSelectPinIndex(i),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          Row(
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
                        category: pin.foodCategory,
                        photoUrl: pin.normalizedPhotoUrl,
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
                          label: pin.foodCategory.label,
                          variant: StatusBadgeVariant.info,
                          icon: pin.foodCategory.icon,
                          compact: true,
                        ),
                        if (!hasPhoto)
                          const StatusBadge(
                            label: 'Foto tidak tersedia',
                            variant: StatusBadgeVariant.neutral,
                            compact: true,
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      pin.title,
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
                      locationText,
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
                      pin.description,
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
        ],
      ),
    );
  }
}

class _DepokNeighborhoodMapPainter extends CustomPainter {
  const _DepokNeighborhoodMapPainter({required this.centerNormalized});

  final Offset centerNormalized;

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
      <Offset>[
        Offset(size.width * 0.78, size.height * 0.04),
        Offset(size.width * 0.75, size.height * 0.42),
        Offset(size.width * 0.80, size.height * 0.94),
      ],
      <Offset>[
        Offset(size.width * 0.04, size.height * 0.74),
        Offset(size.width * 0.36, size.height * 0.68),
        Offset(size.width * 0.52, size.height * 0.46),
        Offset(size.width * 0.76, size.height * 0.38),
      ],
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

    // 6. KRL Pondok Cina - UI railway line
    final railPaint = Paint()
      ..color = AppColors.textSecondary.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawLine(
      Offset(size.width * 0.72, size.height * 0.04),
      Offset(size.width * 0.70, size.height * 0.94),
      railPaint,
    );

    // 7. Gentle vicinity ring centered on user's defaultLocation (or Area Depok)
    final center = Offset(
      centerNormalized.dx * size.width,
      centerNormalized.dy * size.height,
    );
    final ringRadius = size.width * 0.24;

    canvas.drawCircle(
      center,
      ringRadius,
      Paint()..color = AppColors.teal.withValues(alpha: 0.06),
    );
    canvas.drawCircle(
      center,
      ringRadius,
      Paint()
        ..color = AppColors.teal.withValues(alpha: 0.26)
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
    return oldDelegate.centerNormalized != centerNormalized;
  }
}
