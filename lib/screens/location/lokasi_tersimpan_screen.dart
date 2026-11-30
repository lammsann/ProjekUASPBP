import 'package:flutter/material.dart';

import '../../models/saved_location.dart';
import '../../services/api_client.dart';
import '../../services/nominatim_service.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/info_callout.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/titik_text_field.dart';

/// Screen for managing saved pickup/origin locations and Nominatim search.
class LokasiTersimpanScreen extends StatefulWidget {
  const LokasiTersimpanScreen({super.key});

  @override
  State<LokasiTersimpanScreen> createState() => _LokasiTersimpanScreenState();
}

class _LokasiTersimpanScreenState extends State<LokasiTersimpanScreen> {
  final Set<String> _inUseFromServer = <String>{};
  String? _busyLocationId;

  bool _isLocationInUse(AppState state, SavedLocation loc) {
    return _inUseFromServer.contains(loc.id) ||
        state.offers.any((offer) => offer.locationId == loc.id);
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.dangerFg : null,
        ),
      );
  }

  Future<void> _setDefault(AppState state, SavedLocation loc) async {
    setState(() => _busyLocationId = loc.id);
    try {
      await state.setDefaultLocation(loc.id);
      _showSnackBar('"${loc.areaName}" dijadikan lokasi bawaan peta.');
    } on ApiException catch (err) {
      _showSnackBar(err.message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _busyLocationId = null);
      }
    }
  }

  Future<void> _openLocationForm({SavedLocation? initialLocation}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
      ),
      builder: (sheetContext) => _LocationFormSheet(
        initialLocation: initialLocation,
        onInUseDetected: (id) {
          if (mounted) {
            setState(() => _inUseFromServer.add(id));
          }
        },
      ),
    );

    if (saved == true && mounted) {
      _showSnackBar(
        initialLocation == null
            ? 'Lokasi baru berhasil disimpan.'
            : 'Lokasi "${initialLocation.areaName}" berhasil diperbarui.',
      );
    }
  }

  Future<void> _confirmAndDelete(AppState state, SavedLocation loc) async {
    final confirmed = await showModalBottomSheet<bool>(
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
                  'Hapus lokasi?',
                  style: AppTheme.editorialStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Lokasi "${loc.areaName}" akan dihapus dari daftar lokasi tersimpanmu.',
                  style: AppTheme.bodyStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(sheetContext).pop(false),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(sheetContext).pop(true),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.dangerFg,
                          foregroundColor: AppColors.surface,
                        ),
                        child: const Text('Hapus'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busyLocationId = loc.id);
    try {
      await state.deleteLocation(loc.id);
      _showSnackBar('Lokasi "${loc.areaName}" dihapus.');
    } on ApiException catch (err) {
      if (err.isConflict || err.code == 'LOCATION_IN_USE') {
        setState(() => _inUseFromServer.add(loc.id));
      }
      _showSnackBar(err.message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _busyLocationId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final locations = state.locations;
    final defaultLocId = state.profile.defaultLocationId;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Lokasi Tersimpan'),
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          color: AppColors.teal,
          onRefresh: () => state.refreshLocations(),
          child: ListView(
            padding: AppSpacing.pagePadding.copyWith(bottom: AppSpacing.xxxl),
            children: <Widget>[
              SectionHeader(
                title: 'Lokasi Tersimpan',
                subtitle:
                    'Atur lokasi pengambilan makanan dan titik bawaan untuk peta serta filter jarak.',
                trailing: FilledButton.icon(
                  onPressed: () => _openLocationForm(),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 8,
                    ),
                  ),
                  icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                  label: const Text('Tambah'),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const InfoCallout(
                title: 'Privasi koordinat terjaga',
                body:
                    'Koordinat lengkap hanya disimpan untuk akunmu. Di peta publik, koordinat otomatis dibulatkan ke 3 angka desimal (~110 m).',
                icon: Icons.shield_outlined,
                tone: InfoCalloutTone.tealTint,
              ),
              const SizedBox(height: AppSpacing.lg),
              if (locations.isEmpty)
                EditorialCard(
                  child: Column(
                    children: <Widget>[
                      const Icon(
                        Icons.location_off_outlined,
                        size: 40,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Belum ada lokasi tersimpan',
                        textAlign: TextAlign.center,
                        style: AppTheme.editorialStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Tambahkan lokasi kos atau titik temu agar kamu dapat berbagi makanan dan memfilter jarak terdekat.',
                        textAlign: TextAlign.center,
                        style: AppTheme.bodyStyle(
                          fontSize: 13.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      FilledButton.icon(
                        onPressed: () => _openLocationForm(),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Tambah Lokasi Pertama'),
                      ),
                    ],
                  ),
                )
              else
                ...locations.map((loc) {
                  final isDefault = loc.id == defaultLocId;
                  final inUse = _isLocationInUse(state, loc);
                  final isBusy = _busyLocationId == loc.id;
                  final (pubLat, pubLon) = loc.publicLatLon;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: EditorialCard(
                      highlighted: isDefault,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              if (isDefault)
                                const StatusBadge(
                                  label: 'Lokasi bawaan',
                                  variant: StatusBadgeVariant.owner,
                                  icon: Icons.star_rounded,
                                  compact: true,
                                ),
                              if (inUse)
                                const StatusBadge(
                                  label: 'Dipakai di penawaran',
                                  variant: StatusBadgeVariant.warning,
                                  icon: Icons.lock_outline_rounded,
                                  compact: true,
                                ),
                            ],
                          ),
                          if (isDefault || inUse)
                            const SizedBox(height: AppSpacing.sm),
                          Text(
                            loc.areaName,
                            style: AppTheme.editorialStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Koordinat: ${loc.latitude.toStringAsFixed(6)}, ${loc.longitude.toStringAsFixed(6)}',
                            style: AppTheme.bodyStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Publik (3 desimal): ${pubLat.toStringAsFixed(3)}, ${pubLon.toStringAsFixed(3)}',
                            style: AppTheme.bodyStyle(
                              fontSize: 12,
                              color: AppColors.teal,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          const Divider(color: AppColors.divider),
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: <Widget>[
                              if (!isDefault)
                                OutlinedButton.icon(
                                  onPressed: isBusy
                                      ? null
                                      : () => _setDefault(state, loc),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 38),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.md,
                                      vertical: 8,
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.my_location_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Jadikan Bawaan'),
                                ),
                              OutlinedButton.icon(
                                onPressed: isBusy
                                    ? null
                                    : () => _openLocationForm(
                                          initialLocation: loc,
                                        ),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 38),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                    vertical: 8,
                                  ),
                                ),
                                icon: const Icon(Icons.edit_outlined, size: 16),
                                label: const Text('Edit'),
                              ),
                              TextButton.icon(
                                onPressed: isBusy
                                    ? null
                                    : () => _confirmAndDelete(state, loc),
                                style: TextButton.styleFrom(
                                  backgroundColor: AppColors.dangerBg,
                                  foregroundColor: AppColors.dangerFg,
                                  minimumSize: const Size(0, 38),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                    vertical: 8,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 16,
                                ),
                                label: const Text('Hapus'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}

class _LocationFormSheet extends StatefulWidget {
  const _LocationFormSheet({
    this.initialLocation,
    required this.onInUseDetected,
  });

  final SavedLocation? initialLocation;
  final ValueChanged<String> onInUseDetected;

  @override
  State<_LocationFormSheet> createState() => _LocationFormSheetState();
}

class _LocationFormSheetState extends State<_LocationFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _searchController;
  late final TextEditingController _areaNameController;
  late final TextEditingController _latController;
  late final TextEditingController _lonController;

  bool _makeDefault = false;
  bool _isSearching = false;
  bool _isSubmitting = false;
  bool _initialized = false;

  String? _searchError;
  String? _formError;
  String? _candidateNotice;
  List<GeocodingCandidate> _candidates = const <GeocodingCandidate>[];

  bool get _isEditing => widget.initialLocation != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialLocation;
    _searchController = TextEditingController();
    _areaNameController = TextEditingController(text: initial?.areaName ?? '');
    _latController = TextEditingController(
      text: initial != null ? initial.latitude.toStringAsFixed(6) : '',
    );
    _lonController = TextEditingController(
      text: initial != null ? initial.longitude.toStringAsFixed(6) : '',
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final state = AppStateScope.read(context);
    if (_isEditing) {
      _makeDefault =
          widget.initialLocation!.id == state.profile.defaultLocationId;
    } else {
      _makeDefault = state.locations.isEmpty || state.defaultLocation == null;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _areaNameController.dispose();
    _latController.dispose();
    _lonController.dispose();
    super.dispose();
  }

  Future<void> _searchArea() async {
    final query = _searchController.text.trim();
    if (query.length < 3) {
      setState(() {
        _searchError = 'Kata kunci pencarian minimal 3 karakter.';
        _candidates = const <GeocodingCandidate>[];
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _searchError = null;
      _candidateNotice = null;
    });

    try {
      final results = await AppStateScope.read(context).searchAddress(query);
      if (!mounted) return;
      setState(() {
        _candidates = results;
        if (results.isEmpty) {
          _searchError =
              'Area tidak ditemukan. Coba kata kunci lain atau isi koordinat manual.';
        }
      });
    } on GeocodingException catch (err) {
      if (!mounted) return;
      setState(() {
        _searchError = err.message;
        _candidates = const <GeocodingCandidate>[];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _searchError = 'Gagal mencari lokasi. Coba lagi sebentar.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSearching = false);
      }
    }
  }

  void _applyCandidate(GeocodingCandidate candidate) {
    setState(() {
      _areaNameController.text = candidate.areaName;
      _latController.text = candidate.latitude.toStringAsFixed(6);
      _lonController.text = candidate.longitude.toStringAsFixed(6);
      _candidateNotice =
          'Kolom diisi dari hasil "${candidate.areaName}". Periksa lalu ketuk Simpan lokasi.';
      _formError = null;
    });
  }

  String? _validateCoordinate(
    String? raw, {
    required String label,
    required double min,
    required double max,
  }) {
    final normalized = raw?.trim().replaceAll(',', '.') ?? '';
    if (normalized.isEmpty) {
      return '$label wajib diisi.';
    }
    final parsed = double.tryParse(normalized);
    if (parsed == null || !parsed.isFinite) {
      return '$label harus berupa angka valid.';
    }
    if (parsed < min || parsed > max) {
      return '$label harus antara ${min.toInt()} dan ${max.toInt()}.';
    }
    final dotIdx = normalized.indexOf('.');
    if (dotIdx != -1) {
      final decimals = normalized.substring(dotIdx + 1);
      if (decimals.length > 6) {
        return '$label maksimal 6 angka di belakang koma.';
      }
    }
    return null;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final areaName = _areaNameController.text.trim();
    final lat =
        double.parse(_latController.text.trim().replaceAll(',', '.'));
    final lon =
        double.parse(_lonController.text.trim().replaceAll(',', '.'));

    setState(() {
      _isSubmitting = true;
      _formError = null;
    });

    final state = AppStateScope.read(context);
    try {
      if (_isEditing) {
        await state.updateLocation(
          widget.initialLocation!.id,
          areaName: areaName,
          latitude: lat,
          longitude: lon,
          makeDefault: _makeDefault,
        );
      } else {
        await state.createLocation(
          areaName: areaName,
          latitude: lat,
          longitude: lon,
          makeDefault: _makeDefault,
        );
      }
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on ApiException catch (err) {
      if (_isEditing && (err.isConflict || err.code == 'LOCATION_IN_USE')) {
        widget.onInUseDetected(widget.initialLocation!.id);
      }
      if (!mounted) return;
      setState(() => _formError = err.message);
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.xl,
          AppSpacing.xl + bottomInset,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        _isEditing ? 'Edit Lokasi' : 'Tambah Lokasi Baru',
                        style: AppTheme.editorialStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      onPressed: () => Navigator.of(context).pop(false),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Cari area via OpenStreetMap atau masukkan koordinat secara manual.',
                  style: AppTheme.bodyStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Pencarian Lokasi (Nominatim)',
                  style: AppTheme.bodyStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _searchArea(),
                        style: AppTheme.bodyStyle(fontSize: 14.5),
                        decoration: const InputDecoration(
                          hintText: 'Contoh: Kukusan, Beji, Margonda',
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            size: 20,
                            color: AppColors.teal,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    FilledButton.tonal(
                      onPressed: _isSearching ? null : _searchArea,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                      ),
                      child: _isSearching
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Cari Area'),
                    ),
                  ],
                ),
                if (_searchError != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    _searchError!,
                    style: AppTheme.bodyStyle(
                      fontSize: 12.5,
                      color: AppColors.dangerFg,
                    ),
                  ),
                ],
                if (_candidates.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Material(
                    color: AppColors.canvas,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      side: const BorderSide(color: AppColors.border),
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 180),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _candidates.length,
                        separatorBuilder: (_, _) =>
                            const Divider(height: 1, color: AppColors.divider),
                        itemBuilder: (context, index) {
                          final candidate = _candidates[index];
                          return ListTile(
                            dense: true,
                            leading: const Icon(
                              Icons.place_outlined,
                              color: AppColors.teal,
                              size: 18,
                            ),
                            title: Text(
                              candidate.areaName,
                              style: AppTheme.bodyStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              candidate.displayName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.bodyStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            onTap: () => _applyCandidate(candidate),
                          );
                        },
                      ),
                    ),
                  ),
                ],
                if (_candidateNotice != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.tealTint,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                    child: Text(
                      _candidateNotice!,
                      style: AppTheme.bodyStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.tealDark,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                TitikTextField(
                  label: 'Nama area',
                  controller: _areaNameController,
                  hintText: 'Contoh: Kos Kukusan atau Rumah Beji',
                  helperText: 'Wajib diisi, maksimal 100 karakter.',
                  textInputAction: TextInputAction.next,
                  validator: (value) {
                    final clean = value?.trim() ?? '';
                    if (clean.isEmpty) {
                      return 'Nama area wajib diisi.';
                    }
                    if (clean.length > 100) {
                      return 'Nama area maksimal 100 karakter.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: TitikTextField(
                        label: 'Latitude',
                        controller: _latController,
                        hintText: '-6.361234',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        textInputAction: TextInputAction.next,
                        validator: (v) => _validateCoordinate(
                          v,
                          label: 'Latitude',
                          min: -90,
                          max: 90,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: TitikTextField(
                        label: 'Longitude',
                        controller: _lonController,
                        hintText: '106.821234',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        textInputAction: TextInputAction.done,
                        validator: (v) => _validateCoordinate(
                          v,
                          label: 'Longitude',
                          min: -180,
                          max: 180,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                CheckboxListTile(
                  value: _makeDefault,
                  onChanged: (val) =>
                      setState(() => _makeDefault = val ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.teal,
                  title: Text(
                    'Jadikan lokasi bawaan peta',
                    style: AppTheme.bodyStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (_formError != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.dangerBg,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    child: Text(
                      _formError!,
                      style: AppTheme.bodyStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.dangerFg,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _isSubmitting ? null : _submit,
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.surface,
                            ),
                          )
                        : const Icon(Icons.save_outlined, size: 18),
                    label: const Text('Simpan lokasi'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
