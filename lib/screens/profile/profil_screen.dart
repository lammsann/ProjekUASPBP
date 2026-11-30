import 'package:flutter/material.dart';

import '../../app_routes.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editorial_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';

/// Screen 12: User identity, neighborhood summary, and reminder preferences.
class ProfilScreen extends StatelessWidget {
  const ProfilScreen({
    super.key,
    required this.callbacks,
  });

  final TitikRouteCallbacks callbacks;

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final profile = state.profile;
    final activeOfferCount = state.myOffers.length;
    final canPop = Navigator.of(context).canPop();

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
                  'Identitas dan preferensi kontak untuk berbagi makanan.',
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
                              '${profile.username} · ${profile.joinedLabel}',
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
                        label: 'Diselamatkan: ${profile.savedCount}',
                        variant: StatusBadgeVariant.safe,
                        icon: Icons.eco_outlined,
                      ),
                      StatusBadge(
                        label: 'Dibagikan: ${profile.sharedCount}',
                        variant: StatusBadgeVariant.info,
                        icon: Icons.volunteer_activism_outlined,
                      ),
                      StatusBadge(
                        label: 'Aktif: $activeOfferCount',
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
                    label: 'Nama',
                    value: profile.displayName,
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Divider(height: 1),
                  ),
                  _AccountSummaryRow(
                    label: 'Area',
                    value: profile.area,
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Divider(height: 1),
                  ),
                  _AccountSummaryRow(
                    label: 'Kontak',
                    value: '${profile.contactLabel} · ${profile.whatsapp}',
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
            const SizedBox(height: AppSpacing.xl),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: callbacks.onOpenEditProfile,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Edit Profil'),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: callbacks.onOpenOnboarding,
                icon: const Icon(Icons.auto_stories_outlined, size: 18),
                label: const Text('Lihat Onboarding'),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  state.logout();
                  callbacks.onOpenLogin?.call();
                },
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Keluar'),
                style: OutlinedButton.styleFrom(
                  backgroundColor: AppColors.dangerBg,
                  foregroundColor: AppColors.dangerFg,
                  side: BorderSide(
                    color: AppColors.dangerFg.withValues(alpha: 0.25),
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
          width: 84,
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
