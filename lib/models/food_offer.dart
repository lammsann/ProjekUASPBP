import 'food_item.dart';
import 'saved_location.dart';

/// Represents a community food-sharing offer aligned with `SharedPostSerializer`.
class FoodOffer {
  FoodOffer({
    required this.id,
    this.pinNumber = 1,
    required this.foodItemId,
    required this.title,
    this.category = FoodCategory.other,
    required this.expirationDate,
    this.ownerId = 0,
    this.ownerUsername = '',
    this.locationId = '',
    required this.areaLabel,
    this.latitude = -6.366,
    this.longitude = 106.818,
    required this.description,
    this.imageUrl = '',
    this.isActive = true,
    this.isMine = false,
    this.distanceKm,
    String? distanceLabel,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.condition = '',
    this.referenceDate,
  })  : distanceLabel = distanceLabel ??
            (distanceKm != null ? formatDistance(distanceKm) : areaLabel),
        createdAt = createdAt ?? expirationDate,
        updatedAt = updatedAt ?? createdAt ?? expirationDate;

  final String id;
  final int pinNumber;
  final String foodItemId;
  final String title;
  final FoodCategory category;
  final DateTime expirationDate;
  final int ownerId;
  final String ownerUsername;
  final String locationId;
  final String areaLabel;
  final double latitude;
  final double longitude;
  final String description;
  final String imageUrl;
  final bool isActive;
  final bool isMine;
  final double? distanceKm;
  final String distanceLabel;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String condition;
  final DateTime? referenceDate;

  String get pickupInstruction => description;

  String? get normalizedPhotoUrl => normalizePhotoUrl(imageUrl);

  String get ownerName =>
      ownerUsername.isNotEmpty ? ownerUsername : 'Tetangga Sekitar';

  int get daysUntilExpiration {
    final anchor = referenceDate ?? DateTime.now();
    final target = DateTime(
      expirationDate.year,
      expirationDate.month,
      expirationDate.day,
    );
    final today = DateTime(anchor.year, anchor.month, anchor.day);
    return target.difference(today).inDays;
  }

  bool get isExpired => daysUntilExpiration < 0;

  String get deadlineLabel {
    final days = daysUntilExpiration;
    if (days < 0) return 'Lewat ${days.abs()} hari';
    if (days == 0) return 'Hari ini';
    if (days == 1) return 'Besok';
    return '$days hari lagi (${formatIndonesianDate(expirationDate)})';
  }

  factory FoodOffer.fromJson(
    Map<String, dynamic> json, {
    int? currentUserId,
    int pinNumber = 1,
    FoodCategory? category,
    String? imageUrl,
    double? latitude,
    double? longitude,
    String? ownerUsername,
    double? distanceKm,
    DateTime? referenceDate,
  }) {
    final ownerId = (json['owner'] as num?)?.toInt() ?? 0;
    final expDate = parseDateOnly(json['expiration_date']);
    final created = parseDateTime(json['created_at'], fallback: expDate);
    final updated = parseDateTime(json['updated_at'], fallback: created);
    final resolvedArea = json['area_name']?.toString() ?? '';
    final resolvedDist = distanceKm ??
        (json['distance_km'] is num
            ? (json['distance_km'] as num).toDouble()
            : null);

    return FoodOffer(
      id: json['id']?.toString() ?? '',
      pinNumber: pinNumber,
      foodItemId: json['food_item']?.toString() ?? '',
      title: json['food_name']?.toString() ?? json['title']?.toString() ?? '',
      category: category ??
          FoodCategory.fromApiCode(json['category']?.toString()),
      expirationDate: expDate,
      ownerId: ownerId,
      ownerUsername:
          ownerUsername ?? json['owner_username']?.toString() ?? '',
      locationId: json['location']?.toString() ?? '',
      areaLabel: resolvedArea,
      latitude: latitude ??
          (json['latitude'] is num
              ? (json['latitude'] as num).toDouble()
              : double.tryParse(json['latitude']?.toString() ?? '') ?? -6.366),
      longitude: longitude ??
          (json['longitude'] is num
              ? (json['longitude'] as num).toDouble()
              : double.tryParse(json['longitude']?.toString() ?? '') ??
                  106.818),
      description: json['description']?.toString() ?? '',
      imageUrl: imageUrl ?? json['image_url']?.toString() ?? '',
      isActive: json['is_active'] as bool? ?? true,
      isMine: currentUserId != null && ownerId == currentUserId,
      distanceKm: resolvedDist,
      distanceLabel:
          resolvedDist != null ? formatDistance(resolvedDist) : resolvedArea,
      createdAt: created,
      updatedAt: updated,
      condition: json['condition']?.toString() ?? '',
      referenceDate: referenceDate,
    );
  }

  FoodOffer copyWith({
    String? id,
    int? pinNumber,
    String? foodItemId,
    String? title,
    FoodCategory? category,
    DateTime? expirationDate,
    int? ownerId,
    String? ownerUsername,
    String? locationId,
    String? areaLabel,
    double? latitude,
    double? longitude,
    String? description,
    String? imageUrl,
    bool? isActive,
    bool? isMine,
    double? distanceKm,
    bool clearDistanceKm = false,
    String? distanceLabel,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? condition,
    DateTime? referenceDate,
  }) {
    final nextDistanceKm =
        clearDistanceKm ? null : (distanceKm ?? this.distanceKm);
    final nextArea = areaLabel ?? this.areaLabel;
    return FoodOffer(
      id: id ?? this.id,
      pinNumber: pinNumber ?? this.pinNumber,
      foodItemId: foodItemId ?? this.foodItemId,
      title: title ?? this.title,
      category: category ?? this.category,
      expirationDate: expirationDate ?? this.expirationDate,
      ownerId: ownerId ?? this.ownerId,
      ownerUsername: ownerUsername ?? this.ownerUsername,
      locationId: locationId ?? this.locationId,
      areaLabel: nextArea,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      isActive: isActive ?? this.isActive,
      isMine: isMine ?? this.isMine,
      distanceKm: nextDistanceKm,
      distanceLabel: distanceLabel ??
          (nextDistanceKm != null ? formatDistance(nextDistanceKm) : nextArea),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      condition: condition ?? this.condition,
      referenceDate: referenceDate ?? this.referenceDate,
    );
  }
}
