import 'package:flutter/material.dart';

import '../../app_routes.dart';
import '../../models/food_offer.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/food_artwork.dart';
import '../../widgets/info_callout.dart';
import '../../widgets/status_badge.dart';
import 'buat_penawaran_screen.dart';

/// Detail view for a single food-sharing offer with metadata, privacy note, and claim/owner actions.
class DetailPenawaranScreen extends StatelessWidget {
  const DetailPenawaranScreen({
    super.key,
    required this.offerId,
    required this.onLihatLokasi,
    this.onEditOffer,
  });

  final String offerId;
  final OfferIdCallback onLihatLokasi;
  final FoodOfferCallback? onEditOffer;

  Future<void> _showClaimModal(BuildContext context, FoodOffer offer) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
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
                  offer.isClaimed
                      ? 'Hubungi penawar'
                      : 'Konfirmasi klaim penawaran',
                  style: AppTheme.editorialStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  offer.title,
                  style: AppTheme.bodyStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.tealDeep,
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
                      _ModalRow(
                        label: 'Penawar',
                        value: offer.ownerName,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _ModalRow(
                        label: 'Kontak',
                        value: offer.ownerContact,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _ModalRow(
                        label: 'Pengambilan',
                        value: offer.pickupInstruction,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _ModalRow(
                        label: 'Area umum',
                        value: offer.areaLabel,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  offer.isClaimed
                      ? 'Penawaran ini sudah Anda klaim. Sepakati titik temu melalui pesan.'
                      : 'Dengan mengklaim penawaran ini, Anda berkomitmen menghubungi penawar untuk mengambil makanan sebelum batas waktu.',
                  style: AppTheme.bodyStyle(
                    fontSize: 13,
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
                        child: const Text('Tutup'),
                      ),
                    ),
                    if (!offer.isClaimed) ...<Widget>[
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.of(sheetContext).pop(true),
                          child: const Text('Klaim sekarang'),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (confirmed == true && context.mounted) {
      AppStateScope.read(context).claimOffer(offer.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Penawaran diklaim. Hubungi ${offer.ownerName} untuk mengambil.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmDelete(BuildContext context, FoodOffer offer) async {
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
                  'Penawaran "${offer.title}" akan dihapus dari Papan Berbagi dan peta.',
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

    if (confirmed == true && context.mounted) {
      AppStateScope.read(context).deleteOffer(offer.id);
      Navigator.of(context).maybePop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Penawaran "${offer.title}" dihapus.'),
        ),
      );
    }
  }

  void _handleEdit(BuildContext context, FoodOffer offer) {
    if (onEditOffer != null) {
      onEditOffer!(offer);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BuatPenawaranScreen(initialOffer: offer),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final offer = appState.getOfferById(offerId);

    if (offer == null) {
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
                    'Penawaran tidak ditemukan',
                    textAlign: TextAlign.center,
                    style: AppTheme.editorialStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Penawaran ini mungkin sudah diambil atau dihapus oleh pemiliknya.',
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

    final heroBadge = offer.isPickedUp
        ? 'Sudah diambil'
        : offer.isClaimed
            ? 'Sudah diklaim'
            : offer.deadlineLabel;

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
                  height: 224,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(AppSpacing.radiusXl),
                  ),
                  badgeText: heroBadge,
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
                      if (offer.isPickedUp)
                        const StatusBadge(
                          label: 'Sudah diambil',
                          variant: StatusBadgeVariant.safe,
                          icon: Icons.check_circle_outline_rounded,
                        )
                      else if (offer.isClaimed)
                        const StatusBadge(
                          label: 'Sudah diklaim',
                          variant: StatusBadgeVariant.info,
                          icon: Icons.handshake_outlined,
                        ),
                      StatusBadge(
                        label: offer.isMine
                            ? '0 m (lokasi saya)'
                            : '${offer.distanceLabel} dari lokasi Anda',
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
                  const SizedBox(height: AppSpacing.sm),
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
                          icon: Icons.verified_outlined,
                          label: 'Kondisi',
                          value: offer.condition,
                        ),
                        const Divider(color: AppColors.divider),
                        _DetailMetadataRow(
                          icon: Icons.schedule_rounded,
                          label: 'Perkiraan batas',
                          value: offer.deadlineLabel,
                        ),
                        const Divider(color: AppColors.divider),
                        _DetailMetadataRow(
                          icon: Icons.place_outlined,
                          label: 'Area',
                          value: offer.areaLabel,
                        ),
                        const Divider(color: AppColors.divider),
                        _DetailMetadataRow(
                          icon: Icons.handshake_outlined,
                          label: 'Pengambilan',
                          value: offer.pickupInstruction,
                        ),
                        if (offer.isClaimed || offer.isMine) ...<Widget>[
                          const Divider(color: AppColors.divider),
                          _DetailMetadataRow(
                            icon: Icons.person_outline_rounded,
                            label: 'Penawar',
                            value: '${offer.ownerName} (${offer.ownerContact})',
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  InfoCallout(
                    title: 'Lokasi umum',
                    body:
                        'Titik di peta menunjukkan area umum, bukan alamat pribadi.',
                    icon: Icons.location_on_outlined,
                    tone: InfoCalloutTone.tealTint,
                    ctaLabel: 'Lihat lokasi',
                    onCtaPressed: () => onLihatLokasi(offer.id),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _DetailBottomBar(
        offer: offer,
        onClaimOrContact: () => _showClaimModal(context, offer),
        onMarkPickedUp: () {
          AppStateScope.read(context).markOfferPickedUp(offer.id);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content:
                  Text('Penawaran "${offer.title}" ditandai sudah diambil.'),
            ),
          );
        },
        onEdit: () => _handleEdit(context, offer),
        onDelete: () => _confirmDelete(context, offer),
      ),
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

class _ModalRow extends StatelessWidget {
  const _ModalRow({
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
          width: 96,
          child: Text(
            label,
            style: AppTheme.bodyStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.oliveDark,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            value,
            style: AppTheme.bodyStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailBottomBar extends StatelessWidget {
  const _DetailBottomBar({
    required this.offer,
    required this.onClaimOrContact,
    required this.onMarkPickedUp,
    required this.onEdit,
    required this.onDelete,
  });

  final FoodOffer offer;
  final VoidCallback onClaimOrContact;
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
                        onPressed: offer.isPickedUp ? null : onMarkPickedUp,
                        icon: const Icon(
                          Icons.check_circle_outline_rounded,
                          size: 18,
                        ),
                        label: Text(
                          offer.isPickedUp
                              ? 'Sudah Diambil'
                              : 'Tandai Sudah Diambil',
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: onEdit,
                            icon: const Icon(Icons.edit_outlined, size: 17),
                            label: const Text('Edit'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: TextButton.icon(
                            onPressed: onDelete,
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
              : Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onClaimOrContact,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: 14,
                          ),
                        ),
                        child: const Text(
                          'Hubungi Penawar',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: FilledButton(
                        onPressed: onClaimOrContact,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: 14,
                          ),
                        ),
                        child: Text(
                          offer.isClaimed
                              ? 'Sudah Diklaim'
                              : 'Klaim Penawaran',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
