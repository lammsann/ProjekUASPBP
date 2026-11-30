import 'dart:math' as math;

import 'food_item.dart';

/// Mean Earth radius in kilometers matching `Location/services.py:EARTH_RADIUS_KM`.
const double earthRadiusKm = 6371.0088;

double _roundHalfUp3(double value) {
  final scaledMicro = (value.abs() * 1000000).round();
  final wholeMillis = scaledMicro ~/ 1000;
  final remainder = scaledMicro % 1000;
  final roundedMillis = remainder >= 500 ? wholeMillis + 1 : wholeMillis;
  final signed = value < 0 ? -roundedMillis : roundedMillis;
  return signed / 1000.0;
}

/// Rounds coordinates half-up to 3 decimal places (`0.001`) matching
/// `SharedPost/services.py:public_coordinates`.
(double lat, double lon) publicCoordinates(double lat, double lon) {
  return (_roundHalfUp3(lat), _roundHalfUp3(lon));
}

/// Haversine distance in kilometers matching `Location/services.py:distance_km`.
double distanceKm(double lat1, double lon1, double lat2, double lon2) {
  double toRad(double deg) => deg * (math.pi / 180.0);
  final rLat1 = toRad(lat1);
  final rLon1 = toRad(lon1);
  final rLat2 = toRad(lat2);
  final rLon2 = toRad(lon2);
  final dLat = (rLat2 - rLat1) / 2.0;
  final dLon = (rLon2 - rLon1) / 2.0;
  final a = math.pow(math.sin(dLat), 2).toDouble() +
      math.cos(rLat1) *
          math.cos(rLat2) *
          math.pow(math.sin(dLon), 2).toDouble();
  final clamped = a.clamp(0.0, 1.0);
  return 2.0 * earthRadiusKm * math.asin(math.sqrt(clamped));
}

/// Formats a distance in km into Indonesian display text matching `format_distance`.
String formatDistance(double km) {
  if (km < 1.0) {
    return '${(km * 1000).round()} m';
  }
  return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
}

double _parseCoordinate(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? 0.0;
  return 0.0;
}

/// Private saved pickup/origin location owned by a user (`/api/locations/`).
class SavedLocation {
  const SavedLocation({
    required this.id,
    this.ownerId = 1,
    required this.areaName,
    required this.latitude,
    required this.longitude,
  });

  final String id;
  final int ownerId;
  final String areaName;
  final double latitude;
  final double longitude;

  (double lat, double lon) get publicLatLon =>
      publicCoordinates(latitude, longitude);

  factory SavedLocation.fromJson(Map<String, dynamic> json) {
    return SavedLocation(
      id: json['id']?.toString() ?? '',
      ownerId: (json['owner'] as num?)?.toInt() ?? 0,
      areaName: json['area_name']?.toString() ?? '',
      latitude: _parseCoordinate(json['latitude']),
      longitude: _parseCoordinate(json['longitude']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'area_name': areaName.trim(),
      'latitude': latitude.toStringAsFixed(6),
      'longitude': longitude.toStringAsFixed(6),
    };
  }

  SavedLocation copyWith({
    String? id,
    int? ownerId,
    String? areaName,
    double? latitude,
    double? longitude,
  }) {
    return SavedLocation(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      areaName: areaName ?? this.areaName,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
    );
  }
}

/// Public approximate pin returned by `GET /api/locations/pins/`.
class MapPin {
  const MapPin({
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    this.photoUrl,
    required this.areaName,
    required this.latitude,
    required this.longitude,
    this.distanceKm,
    this.detailUrl = '',
  });

  final String id;
  final String title;
  final String category;
  final String description;
  final String? photoUrl;
  final String areaName;
  final double latitude;
  final double longitude;
  final double? distanceKm;
  final String detailUrl;

  String? get normalizedPhotoUrl => normalizePhotoUrl(photoUrl);

  FoodCategory get foodCategory => FoodCategory.fromApiCode(category);

  String get distanceLabel =>
      distanceKm != null ? formatDistance(distanceKm!) : areaName;

  factory MapPin.fromJson(Map<String, dynamic> json) {
    final rawDist = json['distance_km'];
    return MapPin(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      category: json['category']?.toString() ?? 'OTHER',
      description: json['description']?.toString() ?? '',
      photoUrl: json['photo_url']?.toString(),
      areaName: json['area_name']?.toString() ?? '',
      latitude: _parseCoordinate(json['latitude']),
      longitude: _parseCoordinate(json['longitude']),
      distanceKm: rawDist is num ? rawDist.toDouble() : null,
      detailUrl: json['detail_url']?.toString() ?? '',
    );
  }
}

/// Group of [MapPin]s sharing the same 3-decimal public coordinates.
class MapPinCluster {
  const MapPinCluster({required this.pins});

  final List<MapPin> pins;

  String get clusterKey =>
      '${latitude.toStringAsFixed(3)},${longitude.toStringAsFixed(3)}';

  double get latitude => pins.first.latitude;
  double get longitude => pins.first.longitude;
  String get areaName => pins.first.areaName;
  double? get distanceKm => pins.first.distanceKm;
  String get distanceLabel => pins.first.distanceLabel;
  int get count => pins.length;

  /// Groups pins sharing identical rounded 3-decimal public coordinates.
  static List<MapPinCluster> groupPins(List<MapPin> pins) {
    final grouped = <String, List<MapPin>>{};
    for (final pin in pins) {
      final (lat, lon) = publicCoordinates(pin.latitude, pin.longitude);
      final key = '${lat.toStringAsFixed(3)},${lon.toStringAsFixed(3)}';
      grouped.putIfAbsent(key, () => <MapPin>[]).add(pin);
    }
    return grouped.values
        .map((list) => MapPinCluster(pins: List<MapPin>.unmodifiable(list)))
        .toList(growable: false);
  }
}

/// Candidate returned by Nominatim geocoding search (`Location/services.py`).
class GeocodingCandidate {
  const GeocodingCandidate({
    required this.areaName,
    required this.displayName,
    required this.latitude,
    required this.longitude,
  });

  final String areaName;
  final String displayName;
  final double latitude;
  final double longitude;
}
