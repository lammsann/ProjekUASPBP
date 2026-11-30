import '../models/app_notification.dart';
import '../models/donor_contact.dart';
import '../models/food_item.dart';
import '../models/food_offer.dart';
import '../models/saved_location.dart';
import '../models/user_profile.dart';
import 'api_client.dart';
import 'titiklapar_repository.dart';

class _LocalUser {
  _LocalUser({
    required this.id,
    required this.username,
    required this.password,
    required this.profile,
  });

  final int id;
  final String username;
  final String password;
  UserProfile profile;
  bool isActive = true;
}

class _LocalPostRecord {
  _LocalPostRecord({
    required this.id,
    required this.foodItemId,
    required this.locationId,
    required this.description,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String foodItemId;
  String locationId;
  String description;
  bool isActive;
  final DateTime createdAt;
  DateTime updatedAt;
}

class _LocalNotificationRecord {
  _LocalNotificationRecord({
    required this.id,
    required this.recipientId,
    required this.foodItemId,
    required this.foodName,
    required this.title,
    required this.body,
    required this.isRead,
    required this.createdAt,
    required this.reminderDays,
    required this.expiryDate,
    required this.emailStatus,
    this.emailSentAt,
  });

  final String id;
  final int recipientId;
  String? foodItemId;
  final String foodName;
  final String title;
  final String body;
  bool isRead;
  final DateTime createdAt;
  final int? reminderDays;
  final DateTime? expiryDate;
  EmailStatus emailStatus;
  DateTime? emailSentAt;
}

/// Offline-first in-memory repository enforcing 100% parity with Django server rules.
class LocalTitikLaparRepository implements TitikLaparRepository {
  LocalTitikLaparRepository({
    DateTime Function()? clock,
    int initialUserId = 1,
  })  : _clock = clock ?? DateTime.now,
        _currentUserId = initialUserId {
    _seedDemoData();
  }

  static const String locationInUseMessage =
      'Lokasi masih dipakai di penawaran. Tambahkan lokasi baru agar titik pengambilan pada penawaran yang sudah dibuat tidak ikut berubah.';

  static const List<int> _reminderDays = <int>[7, 3, 1];
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final DateTime Function() _clock;

  int _currentUserId;
  int _nextUserId = 10;
  int _nextFoodId = 100;
  int _nextLocationId = 200;
  int _nextPostId = 100;
  int _nextNotificationId = 100;

  final Map<int, _LocalUser> _users = <int, _LocalUser>{};
  final Map<String, FoodItem> _foods = <String, FoodItem>{};
  final Map<String, SavedLocation> _locations = <String, SavedLocation>{};
  final Map<String, _LocalPostRecord> _posts = <String, _LocalPostRecord>{};
  final List<_LocalNotificationRecord> _notifications =
      <_LocalNotificationRecord>[];

  int get currentUserId => _currentUserId;

  /// Synchronous snapshot helpers used by [AppState] for zero-latency demo init.
  UserProfile syncProfileSnapshot() {
    final user = _users[_currentUserId];
    if (user == null) return const UserProfile();
    final defaultLocId = user.profile.defaultLocationId;
    final defaultLoc = defaultLocId != null ? _locations[defaultLocId] : null;
    return user.profile.copyWith(
      area: defaultLoc?.areaName ?? 'Belum memilih lokasi bawaan',
    );
  }

  List<FoodItem> syncFoodsSnapshot() {
    final list = _foods.values
        .where((f) => f.ownerId == _currentUserId)
        .toList()
      ..sort((a, b) => a.expiresAt.compareTo(b.expiresAt));
    return list;
  }

  List<SavedLocation> syncLocationsSnapshot() {
    final list = _locations.values
        .where((l) => l.ownerId == _currentUserId)
        .toList()
      ..sort((a, b) => a.areaName.compareTo(b.areaName));
    return list;
  }

  List<FoodOffer> syncPostsSnapshot() {
    final user = _users[_currentUserId];
    if (user == null) return const <FoodOffer>[];
    final origin = _originForUser(user);
    final matching = _posts.values.where(_isPostAvailable).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return <FoodOffer>[
      for (var i = 0; i < matching.length; i++)
        _buildOffer(
          matching[i],
          currentUserId: user.id,
          origin: origin,
          pinNumber: i + 1,
        ),
    ];
  }

  List<MapPin> syncMapPinsSnapshot() {
    final user = _users[_currentUserId];
    if (user == null) return const <MapPin>[];
    final origin = _originForUser(user);
    final pins = <MapPin>[];
    for (final post in _posts.values) {
      if (!_isPostAvailable(post)) continue;
      final food = _foods[post.foodItemId]!;
      final loc = _locations[post.locationId]!;
      final (pubLat, pubLon) = publicCoordinates(loc.latitude, loc.longitude);
      double? dist;
      if (origin != null) {
        dist = double.parse(
          distanceKm(origin.latitude, origin.longitude, pubLat, pubLon)
              .toStringAsFixed(2),
        );
      }
      pins.add(
        MapPin(
          id: post.id,
          title: food.name,
          category: food.category.apiCode,
          description: post.description,
          photoUrl: normalizePhotoUrl(food.imageUrl),
          areaName: loc.areaName,
          latitude: pubLat,
          longitude: pubLon,
          distanceKm: dist,
          detailUrl: '/offers/${post.id}',
        ),
      );
    }
    return pins;
  }

  List<AppNotification> syncNotificationsSnapshot() {
    final list = _notifications
        .where((n) => n.recipientId == _currentUserId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list.map(_toNotification).toList(growable: false);
  }

  DateTime get _today {
    final now = _clock();
    return DateTime(now.year, now.month, now.day);
  }

  _LocalUser _requireCurrentUser() {
    final user = _users[_currentUserId];
    if (user == null || !user.isActive) {
      throw const ApiException(
        statusCode: 401,
        message: 'Autentikasi diperlukan.',
      );
    }
    return user;
  }

  void _seedDemoData() {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);

    _users[1] = _LocalUser(
      id: 1,
      username: 'nadia',
      password: 'TitikLapar2026!',
      profile: const UserProfile(
        userId: 1,
        username: 'nadia',
        displayName: 'Nadia Putri',
        email: 'nadia@example.com',
        whatsappNumber: '6281234567890',
        lineId: 'nadia_pbp',
        defaultLocationId: '1',
        area: 'Rumah — Beji',
        joinedLabel: 'bergabung Oktober 2026',
        savedCount: 14,
        sharedCount: 6,
      ),
    );
    _users[2] = _LocalUser(
      id: 2,
      username: 'rani_p',
      password: 'DemoUser2026!',
      profile: const UserProfile(
        userId: 2,
        username: 'rani_p',
        displayName: 'Rani P.',
        email: 'rani@example.com',
        whatsappNumber: '6281322004110',
        lineId: 'rani_beji',
        defaultLocationId: '101',
        area: 'Beji, Depok',
      ),
    );
    _users[3] = _LocalUser(
      id: 3,
      username: 'ibu_sari',
      password: 'DemoUser2026!',
      profile: const UserProfile(
        userId: 3,
        username: 'ibu_sari',
        displayName: 'Ibu Sari',
        email: 'sari@example.com',
        whatsappNumber: '6281288913302',
        lineId: 'sari_kukusan',
        defaultLocationId: '102',
        area: 'Kukusan, Depok',
      ),
    );
    _users[4] = _LocalUser(
      id: 4,
      username: 'dimas_a',
      password: 'DemoUser2026!',
      profile: const UserProfile(
        userId: 4,
        username: 'dimas_a',
        displayName: 'Dimas A.',
        email: 'dimas@example.com',
        whatsappNumber: '6285691027741',
        lineId: '',
        defaultLocationId: '103',
        area: 'Pondok Cina, Depok',
      ),
    );
    _users[5] = _LocalUser(
      id: 5,
      username: 'nanda_k',
      password: 'DemoUser2026!',
      profile: const UserProfile(
        userId: 5,
        username: 'nanda_k',
        displayName: 'Nanda K.',
        email: 'nanda@example.com',
        whatsappNumber: '6281177629080',
        lineId: 'nandak_ui',
        defaultLocationId: '104',
        area: 'Danau UI, Beji',
      ),
    );

    // User 1 locations: Beji (used by post), Kukusan, Pondok Cina (unused).
    _locations['1'] = const SavedLocation(
      id: '1',
      ownerId: 1,
      areaName: 'Rumah — Beji',
      latitude: -6.361234,
      longitude: 106.821234,
    );
    _locations['2'] = const SavedLocation(
      id: '2',
      ownerId: 1,
      areaName: 'Kos — Kukusan',
      latitude: -6.367410,
      longitude: 106.814220,
    );
    _locations['3'] = const SavedLocation(
      id: '3',
      ownerId: 1,
      areaName: 'Perpustakaan UI — Pondok Cina',
      latitude: -6.364910,
      longitude: 106.832110,
    );

    // Donor locations (101 intentionally rounds to -6.361, 106.821 -> clusters with '1'!).
    _locations['101'] = const SavedLocation(
      id: '101',
      ownerId: 2,
      areaName: 'Beji, Depok',
      latitude: -6.361410,
      longitude: 106.821180,
    );
    _locations['102'] = const SavedLocation(
      id: '102',
      ownerId: 3,
      areaName: 'Kukusan, Depok',
      latitude: -6.368200,
      longitude: 106.813400,
    );
    _locations['103'] = const SavedLocation(
      id: '103',
      ownerId: 4,
      areaName: 'Pondok Cina, Depok',
      latitude: -6.369800,
      longitude: 106.832700,
    );
    _locations['104'] = const SavedLocation(
      id: '104',
      ownerId: 5,
      areaName: 'Danau UI, Beji',
      latitude: -6.365400,
      longitude: 106.826600,
    );

    // User 1 foods (including H-1, H-3, H-7 reminder-eligible items + offered + expired).
    _foods['1'] = FoodItem(
      id: '1',
      ownerId: 1,
      name: 'Bayam segar',
      category: FoodCategory.vegetable,
      purchasedAt: today.subtract(const Duration(days: 2)),
      expiresAt: today.add(const Duration(days: 1)),
      status: FoodStatus.stored,
      notes: 'Simpan di rak bawah kulkas dalam kantong berlubang.',
      isEstimated: true,
      createdAt: now.subtract(const Duration(days: 2)),
      updatedAt: now.subtract(const Duration(days: 2)),
    );
    _foods['2'] = FoodItem(
      id: '2',
      ownerId: 1,
      name: 'Susu kedelai',
      category: FoodCategory.beverage,
      purchasedAt: today.subtract(const Duration(days: 2)),
      expiresAt: today.add(const Duration(days: 3)),
      status: FoodStatus.stored,
      notes: 'Sudah dibuka separuh, taruh di pintu kulkas.',
      isEstimated: true,
      createdAt: now.subtract(const Duration(days: 2)),
      updatedAt: now.subtract(const Duration(days: 2)),
    );
    _foods['3'] = FoodItem(
      id: '3',
      ownerId: 1,
      name: 'Roti gandum',
      category: FoodCategory.grain,
      purchasedAt: today,
      expiresAt: today.add(const Duration(days: 7)),
      status: FoodStatus.stored,
      notes: 'Kemasan masih rapat, cocok untuk sarapan.',
      createdAt: now.subtract(const Duration(days: 1)),
      updatedAt: now.subtract(const Duration(days: 1)),
    );
    _foods['4'] = FoodItem(
      id: '4',
      ownerId: 1,
      name: 'Tempe orek buatan rumah',
      category: FoodCategory.meat,
      purchasedAt: today,
      expiresAt: today.add(const Duration(days: 2)),
      status: FoodStatus.offered,
      notes: 'Dimasak pagi ini, satu porsi besar.',
      createdAt: now.subtract(const Duration(hours: 6)),
      updatedAt: now.subtract(const Duration(hours: 6)),
    );
    _foods['5'] = FoodItem(
      id: '5',
      ownerId: 1,
      name: 'Apel Fuji 4 buah',
      category: FoodCategory.fruit,
      purchasedAt: today.subtract(const Duration(days: 1)),
      expiresAt: today.add(const Duration(days: 5)),
      status: FoodStatus.stored,
      notes: 'Masih renyah di laci buah.',
      createdAt: now.subtract(const Duration(days: 1)),
      updatedAt: now.subtract(const Duration(days: 1)),
    );
    _foods['6'] = FoodItem(
      id: '6',
      ownerId: 1,
      name: 'Yogurt stroberi',
      category: FoodCategory.dairy,
      purchasedAt: today.subtract(const Duration(days: 5)),
      expiresAt: today.subtract(const Duration(days: 1)),
      status: FoodStatus.stored,
      notes: 'Perlu dicek bau dan teksturnya sebelum konsumsi.',
      createdAt: now.subtract(const Duration(days: 5)),
      updatedAt: now.subtract(const Duration(days: 5)),
    );
    _foods['7'] = FoodItem(
      id: '7',
      ownerId: 1,
      name: 'Keripik singkong',
      category: FoodCategory.snack,
      purchasedAt: today.subtract(const Duration(days: 4)),
      expiresAt: today.add(const Duration(days: 10)),
      status: FoodStatus.consumed,
      createdAt: now.subtract(const Duration(days: 4)),
      updatedAt: now.subtract(const Duration(days: 1)),
    );

    // Community donor foods for 7 total active offers (6-per-page pagination).
    _foods['20'] = FoodItem(
      id: '20',
      ownerId: 2,
      name: 'Roti gandum utuh',
      category: FoodCategory.grain,
      purchasedAt: today.subtract(const Duration(days: 1)),
      expiresAt: today.add(const Duration(days: 1)),
      status: FoodStatus.offered,
      createdAt: now.subtract(const Duration(hours: 5)),
      updatedAt: now.subtract(const Duration(hours: 5)),
    );
    _foods['21'] = FoodItem(
      id: '21',
      ownerId: 3,
      name: 'Sayur sop siap masak',
      category: FoodCategory.vegetable,
      purchasedAt: today,
      expiresAt: today.add(const Duration(days: 2)),
      status: FoodStatus.offered,
      createdAt: now.subtract(const Duration(hours: 4)),
      updatedAt: now.subtract(const Duration(hours: 4)),
    );
    _foods['22'] = FoodItem(
      id: '22',
      ownerId: 4,
      name: 'Susu kedelai 2 botol',
      category: FoodCategory.beverage,
      purchasedAt: today,
      expiresAt: today.add(const Duration(days: 3)),
      status: FoodStatus.offered,
      createdAt: now.subtract(const Duration(hours: 3)),
      updatedAt: now.subtract(const Duration(hours: 3)),
    );
    _foods['23'] = FoodItem(
      id: '23',
      ownerId: 5,
      name: 'Apel merah 6 buah',
      category: FoodCategory.fruit,
      purchasedAt: today,
      expiresAt: today.add(const Duration(days: 4)),
      status: FoodStatus.offered,
      createdAt: now.subtract(const Duration(hours: 2)),
      updatedAt: now.subtract(const Duration(hours: 2)),
    );
    _foods['24'] = FoodItem(
      id: '24',
      ownerId: 2,
      name: 'Fillet ikan dori beku',
      category: FoodCategory.seafood,
      purchasedAt: today,
      expiresAt: today.add(const Duration(days: 5)),
      status: FoodStatus.offered,
      createdAt: now.subtract(const Duration(hours: 1)),
      updatedAt: now.subtract(const Duration(hours: 1)),
    );
    _foods['25'] = FoodItem(
      id: '25',
      ownerId: 3,
      name: 'Biskuit oat kemasan',
      category: FoodCategory.snack,
      purchasedAt: today,
      expiresAt: today.add(const Duration(days: 10)),
      status: FoodStatus.offered,
      createdAt: now.subtract(const Duration(minutes: 30)),
      updatedAt: now.subtract(const Duration(minutes: 30)),
    );

    // Posts (Post 1 & Post 2 share rounded Beji coords -6.361, 106.821).
    _posts['1'] = _LocalPostRecord(
      id: '1',
      foodItemId: '4',
      locationId: '1',
      description:
          'Dimasak pagi ini, satu bungkus besar. Hubungi lewat WhatsApp sebelum ke rumah.',
      isActive: true,
      createdAt: now.subtract(const Duration(hours: 6)),
      updatedAt: now.subtract(const Duration(hours: 6)),
    );
    _posts['2'] = _LocalPostRecord(
      id: '2',
      foodItemId: '20',
      locationId: '101',
      description:
          'Beli dua, satu masih tersegel rapat. Ambil di lobi kos putri area Beji.',
      isActive: true,
      createdAt: now.subtract(const Duration(hours: 5)),
      updatedAt: now.subtract(const Duration(hours: 5)),
    );
    _posts['3'] = _LocalPostRecord(
      id: '3',
      foodItemId: '21',
      locationId: '102',
      description:
          'Wortel, kol, dan buncis sudah dicuci bersih. Ambil di teras rumah sore ini.',
      isActive: true,
      createdAt: now.subtract(const Duration(hours: 4)),
      updatedAt: now.subtract(const Duration(hours: 4)),
    );
    _posts['4'] = _LocalPostRecord(
      id: '4',
      foodItemId: '22',
      locationId: '103',
      description:
          'Masih tersegel dingin di kulkas. Bawa tas pendingin bila perjalanan agak jauh.',
      isActive: true,
      createdAt: now.subtract(const Duration(hours: 3)),
      updatedAt: now.subtract(const Duration(hours: 3)),
    );
    _posts['5'] = _LocalPostRecord(
      id: '5',
      foodItemId: '23',
      locationId: '104',
      description:
          'Dibeli terlalu banyak, masih segar semua. Temui di gerbang dekat Danau UI.',
      isActive: true,
      createdAt: now.subtract(const Duration(hours: 2)),
      updatedAt: now.subtract(const Duration(hours: 2)),
    );
    _posts['6'] = _LocalPostRecord(
      id: '6',
      foodItemId: '24',
      locationId: '101',
      description:
          'Kemasan 500 gram masih beku di freezer. Bisa diambil malam ini di pos depan.',
      isActive: true,
      createdAt: now.subtract(const Duration(hours: 1)),
      updatedAt: now.subtract(const Duration(hours: 1)),
    );
    _posts['7'] = _LocalPostRecord(
      id: '7',
      foodItemId: '25',
      locationId: '102',
      description:
          'Kemasan utuh belum dibuka, cocok untuk camilan belajar. Konfirmasi via WhatsApp.',
      isActive: true,
      createdAt: now.subtract(const Duration(minutes: 30)),
      updatedAt: now.subtract(const Duration(minutes: 30)),
    );

    _generateReminders(recipientId: 1, markEmailSentIfValid: true);
  }

  @override
  Future<RegisterResult> register({
    required String username,
    required String email,
    required String password1,
    required String password2,
  }) async {
    final cleanUsername = username.trim();
    final cleanEmail = email.trim();
    final errors = <String, List<String>>{};

    if (cleanUsername.isEmpty) {
      errors['username'] = <String>['Nama pengguna wajib diisi.'];
    } else if (_users.values.any(
      (u) => u.username.toLowerCase() == cleanUsername.toLowerCase(),
    )) {
      errors['username'] = <String>['Nama pengguna sudah digunakan.'];
    }

    if (cleanEmail.isEmpty || !_emailRegex.hasMatch(cleanEmail)) {
      errors['email'] = <String>['Masukkan alamat email yang valid.'];
    }
    if (password1.length < 8) {
      errors['password1'] = <String>['Kata sandi minimal 8 karakter.'];
    } else if (RegExp(r'^\d+$').hasMatch(password1)) {
      errors['password1'] = <String>[
        'Kata sandi tidak boleh hanya berisi angka.',
      ];
    }
    if (password1 != password2) {
      errors['password2'] = <String>['Kata sandi konfirmasi tidak cocok.'];
    }

    if (errors.isNotEmpty) {
      throw ApiException(
        statusCode: 400,
        message: errors.values.first.first,
        fieldErrors: errors,
      );
    }

    final newId = _nextUserId++;
    final profile = UserProfile(
      userId: newId,
      username: cleanUsername,
      displayName: cleanUsername,
      email: cleanEmail,
      whatsappNumber: '',
      lineId: '',
      defaultLocationId: null,
      area: 'Belum memilih lokasi bawaan',
      joinedLabel: 'baru bergabung',
    );
    _users[newId] = _LocalUser(
      id: newId,
      username: cleanUsername,
      password: password1,
      profile: profile,
    );
    return RegisterResult(userId: newId, username: cleanUsername);
  }

  @override
  Future<AuthSessionResult> login({
    required String username,
    required String password,
  }) async {
    final clean = username.trim().replaceFirst('@', '');
    if (clean.isEmpty || password.isEmpty) {
      throw const ApiException(
        statusCode: 400,
        message: 'Nama pengguna dan kata sandi wajib diisi.',
      );
    }
    final user = _users.values.cast<_LocalUser?>().firstWhere(
          (u) =>
              u != null &&
              u.isActive &&
              u.username.toLowerCase() == clean.toLowerCase(),
          orElse: () => null,
        );
    if (user == null || user.password != password) {
      throw const ApiException(
        statusCode: 401,
        message: 'Nama pengguna atau kata sandi tidak sesuai.',
      );
    }
    _currentUserId = user.id;
    return AuthSessionResult(
      token: 'local-demo-token-${user.id}',
      userId: user.id,
      username: user.username,
    );
  }

  @override
  Future<void> logout() async {
    // Session clearing is handled by AppState/SessionStorage.
  }

  @override
  Future<UserProfile> getProfile() async {
    final user = _requireCurrentUser();
    final defaultLocId = user.profile.defaultLocationId;
    final defaultLoc = defaultLocId != null ? _locations[defaultLocId] : null;
    final savedCount = _foods.values
        .where((f) => f.ownerId == user.id && f.status == FoodStatus.consumed)
        .length;
    final sharedCount = _posts.values.where((p) {
      final food = _foods[p.foodItemId];
      return food != null && food.ownerId == user.id;
    }).length;
    return user.profile.copyWith(
      area: defaultLoc?.areaName ?? 'Belum memilih lokasi bawaan',
      savedCount: user.id == 1 ? 14 + savedCount - 1 : savedCount,
      sharedCount: user.id == 1 ? 5 + sharedCount : sharedCount,
    );
  }

  @override
  Future<UserProfile> updateProfile({
    required String email,
    required String whatsappNumber,
    required String lineId,
    String? defaultLocationId,
  }) async {
    final user = _requireCurrentUser();
    final cleanEmail = email.trim();
    final cleanWa = whatsappNumber.trim();
    final cleanLine = lineId.trim();
    final errors = <String, List<String>>{};

    if (cleanEmail.isEmpty || !_emailRegex.hasMatch(cleanEmail)) {
      errors['email'] = <String>['Masukkan alamat email yang valid.'];
    }
    if (!UserProfile.isValidWhatsapp(cleanWa)) {
      errors['whatsapp_number'] = <String>[
        'Contoh 628123456789, tanpa spasi atau tanda +.',
      ];
    }
    if (cleanLine.length > 100) {
      errors['line_id'] = <String>['ID Line maksimal 100 karakter.'];
    }

    SavedLocation? resolvedLoc;
    if (defaultLocationId != null && defaultLocationId.isNotEmpty) {
      final loc = _locations[defaultLocationId];
      if (loc == null || loc.ownerId != user.id) {
        errors['default_location'] = <String>[
          'Pilih lokasi yang tersimpan di akunmu sendiri.',
        ];
      } else {
        resolvedLoc = loc;
      }
    }

    if (errors.isNotEmpty) {
      throw ApiException(
        statusCode: 400,
        message: errors.values.first.first,
        fieldErrors: errors,
      );
    }

    user.profile = user.profile.copyWith(
      email: cleanEmail,
      whatsappNumber: cleanWa,
      lineId: cleanLine,
      defaultLocationId: resolvedLoc?.id,
      clearDefaultLocation: resolvedLoc == null,
      area: resolvedLoc?.areaName ?? 'Belum memilih lokasi bawaan',
    );
    return getProfile();
  }

  @override
  Future<void> deleteAccount({
    required String password,
    required bool confirm,
  }) async {
    final user = _requireCurrentUser();
    if (!confirm) {
      throw const ApiException(
        statusCode: 400,
        message: 'Konfirmasi penghapusan diperlukan.',
        fieldErrors: <String, List<String>>{
          'confirm': <String>['Konfirmasi penghapusan diperlukan.'],
        },
      );
    }
    if (password != user.password) {
      throw const ApiException(
        statusCode: 400,
        message: 'Kata sandi tidak sesuai.',
        fieldErrors: <String, List<String>>{
          'password': <String>['Kata sandi tidak sesuai.'],
        },
      );
    }

    final uid = user.id;
    final ownedFoodIds = _foods.values
        .where((f) => f.ownerId == uid)
        .map((f) => f.id)
        .toSet();
    _posts.removeWhere((_, p) => ownedFoodIds.contains(p.foodItemId));
    _foods.removeWhere((id, _) => ownedFoodIds.contains(id));
    _locations.removeWhere((_, loc) => loc.ownerId == uid);
    _notifications.removeWhere((n) => n.recipientId == uid);
    _users.remove(uid);
  }

  @override
  Future<DonorContact> getDonorContact(int userId) async {
    _requireCurrentUser();
    final donor = _users[userId];
    if (donor == null || !donor.isActive) {
      throw const ApiException(
        statusCode: 404,
        message: 'Kontak donor tidak ditemukan.',
      );
    }
    return DonorContact(
      username: donor.username,
      whatsappNumber: donor.profile.whatsappNumber,
      lineId: donor.profile.lineId,
    );
  }

  @override
  Future<List<FoodItem>> listFoods({
    String? search,
    String? ordering,
  }) async {
    final user = _requireCurrentUser();
    final query = search?.trim().toLowerCase() ?? '';
    final list = _foods.values.where((f) {
      if (f.ownerId != user.id) return false;
      if (query.isNotEmpty && !f.name.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();

    list.sort((a, b) {
      return switch (ordering) {
        '-expiration_date' => b.expiresAt.compareTo(a.expiresAt),
        'name' => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        '-name' => b.name.toLowerCase().compareTo(a.name.toLowerCase()),
        'created_at' => a.createdAt.compareTo(b.createdAt),
        '-created_at' => b.createdAt.compareTo(a.createdAt),
        _ => a.expiresAt.compareTo(b.expiresAt),
      };
    });
    return list;
  }

  void _validateFoodPayload({
    required String name,
    required DateTime purchaseDate,
    required DateTime expirationDate,
    required String imageUrl,
  }) {
    final errors = <String, List<String>>{};
    if (name.trim().isEmpty) {
      errors['name'] = <String>['Nama makanan wajib diisi.'];
    }
    if (expirationDate.isBefore(purchaseDate)) {
      errors['expiration_date'] = <String>[
        'Tanggal kedaluwarsa harus setelah atau sama dengan tanggal beli.',
      ];
    }
    final cleanImg = imageUrl.trim();
    if (cleanImg.isNotEmpty) {
      final uri = Uri.tryParse(cleanImg);
      final scheme = uri?.scheme.toLowerCase();
      if (uri == null || (scheme != 'http' && scheme != 'https')) {
        errors['image_url'] = <String>['Gunakan URL foto HTTP/HTTPS.'];
      }
    }
    if (errors.isNotEmpty) {
      throw ApiException(
        statusCode: 400,
        message: errors.values.first.first,
        fieldErrors: errors,
      );
    }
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
    final user = _requireCurrentUser();
    final today = _today;
    final pDate = purchaseDate != null
        ? DateTime(purchaseDate.year, purchaseDate.month, purchaseDate.day)
        : today;
    final eDate = expirationDate != null
        ? DateTime(
            expirationDate.year,
            expirationDate.month,
            expirationDate.day,
          )
        : today;

    _validateFoodPayload(
      name: name,
      purchaseDate: pDate,
      expirationDate: eDate,
      imageUrl: imageUrl,
    );

    final now = _clock();
    final id = '${_nextFoodId++}';
    final item = FoodItem(
      id: id,
      ownerId: user.id,
      name: name.trim(),
      category: category,
      purchasedAt: pDate,
      expiresAt: eDate,
      status: FoodStatus.stored,
      imageUrl: imageUrl.trim(),
      notes: notes.trim(),
      isEstimated: isEstimated,
      createdAt: now,
      updatedAt: now,
    );
    _foods[id] = item;
    _generateReminders(
      recipientId: user.id,
      foodItem: item,
      markEmailSentIfValid: true,
    );
    return item;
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
    final user = _requireCurrentUser();
    final existing = _foods[id];
    if (existing == null || existing.ownerId != user.id) {
      throw const ApiException(
        statusCode: 404,
        message: 'Makanan tidak ditemukan.',
      );
    }

    final pDate =
        DateTime(purchaseDate.year, purchaseDate.month, purchaseDate.day);
    final eDate = DateTime(
      expirationDate.year,
      expirationDate.month,
      expirationDate.day,
    );
    _validateFoodPayload(
      name: name,
      purchaseDate: pDate,
      expirationDate: eDate,
      imageUrl: imageUrl,
    );

    final now = _clock();
    final wasExpired = _isDateExpired(existing.expiresAt);
    var updated = existing.copyWith(
      name: name.trim(),
      category: category,
      purchasedAt: pDate,
      expiresAt: eDate,
      imageUrl: imageUrl.trim(),
      notes: notes.trim(),
      isEstimated: isEstimated,
      updatedAt: now,
    );

    // Server rule: editing expired food closes active posts & reverts OFFERED -> STORED.
    if (wasExpired || _isDateExpired(updated.expiresAt)) {
      for (final post in _posts.values) {
        if (post.foodItemId == id && post.isActive) {
          post.isActive = false;
          post.updatedAt = now;
        }
      }
      if (updated.status == FoodStatus.offered) {
        updated = updated.copyWith(status: FoodStatus.stored, updatedAt: now);
      }
    }

    _foods[id] = updated;
    _generateReminders(
      recipientId: user.id,
      foodItem: updated,
      markEmailSentIfValid: true,
    );
    return updated;
  }

  @override
  Future<void> deleteFood(String id) async {
    final user = _requireCurrentUser();
    final existing = _foods[id];
    if (existing == null || existing.ownerId != user.id) {
      throw const ApiException(
        statusCode: 404,
        message: 'Makanan tidak ditemukan.',
      );
    }
    _posts.removeWhere((_, p) => p.foodItemId == id);
    for (final notif in _notifications) {
      if (notif.foodItemId == id) {
        notif.foodItemId = null;
      }
    }
    _foods.remove(id);
  }

  @override
  Future<FoodItem> changeFoodStatus(String id, FoodStatus status) async {
    final user = _requireCurrentUser();
    final existing = _foods[id];
    if (existing == null || existing.ownerId != user.id) {
      throw const ApiException(
        statusCode: 404,
        message: 'Makanan tidak ditemukan.',
      );
    }

    final now = _clock();
    if (status == FoodStatus.offered) {
      final hasActivePost = _posts.values.any(
        (p) => p.foodItemId == id && p.isActive,
      );
      if (_isDateExpired(existing.expiresAt) || !hasActivePost) {
        throw const ApiException(
          statusCode: 409,
          message:
              'Buat penawaran dan pilih lokasi pengambilan terlebih dahulu.',
        );
      }
    } else {
      for (final post in _posts.values) {
        if (post.foodItemId == id && post.isActive) {
          post.isActive = false;
          post.updatedAt = now;
        }
      }
    }

    final updated = existing.copyWith(status: status, updatedAt: now);
    _foods[id] = updated;
    return updated;
  }

  @override
  Future<List<SavedLocation>> listLocations({String? search}) async {
    final user = _requireCurrentUser();
    final query = search?.trim().toLowerCase() ?? '';
    final list = _locations.values.where((loc) {
      if (loc.ownerId != user.id) return false;
      if (query.isNotEmpty && !loc.areaName.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();
    list.sort((a, b) => a.areaName.compareTo(b.areaName));
    return list;
  }

  void _validateLocation(String areaName, double latitude, double longitude) {
    final errors = <String, List<String>>{};
    final cleanArea = areaName.trim();
    if (cleanArea.isEmpty || cleanArea.length > 100) {
      errors['area_name'] = <String>[
        'Nama area wajib diisi (maksimal 100 karakter).',
      ];
    }
    if (!latitude.isFinite || latitude < -90 || latitude > 90) {
      errors['latitude'] = <String>['Latitude harus antara -90 dan 90.'];
    }
    if (!longitude.isFinite || longitude < -180 || longitude > 180) {
      errors['longitude'] = <String>['Longitude harus antara -180 dan 180.'];
    }
    if (errors.isNotEmpty) {
      throw ApiException(
        statusCode: 400,
        message: errors.values.first.first,
        fieldErrors: errors,
      );
    }
  }

  @override
  Future<SavedLocation> createLocation({
    required String areaName,
    required double latitude,
    required double longitude,
  }) async {
    final user = _requireCurrentUser();
    _validateLocation(areaName, latitude, longitude);
    final id = '${_nextLocationId++}';
    final loc = SavedLocation(
      id: id,
      ownerId: user.id,
      areaName: areaName.trim(),
      latitude: double.parse(latitude.toStringAsFixed(6)),
      longitude: double.parse(longitude.toStringAsFixed(6)),
    );
    _locations[id] = loc;
    return loc;
  }

  @override
  Future<SavedLocation> updateLocation(
    String id, {
    required String areaName,
    required double latitude,
    required double longitude,
  }) async {
    final user = _requireCurrentUser();
    final existing = _locations[id];
    if (existing == null || existing.ownerId != user.id) {
      throw const ApiException(
        statusCode: 404,
        message: 'Lokasi tidak ditemukan.',
      );
    }
    if (_posts.values.any((p) => p.locationId == id)) {
      throw const ApiException(
        statusCode: 409,
        code: 'LOCATION_IN_USE',
        message: locationInUseMessage,
      );
    }
    _validateLocation(areaName, latitude, longitude);
    final updated = existing.copyWith(
      areaName: areaName.trim(),
      latitude: double.parse(latitude.toStringAsFixed(6)),
      longitude: double.parse(longitude.toStringAsFixed(6)),
    );
    _locations[id] = updated;
    return updated;
  }

  @override
  Future<void> deleteLocation(String id) async {
    final user = _requireCurrentUser();
    final existing = _locations[id];
    if (existing == null || existing.ownerId != user.id) {
      throw const ApiException(
        statusCode: 404,
        message: 'Lokasi tidak ditemukan.',
      );
    }
    if (_posts.values.any((p) => p.locationId == id)) {
      throw const ApiException(
        statusCode: 409,
        code: 'LOCATION_IN_USE',
        message: locationInUseMessage,
      );
    }
    _locations.remove(id);
    if (user.profile.defaultLocationId == id) {
      user.profile = user.profile.copyWith(
        clearDefaultLocation: true,
        area: 'Belum memilih lokasi bawaan',
      );
    }
  }

  @override
  Future<String?> setDefaultLocation(String locationId) async {
    final user = _requireCurrentUser();
    final loc = _locations[locationId];
    if (loc == null || loc.ownerId != user.id) {
      throw const ApiException(
        statusCode: 404,
        message: 'Lokasi tidak ditemukan.',
      );
    }
    user.profile = user.profile.copyWith(
      defaultLocationId: loc.id,
      area: loc.areaName,
    );
    return loc.id;
  }

  SavedLocation? _originForUser(_LocalUser user) {
    final defId = user.profile.defaultLocationId;
    if (defId == null) return null;
    final loc = _locations[defId];
    if (loc == null || loc.ownerId != user.id) return null;
    return loc;
  }

  bool _isDateExpired(DateTime expirationDate) {
    final expDay = DateTime(
      expirationDate.year,
      expirationDate.month,
      expirationDate.day,
    );
    return expDay.isBefore(_today);
  }

  bool _isPostAvailable(_LocalPostRecord post) {
    if (!post.isActive) return false;
    final food = _foods[post.foodItemId];
    if (food == null || food.status != FoodStatus.offered) return false;
    if (_isDateExpired(food.expiresAt)) return false;
    final owner = _users[food.ownerId];
    if (owner == null || !owner.isActive) return false;
    final loc = _locations[post.locationId];
    if (loc == null || loc.ownerId != food.ownerId) return false;
    return true;
  }

  @override
  Future<List<MapPin>> getMapPins() async {
    final user = _requireCurrentUser();
    final origin = _originForUser(user);
    final pins = <MapPin>[];

    for (final post in _posts.values) {
      if (!_isPostAvailable(post)) continue;
      final food = _foods[post.foodItemId]!;
      final loc = _locations[post.locationId]!;
      final (pubLat, pubLon) = publicCoordinates(loc.latitude, loc.longitude);
      double? dist;
      if (origin != null) {
        dist = double.parse(
          distanceKm(origin.latitude, origin.longitude, pubLat, pubLon)
              .toStringAsFixed(2),
        );
      }
      pins.add(
        MapPin(
          id: post.id,
          title: food.name,
          category: food.category.apiCode,
          description: post.description,
          photoUrl: normalizePhotoUrl(food.imageUrl),
          areaName: loc.areaName,
          latitude: pubLat,
          longitude: pubLon,
          distanceKm: dist,
          detailUrl: '/offers/${post.id}',
        ),
      );
    }
    return pins;
  }

  FoodOffer _buildOffer(
    _LocalPostRecord post, {
    required int currentUserId,
    required SavedLocation? origin,
    required int pinNumber,
  }) {
    final food = _foods[post.foodItemId]!;
    final loc = _locations[post.locationId]!;
    final owner = _users[food.ownerId];
    final (pubLat, pubLon) = publicCoordinates(loc.latitude, loc.longitude);
    double? distKm;
    if (origin != null) {
      distKm = distanceKm(origin.latitude, origin.longitude, pubLat, pubLon);
    }
    return FoodOffer(
      id: post.id,
      pinNumber: pinNumber,
      foodItemId: food.id,
      title: food.name,
      category: food.category,
      expirationDate: food.expiresAt,
      ownerId: food.ownerId,
      ownerUsername: owner?.profile.displayName ?? owner?.username ?? 'Tetangga',
      locationId: loc.id,
      areaLabel: loc.areaName,
      latitude: pubLat,
      longitude: pubLon,
      description: post.description,
      imageUrl: food.imageUrl,
      isActive: post.isActive,
      isMine: food.ownerId == currentUserId,
      distanceKm: distKm,
      distanceLabel:
          distKm != null ? formatDistance(distKm) : loc.areaName,
      createdAt: post.createdAt,
      updatedAt: post.updatedAt,
    );
  }

  @override
  Future<List<FoodOffer>> listPosts({
    String? search,
    FoodCategory? category,
    bool mineOnly = false,
    String? ordering,
  }) async {
    final user = _requireCurrentUser();
    final origin = _originForUser(user);
    final query = search?.trim().toLowerCase() ?? '';

    final matching = <_LocalPostRecord>[];
    for (final post in _posts.values) {
      if (!_isPostAvailable(post)) continue;
      final food = _foods[post.foodItemId]!;
      final loc = _locations[post.locationId]!;
      if (mineOnly && food.ownerId != user.id) continue;
      if (category != null && food.category != category) continue;
      if (query.isNotEmpty) {
        final inName = food.name.toLowerCase().contains(query);
        final inArea = loc.areaName.toLowerCase().contains(query);
        if (!inName && !inArea) continue;
      }
      matching.add(post);
    }

    matching.sort((a, b) {
      if (ordering == 'food_item__expiration_date') {
        final expCmp = _foods[a.foodItemId]!
            .expiresAt
            .compareTo(_foods[b.foodItemId]!.expiresAt);
        if (expCmp != 0) return expCmp;
      }
      final createdCmp = b.createdAt.compareTo(a.createdAt);
      if (createdCmp != 0) return createdCmp;
      return b.id.compareTo(a.id);
    });

    final offers = <FoodOffer>[];
    for (var i = 0; i < matching.length; i++) {
      offers.add(
        _buildOffer(
          matching[i],
          currentUserId: user.id,
          origin: origin,
          pinNumber: i + 1,
        ),
      );
    }
    return offers;
  }

  String _validatePostDescription(String raw) {
    final trimmed = raw.trim();
    if (trimmed.length < 10) {
      throw const ApiException(
        statusCode: 400,
        message: 'Petunjuk pengambilan minimal 10 karakter.',
        fieldErrors: <String, List<String>>{
          'description': <String>['Petunjuk pengambilan minimal 10 karakter.'],
        },
      );
    }
    if (trimmed.length > 1000) {
      throw const ApiException(
        statusCode: 400,
        message: 'Petunjuk pengambilan maksimal 1000 karakter.',
        fieldErrors: <String, List<String>>{
          'description': <String>[
            'Petunjuk pengambilan maksimal 1000 karakter.',
          ],
        },
      );
    }
    return trimmed;
  }

  @override
  Future<FoodOffer> createPost({
    required String foodItemId,
    required String locationId,
    required String description,
  }) async {
    final user = _requireCurrentUser();
    final food = _foods[foodItemId];
    if (food == null || food.ownerId != user.id) {
      throw const ApiException(
        statusCode: 400,
        message: 'Pilih makanan milik akunmu sendiri.',
        fieldErrors: <String, List<String>>{
          'food_item': <String>['Pilih makanan milik akunmu sendiri.'],
        },
      );
    }
    if (food.status != FoodStatus.stored ||
        _isDateExpired(food.expiresAt) ||
        _posts.values.any((p) => p.foodItemId == food.id && p.isActive)) {
      throw const ApiException(
        statusCode: 400,
        message:
            'Makanan harus berstatus Tersimpan, belum kedaluwarsa, dan belum memiliki penawaran aktif.',
        fieldErrors: <String, List<String>>{
          'food_item': <String>[
            'Makanan tidak memenuhi syarat untuk dibagikan.',
          ],
        },
      );
    }

    final loc = _locations[locationId];
    if (loc == null || loc.ownerId != user.id) {
      throw const ApiException(
        statusCode: 400,
        message: 'Pilih lokasi milik akunmu sendiri.',
        fieldErrors: <String, List<String>>{
          'location': <String>['Pilih lokasi milik akunmu sendiri.'],
        },
      );
    }

    final cleanDesc = _validatePostDescription(description);
    final now = _clock();
    final postId = '${_nextPostId++}';
    final record = _LocalPostRecord(
      id: postId,
      foodItemId: food.id,
      locationId: loc.id,
      description: cleanDesc,
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );
    _posts[postId] = record;
    _foods[food.id] = food.copyWith(
      status: FoodStatus.offered,
      updatedAt: now,
    );

    return _buildOffer(
      record,
      currentUserId: user.id,
      origin: _originForUser(user),
      pinNumber: 1,
    );
  }

  @override
  Future<FoodOffer> updatePost(
    String id, {
    required String locationId,
    required String description,
  }) async {
    final user = _requireCurrentUser();
    final post = _posts[id];
    final food = post != null ? _foods[post.foodItemId] : null;
    if (post == null || food == null || food.ownerId != user.id) {
      throw const ApiException(
        statusCode: 404,
        message: 'Penawaran tidak ditemukan.',
      );
    }
    if (!post.isActive) {
      throw const ApiException(
        statusCode: 400,
        message: 'Penawaran sudah tidak aktif.',
      );
    }
    final loc = _locations[locationId];
    if (loc == null || loc.ownerId != user.id) {
      throw const ApiException(
        statusCode: 400,
        message: 'Pilih lokasi milik akunmu sendiri.',
        fieldErrors: <String, List<String>>{
          'location': <String>['Pilih lokasi milik akunmu sendiri.'],
        },
      );
    }
    post.locationId = loc.id;
    post.description = _validatePostDescription(description);
    post.updatedAt = _clock();
    return _buildOffer(
      post,
      currentUserId: user.id,
      origin: _originForUser(user),
      pinNumber: 1,
    );
  }

  @override
  Future<void> deletePost(String id) async {
    final user = _requireCurrentUser();
    final post = _posts[id];
    final food = post != null ? _foods[post.foodItemId] : null;
    if (post == null || food == null || food.ownerId != user.id) {
      throw const ApiException(
        statusCode: 404,
        message: 'Penawaran tidak ditemukan.',
      );
    }
    if (post.isActive && food.status == FoodStatus.offered) {
      _foods[food.id] = food.copyWith(
        status: FoodStatus.stored,
        updatedAt: _clock(),
      );
    }
    _posts.remove(id);
  }

  @override
  Future<FoodOffer> completePost(String id) async {
    final user = _requireCurrentUser();
    final post = _posts[id];
    final food = post != null ? _foods[post.foodItemId] : null;
    if (post == null || food == null || food.ownerId != user.id) {
      throw const ApiException(
        statusCode: 404,
        message: 'Penawaran tidak ditemukan.',
      );
    }
    if (!post.isActive) {
      throw const ApiException(
        statusCode: 400,
        message: 'Penawaran sudah tidak aktif.',
      );
    }
    final now = _clock();
    post.isActive = false;
    post.updatedAt = now;
    _foods[food.id] = food.copyWith(
      status: FoodStatus.consumed,
      updatedAt: now,
    );
    return _buildOffer(
      post,
      currentUserId: user.id,
      origin: _originForUser(user),
      pinNumber: 1,
    );
  }

  RefreshRemindersResult _generateReminders({
    required int recipientId,
    FoodItem? foodItem,
    bool markEmailSentIfValid = false,
  }) {
    final today = _today;
    final now = _clock();
    var checked = 0;
    var created = 0;

    for (final days in _reminderDays) {
      final targetDate = today.add(Duration(days: days));
      final eligible = _foods.values.where((f) {
        if (f.ownerId != recipientId) return false;
        if (foodItem != null && f.id != foodItem.id) return false;
        if (f.status != FoodStatus.stored && f.status != FoodStatus.offered) {
          return false;
        }
        final exp = DateTime(
          f.expiresAt.year,
          f.expiresAt.month,
          f.expiresAt.day,
        );
        return exp == targetDate;
      });

      for (final food in eligible) {
        checked += 1;
        final exists = _notifications.any(
          (n) =>
              n.recipientId == recipientId &&
              n.foodItemId == food.id &&
              n.reminderDays == days &&
              n.expiryDate == food.expiresAt,
        );
        if (exists) continue;

        final user = _users[recipientId];
        final emailValid = user != null && user.profile.hasValidEmail;
        final status = markEmailSentIfValid
            ? (emailValid ? EmailStatus.sent : EmailStatus.skipped)
            : EmailStatus.pending;

        final dd = food.expiresAt.day.toString().padLeft(2, '0');
        final mm = food.expiresAt.month.toString().padLeft(2, '0');
        final yyyy = food.expiresAt.year.toString().padLeft(4, '0');

        _notifications.add(
          _LocalNotificationRecord(
            id: '${_nextNotificationId++}',
            recipientId: recipientId,
            foodItemId: food.id,
            foodName: food.name,
            title: 'Pengingat H-$days: ${food.name}',
            body:
                '${food.name} diperkirakan kedaluwarsa $days hari lagi, pada $dd/$mm/$yyyy. '
                'Periksa kondisi makanan dan tentukan langkah berikutnya.',
            isRead: false,
            createdAt: now,
            reminderDays: days,
            expiryDate: food.expiresAt,
            emailStatus: status,
            emailSentAt: status == EmailStatus.sent ? now : null,
          ),
        );
        created += 1;
      }
    }

    return RefreshRemindersResult(checked: checked, created: created);
  }

  AppNotification _toNotification(_LocalNotificationRecord r) {
    return AppNotification(
      id: r.id,
      foodItemId: r.foodItemId,
      foodName: r.foodName,
      title: r.title,
      body: r.body,
      isRead: r.isRead,
      createdAt: r.createdAt,
      reminderDays: r.reminderDays,
      expiryDate: r.expiryDate,
      emailStatus: r.emailStatus,
      emailSentAt: r.emailSentAt,
    );
  }

  @override
  Future<List<AppNotification>> listNotifications() async {
    final user = _requireCurrentUser();
    _generateReminders(recipientId: user.id);
    final list = _notifications
        .where((n) => n.recipientId == user.id)
        .toList()
      ..sort((a, b) {
        final cmp = b.createdAt.compareTo(a.createdAt);
        return cmp != 0 ? cmp : b.id.compareTo(a.id);
      });
    return list.map(_toNotification).toList(growable: false);
  }

  @override
  Future<AppNotification> markNotificationRead(String id) async {
    final user = _requireCurrentUser();
    final idx = _notifications.indexWhere(
      (n) => n.id == id && n.recipientId == user.id,
    );
    if (idx == -1) {
      throw const ApiException(
        statusCode: 404,
        message: 'Notifikasi tidak ditemukan.',
      );
    }
    _notifications[idx].isRead = true;
    return _toNotification(_notifications[idx]);
  }

  @override
  Future<RefreshRemindersResult> refreshNotifications() async {
    final user = _requireCurrentUser();
    return _generateReminders(recipientId: user.id);
  }
}
