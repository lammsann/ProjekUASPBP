import 'package:flutter/material.dart';

/// Food categories supported across inventory and community sharing.
enum FoodCategory {
  sayuran('Sayuran', Icons.eco_outlined, 3),
  minuman('Minuman', Icons.local_drink_outlined, 5),
  roti('Roti', Icons.bakery_dining_outlined, 5),
  buah('Buah', Icons.apple_outlined, 5),
  nasi('Nasi', Icons.rice_bowl_outlined, 1),
  lauk('Lauk', Icons.set_meal_outlined, 2),
  lainnya('Lainnya', Icons.kitchen_outlined, 7);

  const FoodCategory(this.label, this.icon, this.defaultShelfLifeDays);

  final String label;
  final IconData icon;
  final int defaultShelfLifeDays;
}

/// Expiry urgency classification for inventory status badges and filtering.
enum ExpiryUrgency {
  aman('Aman'),
  mendesak('Mendesak'),
  bahaya('Bahaya'),
  tanpaTanggal('Tanpa tanggal');

  const ExpiryUrgency(this.label);

  final String label;
}

const List<String> _indonesianShortMonths = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// Formats a [DateTime] into concise Indonesian date format, e.g. `24 Sep 2026`.
String formatIndonesianDate(DateTime date) {
  final month = _indonesianShortMonths[date.month - 1];
  return '${date.day} $month ${date.year}';
}

/// Represents a tracked food item inside the user's home inventory.
class FoodItem {
  const FoodItem({
    required this.id,
    required this.name,
    required this.category,
    required this.purchasedAt,
    this.expiresAt,
    this.isEstimated = false,
    this.notes = '',
    this.isShared = false,
    this.referenceDate,
  });

  final String id;
  final String name;
  final FoodCategory category;
  final DateTime purchasedAt;
  final DateTime? expiresAt;
  final bool isEstimated;
  final String notes;
  final bool isShared;

  /// Optional anchor date for deterministic relative status labels in demo data.
  /// When null, [DateTime.now] is used.
  final DateTime? referenceDate;

  /// Whole-day difference between [expiresAt] and the active reference date.
  int? get daysRemaining {
    final target = expiresAt;
    if (target == null) return null;
    final anchor = referenceDate ?? DateTime.now();
    final targetDay = DateTime(target.year, target.month, target.day);
    final anchorDay = DateTime(anchor.year, anchor.month, anchor.day);
    return targetDay.difference(anchorDay).inDays;
  }

  ExpiryUrgency get urgency {
    final days = daysRemaining;
    if (days == null) return ExpiryUrgency.tanpaTanggal;
    if (days <= 1) return ExpiryUrgency.bahaya;
    if (days <= 3) return ExpiryUrgency.mendesak;
    return ExpiryUrgency.aman;
  }

  /// Human-readable Indonesian expiry badge text, e.g. `Besok · perkiraan`.
  String get statusLabel {
    final days = daysRemaining;
    if (days == null) return 'Tanpa tanggal';
    final suffix = isEstimated ? ' · perkiraan' : ' lagi';
    if (days < 0) return 'Lewat ${days.abs()} hari';
    if (days == 0) return isEstimated ? 'Hari ini · perkiraan' : 'Hari ini';
    if (days == 1) return isEstimated ? 'Besok · perkiraan' : 'Besok';
    return '$days hari$suffix';
  }

  /// Indonesian purchase date label, e.g. `24 Sep 2026`.
  String get purchasedLabel => formatIndonesianDate(purchasedAt);

  /// Optional formatted expiry date label, or `Perkiraan otomatis` if absent.
  String get expiresLabel =>
      expiresAt != null ? formatIndonesianDate(expiresAt!) : 'Belum ditentukan';

  FoodItem copyWith({
    String? id,
    String? name,
    FoodCategory? category,
    DateTime? purchasedAt,
    DateTime? expiresAt,
    bool clearExpiresAt = false,
    bool? isEstimated,
    String? notes,
    bool? isShared,
    DateTime? referenceDate,
    bool clearReferenceDate = false,
  }) {
    return FoodItem(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      purchasedAt: purchasedAt ?? this.purchasedAt,
      expiresAt: clearExpiresAt ? null : (expiresAt ?? this.expiresAt),
      isEstimated: isEstimated ?? this.isEstimated,
      notes: notes ?? this.notes,
      isShared: isShared ?? this.isShared,
      referenceDate:
          clearReferenceDate ? null : (referenceDate ?? this.referenceDate),
    );
  }
}
