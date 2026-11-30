import '../models/app_notification.dart';
import '../models/donor_contact.dart';
import '../models/food_item.dart';
import '../models/food_offer.dart';
import '../models/saved_location.dart';
import '../models/user_profile.dart';

/// Result returned by `POST /api/auth/login/`.
class AuthSessionResult {
  const AuthSessionResult({
    required this.token,
    required this.userId,
    required this.username,
  });

  final String token;
  final int userId;
  final String username;
}

/// Result returned by `POST /api/auth/register/`.
class RegisterResult {
  const RegisterResult({
    required this.userId,
    required this.username,
  });

  final int userId;
  final String username;
}

/// Result returned by `POST /api/notifications/refresh/`.
class RefreshRemindersResult {
  const RefreshRemindersResult({
    required this.checked,
    required this.created,
  });

  final int checked;
  final int created;
}

/// Unified repository contract covering all 22 TitikLapar Django DRF endpoints.
abstract class TitikLaparRepository {
  Future<RegisterResult> register({
    required String username,
    required String email,
    required String password1,
    required String password2,
  });

  Future<AuthSessionResult> login({
    required String username,
    required String password,
  });

  Future<void> logout();

  Future<UserProfile> getProfile();

  Future<UserProfile> updateProfile({
    required String email,
    required String whatsappNumber,
    required String lineId,
    String? defaultLocationId,
  });

  Future<void> deleteAccount({
    required String password,
    required bool confirm,
  });

  Future<DonorContact> getDonorContact(int userId);

  Future<List<FoodItem>> listFoods({
    String? search,
    String? ordering,
  });

  Future<FoodItem> createFood({
    required String name,
    required FoodCategory category,
    DateTime? purchaseDate,
    DateTime? expirationDate,
    String imageUrl = '',
    String notes = '',
    bool isEstimated = false,
  });

  Future<FoodItem> updateFood(
    String id, {
    required String name,
    required FoodCategory category,
    required DateTime purchaseDate,
    required DateTime expirationDate,
    String imageUrl = '',
    String notes = '',
    bool isEstimated = false,
  });

  Future<void> deleteFood(String id);

  Future<FoodItem> changeFoodStatus(String id, FoodStatus status);

  Future<List<SavedLocation>> listLocations({String? search});

  Future<SavedLocation> createLocation({
    required String areaName,
    required double latitude,
    required double longitude,
  });

  Future<SavedLocation> updateLocation(
    String id, {
    required String areaName,
    required double latitude,
    required double longitude,
  });

  Future<void> deleteLocation(String id);

  Future<String?> setDefaultLocation(String locationId);

  Future<List<MapPin>> getMapPins();

  Future<List<FoodOffer>> listPosts({
    String? search,
    FoodCategory? category,
    bool mineOnly = false,
    String? ordering,
  });

  Future<FoodOffer> createPost({
    required String foodItemId,
    required String locationId,
    required String description,
  });

  Future<FoodOffer> updatePost(
    String id, {
    required String locationId,
    required String description,
  });

  Future<void> deletePost(String id);

  Future<FoodOffer> completePost(String id);

  Future<List<AppNotification>> listNotifications();

  Future<AppNotification> markNotificationRead(String id);

  Future<RefreshRemindersResult> refreshNotifications();
}
