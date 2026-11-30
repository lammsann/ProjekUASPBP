import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_routes.dart';
import '../../models/donor_contact.dart';
import '../../models/food_offer.dart';
import '../../services/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/food_artwork.dart';
import '../../widgets/info_callout.dart';
import '../../widgets/status_badge.dart';
import 'buat_penawaran_screen.dart';

/// Detail view for a single food-sharing offer with metadata, privacy note,
/// DonorContact modal sheet, and owner lifecycle actions.
class DetailPenawaranScreen extends StatefulWidget {
  const DetailPenawaranScreen({
    super.key,
    required this.offerId,
    required this.onLihatLokasi,
    this.onEditOffer,
  });

  final String offerId;
  final OfferIdCallback onLihatLokasi;
  final FoodOfferCallback? onEditOffer;

  @override
  State<DetailPenawaranScreen> createState() => _DetailPenawaranScreenState();
}

class _DetailPenawaranScreenState extends State<DetailPenawaranScreen> {
  bool _isLoadingContact = false;
  bool _isMutating = false;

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

  Future<void> _openDonorContactSheet(FoodOffer offer) async {
    setState(() => _isLoadingContact = true);
    try {
      final contact =
          await AppStateScope.read(context).getDonorContact(offer.ownerId);
      if (!mounted) return;
      setState(() => _isLoadingContact = false);
      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: AppColors.surface,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSpacing.radiusXl),
          ),
        ),
        builder: (sheetContext) => DonorContactModalSheet(
          offerTitle: offer.title,
          areaLabel: offer.areaLabel,
          contact: contact,
        ),
      );
    } on ApiException catch (err) {
      _showSnackBar(err.message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _isLoadingContact = false);
      }
    }
  }

  Future<void> _handleCompleteOffer(FoodOffer offer) async {
    setState(() => _isMutating = true);
    try {
      await AppStateScope.read(context).completeOffer(offer.id);
      if (!mounted) return;
      _showSnackBar('Penawaran "${offer.title}" ditandai sudah diambil.');
      Navigator.of(context).maybePop();
    } on ApiException catch (err) {
      _showSnackBar(err.message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _isMutating = false);
      }
    }
  }

  Future<void> _confirmDelete(FoodOffer offer) async {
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
                  'Hapus penawaran?',
                  style: AppTheme.editorialStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Penawaran "${offer.title}" akan dihapus dari Papan Berbagi dan status makanan dikembalikan menjadi Tersimpan.',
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

    setState(() => _isMutating = true);
    try {
      await AppStateScope.read(context).deleteOffer(offer.id);
      if (!mounted) return;
      _showSnackBar('Penawaran "${offer.title}" dihapus.');
      Navigator.of(context).maybePop();
    } on ApiException catch (err) {
      _showSnackBar(err.message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _isMutating = false);
      }
    }
  }

  void _handleEdit(FoodOffer offer) {
    if (widget.onEditOffer != null) {
      widget.onEditOffer!(offer);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BuatPenawaranScreen(initialOffer: offer),
      ),
    );
  }

  String _formatPostedBy(FoodOffer offer) {
    final raw = offer.ownerUsername.trim().isNotEmpty
        ? offer.ownerUsername.trim()
        : offer.ownerName.trim();
    final handle = raw.startsWith('@') ? raw : '@$raw';
    return 'Diposting oleh $handle';
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final offer = appState.getOfferById(widget.offerId);
    final isUnavailable = offer == null || !offer.isActive || offer.isExpired;

    if (isUnavailable) {
      return Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(title: const Text('Detail Penawaran')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: EditorialCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    Icons.inventory_2_outlined,
                    size: 40,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Penawaran tidak tersedia',
                    textAlign: TextAlign.center,
                    style: AppTheme.editorialStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    offer == null
                        ? 'Penawaran ini mungkin sudah diambil atau dihapus oleh pemiliknya.'
                        : 'Penawaran ini sudah tidak aktif atau melewati perkiraan tanggal kedaluwarsa.',
                    textAlign: TextAlign.center,
                    style: AppTheme.bodyStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: const Text('Kembali'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final distanceBadge = offer.distanceKm != null
        ? '${offer.distanceLabel} dari lokasi bawaan'
        : offer.areaLabel;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xxxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Stack(
              children: <Widget>[
                FoodArtwork(
                  category: offer.category,
                  photoUrl: offer.normalizedPhotoUrl,
                  height: 224,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(AppSpacing.radiusXl),
                  ),
                  badgeText: offer.deadlineLabel,
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Material(
                        color: AppColors.surface.withValues(alpha: 0.92),
                        shape: const CircleBorder(),
                        elevation: 1,
                        shadowColor: AppColors.shadow,
                        child: IconButton(
                          tooltip: 'Kembali',
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: AppColors.tealDeep,
                          ),
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.xl,
                AppSpacing.xl,
                AppSpacing.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      if (offer.isMine)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.lime,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusPill),
                          ),
                          child: Text(
                            'Penawaran Saya',
                            style: AppTheme.bodyStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.tealDeep,
                            ),
                          ),
                        ),
                      StatusBadge(
                        label: offer.category.label,
                        variant: StatusBadgeVariant.info,
                        icon: offer.category.icon,
                      ),
                      StatusBadge(
                        label: distanceBadge,
                        variant: StatusBadgeVariant.neutral,
                        icon: Icons.near_me_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    offer.title,
                    style: AppTheme.editorialStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    _formatPostedBy(offer),
                    style: AppTheme.bodyStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.teal,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    offer.description,
                    style: AppTheme.bodyStyle(
                      fontSize: 15,
                      color: AppColors.textSecondary,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  EditorialCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.md,
                    ),
                    child: Column(
                      children: <Widget>[
                        _DetailMetadataRow(
                          icon: Icons.place_outlined,
                          label: 'Area',
                          value: offer.distanceKm != null
                              ? '${offer.areaLabel} (${offer.distanceLabel})'
                              : offer.areaLabel,
                        ),
                        const Divider(color: AppColors.divider),
                        _DetailMetadataRow(
                          icon: Icons.schedule_rounded,
                          label: 'Perkiraan batas',
                          value: offer.deadlineLabel,
                        ),
                        const Divider(color: AppColors.divider),
                        _DetailMetadataRow(
                          icon: Icons.handshake_outlined,
                          label: 'Petunjuk pengambilan',
                          value: offer.pickupInstruction,
                        ),
                        const Divider(color: AppColors.divider),
                        _DetailMetadataRow(
                          icon: Icons.person_outline_rounded,
                          label: 'Donor',
                          value: _formatPostedBy(offer),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  InfoCallout(
                    title: 'Lokasi umum',
                    body:
                        'Titik di peta menunjukkan area umum yang dibulatkan ke 3 desimal, bukan alamat pribadi.',
                    icon: Icons.location_on_outlined,
                    tone: InfoCalloutTone.tealTint,
                    ctaLabel: 'Lihat lokasi',
                    onCtaPressed: () => widget.onLihatLokasi(offer.id),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _DetailBottomBar(
        offer: offer,
        isLoadingContact: _isLoadingContact,
        isMutating: _isMutating,
        onContactDonor: () => _openDonorContactSheet(offer),
        onMarkPickedUp: () => _handleCompleteOffer(offer),
        onEdit: () => _handleEdit(offer),
        onDelete: () => _confirmDelete(offer),
      ),
    );
  }
}

/// Privacy-scoped donor contact bottom sheet matching `DonorContactView`.
/// Displays ONLY `username`, `whatsappNumber`, and `lineId`.
class DonorContactModalSheet extends StatelessWidget {
  const DonorContactModalSheet({
    super.key,
    required this.offerTitle,
    required this.areaLabel,
    required this.contact,
  });

  final String offerTitle;
  final String areaLabel;
  final DonorContact contact;

  Future<void> _copyValue(
    BuildContext context, {
    required String label,
    required String value,
  }) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('$label disalin: $value')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final handle = contact.username.startsWith('@')
        ? contact.username
        : '@${contact.username}';
    final waUrl = contact.whatsappUrl;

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
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Kontak Donor',
                    style: AppTheme.editorialStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            Text(
              '$offerTitle · $areaLabel',
              style: AppTheme.bodyStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.teal,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.olive,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _ContactRow(
                    icon: Icons.person_outline_rounded,
                    label: 'Username',
                    value: handle,
                  ),
                  if (contact.whatsappNumber.trim().isNotEmpty) ...<Widget>[
                    const Divider(height: AppSpacing.lg, color: AppColors.border),
                    _ContactRow(
                      icon: Icons.chat_outlined,
                      label: 'WhatsApp',
                      value: contact.whatsappNumber.trim(),
                      subValue: waUrl,
                      onCopy: () => _copyValue(
                        context,
                        label: 'Tautan WhatsApp',
                        value: waUrl ?? contact.whatsappNumber.trim(),
                      ),
                    ),
                  ],
                  if (contact.lineId.trim().isNotEmpty) ...<Widget>[
                    const Divider(height: AppSpacing.lg, color: AppColors.border),
                    _ContactRow(
                      icon: Icons.alternate_email_rounded,
                      label: 'LINE ID',
                      value: contact.lineId.trim(),
                      onCopy: () => _copyValue(
                        context,
                        label: 'LINE ID',
                        value: contact.lineId.trim(),
                      ),
                    ),
                  ],
                  if (!contact.hasAnyContact) ...<Widget>[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Donor belum mencantumkan nomor WhatsApp atau LINE ID di profilnya.',
                      style: AppTheme.bodyStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Demi privasi, hanya username dan kontak sosial donor yang ditampilkan. Sepakati titik temu sebelum berangkat.',
              style: AppTheme.bodyStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Tutup'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.icon,
    required this.label,
    required this.value,
    this.subValue,
    this.onCopy,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? subValue;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 18, color: AppColors.oliveDark),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: AppTheme.bodyStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.oliveDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: AppTheme.bodyStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              if (subValue != null) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  subValue!,
                  style: AppTheme.bodyStyle(
                    fontSize: 12,
                    color: AppColors.tealDark,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (onCopy != null)
          IconButton(
            tooltip: 'Salin $label',
            onPressed: onCopy,
            icon: const Icon(
              Icons.copy_rounded,
              size: 18,
              color: AppColors.tealDark,
            ),
          ),
      ],
    );
  }
}

class _DetailMetadataRow extends StatelessWidget {
  const _DetailMetadataRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: AppColors.teal),
          const SizedBox(width: AppSpacing.md),
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: AppTheme.bodyStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              value,
              style: AppTheme.bodyStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailBottomBar extends StatelessWidget {
  const _DetailBottomBar({
    required this.offer,
    required this.isLoadingContact,
    required this.isMutating,
    required this.onContactDonor,
    required this.onMarkPickedUp,
    required this.onEdit,
    required this.onDelete,
  });

  final FoodOffer offer;
  final bool isLoadingContact;
  final bool isMutating;
  final VoidCallback onContactDonor;
  final VoidCallback onMarkPickedUp;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.md,
            AppSpacing.xl,
            AppSpacing.md,
          ),
          child: offer.isMine
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed:
                            (isMutating || !offer.isActive) ? null : onMarkPickedUp,
                        icon: isMutating
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.surface,
                                ),
                              )
                            : const Icon(
                                Icons.check_circle_outline_rounded,
                                size: 18,
                              ),
                        label: const Text('Tandai Sudah Diambil'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: isMutating ? null : onEdit,
                            icon: const Icon(Icons.edit_outlined, size: 17),
                            label: const Text('Edit'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: TextButton.icon(
                            onPressed: isMutating ? null : onDelete,
                            style: TextButton.styleFrom(
                              backgroundColor: AppColors.dangerBg,
                              foregroundColor: AppColors.dangerFg,
                              minimumSize: const Size(0, 48),
                            ),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 17,
                            ),
                            label: const Text('Hapus'),
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              : SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: isLoadingContact ? null : onContactDonor,
                    icon: isLoadingContact
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.surface,
                            ),
                          )
                        : const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                    label: const Text('Hubungi Donor'),
                  ),
                ),
        ),
      ),
    );
  }
}
