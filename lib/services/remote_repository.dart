import '../models/app_notification.dart';
import '../models/donor_contact.dart';
import '../models/food_item.dart';
import '../models/food_offer.dart';
import '../models/saved_location.dart';
import '../models/user_profile.dart';
import 'api_client.dart';
import 'titiklapar_repository.dart';

/// Live Django REST Framework implementation of [TitikLaparRepository].
class RemoteTitikLaparRepository implements TitikLaparRepository {
  RemoteTitikLaparRepository({
    required this._apiClient,
    int? Function()? currentUserIdProvider,
  }) : _currentUserIdProvider = currentUserIdProvider ?? (() => null);

  final TitikApiClient _apiClient;
  final int? Function() _currentUserIdProvider;

  @override
  Future<RegisterResult> register({
    required String username,
    required String email,
    required String password1,
    required String password2,
  }) async {
    final res = await _apiClient.postJson(
      '/api/auth/register/',
      includeAuth: false,
      body: <String, dynamic>{
        'username': username.trim(),
        'email': email.trim(),
        'password1': password1,
        'password2': password2,
      },
    ) as Map<String, dynamic>;
    return RegisterResult(
      userId: (res['id'] as num).toInt(),
      username: res['username']?.toString() ?? username.trim(),
    );
  }

  @override
  Future<AuthSessionResult> login({
    required String username,
    required String password,
  }) async {
    final res = await _apiClient.postJson(
      '/api/auth/login/',
      includeAuth: false,
      body: <String, dynamic>{
        'username': username.trim(),
        'password': password,
      },
    ) as Map<String, dynamic>;
    return AuthSessionResult(
      token: res['token']?.toString() ?? '',
      userId: (res['user_id'] as num).toInt(),
      username: res['username']?.toString() ?? username.trim(),
    );
  }

  @override
  Future<void> logout() async {
    await _apiClient.postJson('/api/auth/logout/');
  }

  @override
  Future<UserProfile> getProfile() async {
    final res = await _apiClient.getJson('/api/profile/') as Map<String, dynamic>;
    return UserProfile.fromJson(
      res,
      userId: _currentUserIdProvider() ?? 1,
    );
  }

  @override
  Future<UserProfile> updateProfile({
    required String email,
    required String whatsappNumber,
    required String lineId,
    String? defaultLocationId,
  }) async {
    final res = await _apiClient.patchJson(
      '/api/profile/',
      body: <String, dynamic>{
        'email': email.trim(),
        'whatsapp_number': whatsappNumber.trim(),
        'line_id': lineId.trim(),
        'default_location':
            defaultLocationId != null ? int.tryParse(defaultLocationId) : null,
      },
    ) as Map<String, dynamic>;
    return UserProfile.fromJson(
      res,
      userId: _currentUserIdProvider() ?? 1,
    );
  }

  @override
  Future<void> deleteAccount({
    required String password,
    required bool confirm,
  }) async {
    await _apiClient.deleteJson(
      '/api/profile/',
      body: <String, dynamic>{
        'password': password,
        'confirm': confirm,
      },
    );
  }

  @override
  Future<DonorContact> getDonorContact(int userId) async {
    final res = await _apiClient.getJson('/api/contacts/$userId/')
        as Map<String, dynamic>;
    return DonorContact.fromJson(res);
  }

  @override
  Future<List<FoodItem>> listFoods({
    String? search,
    String? ordering,
  }) async {
    final query = <String, String>{};
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    if (ordering != null && ordering.trim().isNotEmpty) {
      query['ordering'] = ordering.trim();
    }
    final rows = await _apiClient.getAllPaginated(
      '/api/foods/',
      queryParameters: query,
    );
    return rows.map(FoodItem.fromJson).toList(growable: false);
  }

  @override
  Future<FoodItem> createFood({
    required String name,
    required FoodCategory category,
    DateTime? purchaseDate,
    DateTime? expirationDate,
    String imageUrl = '',
    String notes = '',
    bool isEstimated = false,
  }) async {
    final body = <String, dynamic>{
      'name': name.trim(),
      'category': category.apiCode,
      'image_url': imageUrl.trim(),
    };
    if (purchaseDate != null) {
      body['purchase_date'] = formatApiDate(purchaseDate);
    }
    if (expirationDate != null) {
      body['expiration_date'] = formatApiDate(expirationDate);
    }
    final res = await _apiClient.postJson('/api/foods/', body: body)
        as Map<String, dynamic>;
    return FoodItem.fromJson(res).copyWith(
      notes: notes,
      isEstimated: isEstimated,
    );
  }

  @override
  Future<FoodItem> updateFood(
    String id, {
    required String name,
    required FoodCategory category,
    required DateTime purchaseDate,
    required DateTime expirationDate,
    String imageUrl = '',
    String notes = '',
    bool isEstimated = false,
  }) async {
    final res = await _apiClient.putJson(
      '/api/foods/$id/',
      body: <String, dynamic>{
        'name': name.trim(),
        'category': category.apiCode,
        'purchase_date': formatApiDate(purchaseDate),
        'expiration_date': formatApiDate(expirationDate),
        'image_url': imageUrl.trim(),
      },
    ) as Map<String, dynamic>;
    return FoodItem.fromJson(res).copyWith(
      notes: notes,
      isEstimated: isEstimated,
    );
  }

  @override
  Future<void> deleteFood(String id) async {
    await _apiClient.deleteJson('/api/foods/$id/');
  }

  @override
  Future<FoodItem> changeFoodStatus(String id, FoodStatus status) async {
    await _apiClient.postJson(
      '/api/foods/$id/status/',
      body: <String, dynamic>{'status': status.apiCode},
    );
    final res =
        await _apiClient.getJson('/api/foods/$id/') as Map<String, dynamic>;
    return FoodItem.fromJson(res);
  }

  @override
  Future<List<SavedLocation>> listLocations({String? search}) async {
    final query = <String, String>{};
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    final rows = await _apiClient.getAllPaginated(
      '/api/locations/',
      queryParameters: query,
    );
    return rows.map(SavedLocation.fromJson).toList(growable: false);
  }

  @override
  Future<SavedLocation> createLocation({
    required String areaName,
    required double latitude,
    required double longitude,
  }) async {
    final res = await _apiClient.postJson(
      '/api/locations/',
      body: <String, dynamic>{
        'area_name': areaName.trim(),
        'latitude': latitude.toStringAsFixed(6),
        'longitude': longitude.toStringAsFixed(6),
      },
    ) as Map<String, dynamic>;
    return SavedLocation.fromJson(res);
  }

  @override
  Future<SavedLocation> updateLocation(
    String id, {
    required String areaName,
    required double latitude,
    required double longitude,
  }) async {
    final res = await _apiClient.putJson(
      '/api/locations/$id/',
      body: <String, dynamic>{
        'area_name': areaName.trim(),
        'latitude': latitude.toStringAsFixed(6),
        'longitude': longitude.toStringAsFixed(6),
      },
    ) as Map<String, dynamic>;
    return SavedLocation.fromJson(res);
  }

  @override
  Future<void> deleteLocation(String id) async {
    await _apiClient.deleteJson('/api/locations/$id/');
  }

  @override
  Future<String?> setDefaultLocation(String locationId) async {
    final res = await _apiClient.postJson(
      '/api/locations/$locationId/set_default/',
    ) as Map<String, dynamic>;
    return res['default_location']?.toString();
  }

  @override
  Future<List<MapPin>> getMapPins() async {
    final decoded = await _apiClient.getJson('/api/locations/pins/');
    if (decoded is! List) return const <MapPin>[];
    return decoded
        .whereType<Map>()
        .map((row) => MapPin.fromJson(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  @override
  Future<List<FoodOffer>> listPosts({
    String? search,
    FoodCategory? category,
    bool mineOnly = false,
    String? ordering,
  }) async {
    final query = <String, String>{};
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    if (category != null) {
      query['category'] = category.apiCode;
    }
    if (mineOnly) {
      query['mine'] = '1';
    }
    if (ordering != null && ordering.trim().isNotEmpty) {
      query['ordering'] = ordering.trim();
    }

    final postsFuture = _apiClient.getAllPaginated(
      '/api/posts/',
      queryParameters: query,
    );
    final pinsFuture = getMapPins().catchError((_) => const <MapPin>[]);

    final rows = await postsFuture;
    final pins = await pinsFuture;
    final pinById = <String, MapPin>{
      for (final pin in pins) pin.id: pin,
    };

    final currentUserId = _currentUserIdProvider();
    final offers = <FoodOffer>[];
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      final id = row['id']?.toString() ?? '';
      final pin = pinById[id];
      offers.add(
        FoodOffer.fromJson(
          row,
          currentUserId: currentUserId,
          pinNumber: i + 1,
          category: pin?.foodCategory ?? category,
          imageUrl: pin?.photoUrl,
          latitude: pin?.latitude,
          longitude: pin?.longitude,
          distanceKm: pin?.distanceKm,
        ),
      );
    }
    return offers;
  }

  @override
  Future<FoodOffer> createPost({
    required String foodItemId,
    required String locationId,
    required String description,
  }) async {
    final res = await _apiClient.postJson(
      '/api/posts/',
      body: <String, dynamic>{
        'food_item': int.tryParse(foodItemId) ?? foodItemId,
        'location': int.tryParse(locationId) ?? locationId,
        'description': description.trim(),
      },
    ) as Map<String, dynamic>;
    return FoodOffer.fromJson(
      res,
      currentUserId: _currentUserIdProvider(),
    );
  }

  @override
  Future<FoodOffer> updatePost(
    String id, {
    required String locationId,
    required String description,
  }) async {
    final res = await _apiClient.patchJson(
      '/api/posts/$id/',
      body: <String, dynamic>{
        'location': int.tryParse(locationId) ?? locationId,
        'description': description.trim(),
      },
    ) as Map<String, dynamic>;
    return FoodOffer.fromJson(
      res,
      currentUserId: _currentUserIdProvider(),
    );
  }

  @override
  Future<void> deletePost(String id) async {
    await _apiClient.deleteJson('/api/posts/$id/');
  }

  @override
  Future<FoodOffer> completePost(String id) async {
    final res = await _apiClient.postJson('/api/posts/$id/complete/')
        as Map<String, dynamic>;
    return FoodOffer.fromJson(
      res,
      currentUserId: _currentUserIdProvider(),
    );
  }

  @override
  Future<List<AppNotification>> listNotifications() async {
    final rows = await _apiClient.getAllPaginated('/api/notifications/');
    return rows.map(AppNotification.fromJson).toList(growable: false);
  }

  @override
  Future<AppNotification> markNotificationRead(String id) async {
    final res = await _apiClient.postJson('/api/notifications/$id/read/')
        as Map<String, dynamic>;
    return AppNotification.fromJson(res);
  }

  @override
  Future<RefreshRemindersResult> refreshNotifications() async {
    final res = await _apiClient.postJson('/api/notifications/refresh/')
        as Map<String, dynamic>;
    return RefreshRemindersResult(
      checked: (res['checked'] as num?)?.toInt() ?? 0,
      created: (res['created'] as num?)?.toInt() ?? 0,
    );
  }
}
