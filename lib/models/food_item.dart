import 'package:flutter/material.dart';

/// Food categories aligned 1:1 with Django `FoodItem.models.FOOD_CATEGORIES`.
enum FoodCategory {
  fruit('FRUIT', 'Buah', Icons.apple_outlined, 5),
  vegetable('VEGETABLE', 'Sayuran', Icons.eco_outlined, 3),
  meat('MEAT', 'Daging', Icons.kebab_dining_outlined, 2),
  seafood('SEAFOOD', 'Seafood', Icons.set_meal_outlined, 2),
  dairy('DAIRY', 'Produk Susu', Icons.egg_alt_outlined, 5),
  grain('GRAIN', 'Biji & Roti', Icons.bakery_dining_outlined, 5),
  beverage('BEVERAGE', 'Minuman', Icons.local_drink_outlined, 5),
  snack('SNACK', 'Camilan', Icons.cookie_outlined, 7),
  other('OTHER', 'Lainnya', Icons.kitchen_outlined, 7);

  const FoodCategory(
    this.apiCode,
    this.label,
    this.icon,
    this.defaultShelfLifeDays,
  );

  final String apiCode;
  final String label;
  final IconData icon;
  final int defaultShelfLifeDays;

  /// Resolves an API code or display label (case-insensitive) to [FoodCategory].
  static FoodCategory fromApiCode(String? code) {
    final normalized = code?.trim().toUpperCase() ?? '';
    return switch (normalized) {
      'FRUIT' || 'BUAH' => FoodCategory.fruit,
      'VEGETABLE' || 'SAYURAN' => FoodCategory.vegetable,
      'MEAT' || 'DAGING' || 'LAUK' => FoodCategory.meat,
      'SEAFOOD' => FoodCategory.seafood,
      'DAIRY' || 'PRODUK SUSU' => FoodCategory.dairy,
      'GRAIN' || 'BIJI & ROTI' || 'ROTI' || 'NASI' => FoodCategory.grain,
      'BEVERAGE' || 'MINUMAN' => FoodCategory.beverage,
      'SNACK' || 'CAMILAN' => FoodCategory.snack,
      'OTHER' || 'LAINNYA' => FoodCategory.other,
      _ => FoodCategory.other,
    };
  }
}

/// Lifecycle status aligned with Django `FoodItem.models.FOOD_STATUSES`.
enum FoodStatus {
  stored('STORED', 'Tersimpan'),
  offered('OFFERED', 'Ditawarkan'),
  consumed('CONSUMED', 'Sudah habis');

  const FoodStatus(this.apiCode, this.label);

  final String apiCode;
  final String label;

  /// Resolves a backend status code (case-insensitive) to [FoodStatus].
  static FoodStatus fromApiCode(String? code) {
    return switch (code?.trim().toUpperCase()) {
      'OFFERED' => FoodStatus.offered,
      'CONSUMED' => FoodStatus.consumed,
      'STORED' => FoodStatus.stored,
      _ => FoodStatus.stored,
    };
  }
}

/// Server-equivalent expiration state from `FoodItem.expiration_state`.
enum ExpirationState {
  fresh('FRESH'),
  expiresToday('EXPIRES_TODAY'),
  expired('EXPIRED'),
  consumed('CONSUMED');

  const ExpirationState(this.apiCode);

  final String apiCode;
}

/// UI urgency classification for inventory badges and sorting.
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

/// Formats a date as ISO-8601 `YYYY-MM-DD` for Django DRF payloads.
String formatApiDate(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

/// Parses an ISO date or datetime string into a local date-only [DateTime].
DateTime parseDateOnly(dynamic value, {DateTime? fallback}) {
  final anchor = fallback ?? DateTime.now();
  if (value is DateTime) {
    return DateTime(value.year, value.month, value.day);
  }
  if (value is String && value.trim().isNotEmpty) {
    final parsed = DateTime.tryParse(value.trim());
    if (parsed != null) {
      return DateTime(parsed.year, parsed.month, parsed.day);
    }
  }
  return DateTime(anchor.year, anchor.month, anchor.day);
}

/// Parses an ISO timestamp string into [DateTime].
DateTime parseDateTime(dynamic value, {DateTime? fallback}) {
  if (value is DateTime) return value;
  if (value is String && value.trim().isNotEmpty) {
    final parsed = DateTime.tryParse(value.trim());
    if (parsed != null) return parsed;
  }
  return fallback ?? DateTime.now();
}

/// Exact port of `SharedPost/services.py:normalize_photo_url`.
///
/// Validates `http`/`https` scheme with a non-empty host and converts Google
/// Drive sharing URLs (`/file/d/<id>/...`, `/open?id=<id>`, `/uc?id=<id>`)
/// into direct thumbnail URLs (`https://drive.google.com/thumbnail?id=<id>&sz=w1000`).
String? normalizePhotoUrl(String? url) {
  if (url == null) return null;
  final trimmed = url.trim();
  if (trimmed.isEmpty) return null;

  final uri = Uri.tryParse(trimmed);
  if (uri == null) return null;

  final scheme = uri.scheme.toLowerCase();
  if ((scheme != 'http' && scheme != 'https') || uri.host.isEmpty) {
    return null;
  }

  if (uri.host.toLowerCase() != 'drive.google.com') {
    return trimmed;
  }

  String? fileId;
  final pathMatch = RegExp(r'^/file/d/([\w-]+)(?:/|$)').firstMatch(uri.path);
  if (pathMatch != null) {
    fileId = pathMatch.group(1);
  }
  if (uri.path == '/open' || uri.path == '/uc') {
    fileId = uri.queryParameters['id'];
  }

  if (fileId != null && RegExp(r'^[\w-]+$').hasMatch(fileId)) {
    return 'https://drive.google.com/thumbnail?id=$fileId&sz=w1000';
  }
  return trimmed;
}

/// Represents a tracked food item inside the user's home inventory.
class FoodItem {
  FoodItem({
    required this.id,
    this.ownerId = 1,
    required this.name,
    required this.category,
    required this.purchasedAt,
    DateTime? expiresAt,
    this.status = FoodStatus.stored,
    this.imageUrl = '',
    this.notes = '',
    this.isEstimated = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.referenceDate,
  })  : expiresAt = expiresAt ?? purchasedAt,
        createdAt = createdAt ?? purchasedAt,
        updatedAt = updatedAt ?? createdAt ?? purchasedAt;

  final String id;
  final int ownerId;
  final String name;
  final FoodCategory category;
  final DateTime purchasedAt;
  final DateTime expiresAt;
  final FoodStatus status;
  final String imageUrl;
  final String notes;
  final bool isEstimated;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Optional anchor date for deterministic relative status labels in demos/tests.
  final DateTime? referenceDate;

  String? get normalizedPhotoUrl => normalizePhotoUrl(imageUrl);

  bool get isShared => status == FoodStatus.offered;

  /// Server-aligned whole-day difference: `expiration_date - today`.
  int get daysUntilExpiration {
    final anchor = referenceDate ?? DateTime.now();
    final expiresDay = DateTime(expiresAt.year, expiresAt.month, expiresAt.day);
    final today = DateTime(anchor.year, anchor.month, anchor.day);
    return expiresDay.difference(today).inDays;
  }

  /// Compatibility alias for [daysUntilExpiration].
  int get daysRemaining => daysUntilExpiration;

  bool get isExpired => daysUntilExpiration < 0;

  ExpirationState get expirationState {
    if (status == FoodStatus.consumed) return ExpirationState.consumed;
    if (isExpired) return ExpirationState.expired;
    if (daysUntilExpiration == 0) return ExpirationState.expiresToday;
    return ExpirationState.fresh;
  }

  ExpiryUrgency get urgency {
    if (status == FoodStatus.consumed) return ExpiryUrgency.aman;
    final days = daysUntilExpiration;
    if (days <= 1) return ExpiryUrgency.bahaya;
    if (days <= 3) return ExpiryUrgency.mendesak;
    return ExpiryUrgency.aman;
  }

  /// Human-readable Indonesian expiry badge text, e.g. `Besok · perkiraan`.
  String get statusLabel {
    if (status == FoodStatus.consumed) return 'Sudah habis';
    final days = daysUntilExpiration;
    final suffix = isEstimated ? ' · perkiraan' : ' lagi';
    if (days < 0) return 'Lewat ${days.abs()} hari';
    if (days == 0) return isEstimated ? 'Hari ini · perkiraan' : 'Hari ini';
    if (days == 1) return isEstimated ? 'Besok · perkiraan' : 'Besok';
    return '$days hari$suffix';
  }

  String get purchasedLabel => formatIndonesianDate(purchasedAt);

  String get expiresLabel => formatIndonesianDate(expiresAt);

  factory FoodItem.fromJson(
    Map<String, dynamic> json, {
    DateTime? referenceDate,
  }) {
    final purchased = parseDateOnly(json['purchase_date']);
    final expires = parseDateOnly(json['expiration_date'], fallback: purchased);
    return FoodItem(
      id: json['id']?.toString() ?? '',
      ownerId: (json['owner'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      category: FoodCategory.fromApiCode(json['category']?.toString()),
      purchasedAt: purchased,
      expiresAt: expires,
      status: FoodStatus.fromApiCode(json['status']?.toString()),
      imageUrl: json['image_url']?.toString() ?? '',
      notes: json['notes']?.toString() ?? '',
      isEstimated: json['is_estimated'] as bool? ?? false,
      createdAt: parseDateTime(json['created_at'], fallback: purchased),
      updatedAt: parseDateTime(json['updated_at'], fallback: purchased),
      referenceDate: referenceDate,
    );
  }

  Map<String, dynamic> toCreateJson() {
    return <String, dynamic>{
      'name': name.trim(),
      'category': category.apiCode,
      'purchase_date': formatApiDate(purchasedAt),
      'expiration_date': formatApiDate(expiresAt),
      'image_url': imageUrl.trim(),
    };
  }

  FoodItem copyWith({
    String? id,
    int? ownerId,
    String? name,
    FoodCategory? category,
    DateTime? purchasedAt,
    DateTime? expiresAt,
    FoodStatus? status,
    String? imageUrl,
    String? notes,
    bool? isEstimated,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? referenceDate,
    bool clearReferenceDate = false,
  }) {
    return FoodItem(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      name: name ?? this.name,
      category: category ?? this.category,
      purchasedAt: purchasedAt ?? this.purchasedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      status: status ?? this.status,
      imageUrl: imageUrl ?? this.imageUrl,
      notes: notes ?? this.notes,
      isEstimated: isEstimated ?? this.isEstimated,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      referenceDate:
          clearReferenceDate ? null : (referenceDate ?? this.referenceDate),
    );
  }
}
