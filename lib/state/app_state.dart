import 'dart:collection';

import 'package:flutter/widgets.dart';

import '../models/app_notification.dart';
import '../models/food_item.dart';
import '../models/food_offer.dart';
import '../models/user_profile.dart';

/// Central reactive application state for TitikLapar.
class AppState extends ChangeNotifier {
  AppState({bool startAuthenticated = false})
      : _isAuthenticated = startAuthenticated;

  static final DateTime _demoReferenceDate = DateTime(2026, 9, 26);

  bool _isAuthenticated;
  int _selectedTabIndex = 0;
  String? _focusedOfferIdForMap;
  int _nextIdCounter = 100;

  UserProfile _profile = const UserProfile();

  final List<FoodItem> _foods = <FoodItem>[
    FoodItem(
      id: 'food-1',
      name: 'Bayam segar',
      category: FoodCategory.sayuran,
      purchasedAt: DateTime(2026, 9, 24),
      expiresAt: DateTime(2026, 9, 27),
      isEstimated: true,
      notes: 'Simpan di rak bawah kulkas dalam kantong berlubang.',
      referenceDate: _demoReferenceDate,
    ),
    FoodItem(
      id: 'food-2',
      name: 'Susu kedelai',
      category: FoodCategory.minuman,
      purchasedAt: DateTime(2026, 9, 24),
      expiresAt: DateTime(2026, 9, 29),
      isEstimated: true,
      notes: 'Sudah dibuka separuh, taruh di bagian pintu dalam yang dingin.',
      referenceDate: _demoReferenceDate,
    ),
    FoodItem(
      id: 'food-3',
      name: 'Roti gandum',
      category: FoodCategory.roti,
      purchasedAt: DateTime(2026, 9, 26),
      expiresAt: DateTime(2026, 10, 1),
      isEstimated: false,
      notes: 'Kemasan masih rapat, cocok untuk sarapan besok.',
      referenceDate: _demoReferenceDate,
    ),
  ];

  final List<FoodOffer> _offers = <FoodOffer>[
    const FoodOffer(
      id: 'offer-1',
      pinNumber: 1,
      title: 'Roti gandum, masih utuh',
      category: FoodCategory.roti,
      condition: 'Belum dibuka',
      deadlineLabel: '4 jam lagi',
      description: 'Beli dua, satu belum dibuka. Ambil di lobi kos putri.',
      areaLabel: 'Beji, Depok',
      pickupInstruction: 'Sore hari, konfirmasi lewat pesan',
      distanceMeters: 350,
      distanceLabel: '350 m',
      isMine: false,
      mapPosition: Offset(0.38, 0.36),
      ownerName: 'Rani P.',
      ownerContact: 'WhatsApp · 0813-2200-4110',
    ),
    const FoodOffer(
      id: 'offer-2',
      pinNumber: 2,
      title: 'Sayur sop siap dimasak',
      category: FoodCategory.sayuran,
      condition: 'Masih segar',
      deadlineLabel: 'Sampai 19.00',
      description: 'Wortel, kol, dan buncis. Sudah dicuci bersih.',
      areaLabel: 'Kukusan, Depok',
      pickupInstruction: 'Ambil di teras rumah, konfirmasi sebelum datang',
      distanceMeters: 800,
      distanceLabel: '800 m',
      isMine: false,
      mapPosition: Offset(0.24, 0.56),
      ownerName: 'Ibu Sari',
      ownerContact: 'WhatsApp · 0812-8891-3302',
    ),
    const FoodOffer(
      id: 'offer-3',
      pinNumber: 3,
      title: 'Susu kedelai 2 botol',
      category: FoodCategory.minuman,
      condition: 'Tersegel dingin',
      deadlineLabel: 'Besok pagi',
      description: 'Masih tersegel dan selalu disimpan dingin.',
      areaLabel: 'Pondok Cina, Depok',
      pickupInstruction: 'Bawa tas pendingin bila perlu, konfirmasi lewat WhatsApp',
      distanceMeters: 1200,
      distanceLabel: '1,2 km',
      isMine: false,
      mapPosition: Offset(0.74, 0.32),
      ownerName: 'Dimas A.',
      ownerContact: 'WhatsApp · 0856-9102-7741',
    ),
    const FoodOffer(
      id: 'offer-4',
      pinNumber: 4,
      title: 'Nasi putih masih hangat',
      category: FoodCategory.nasi,
      condition: 'Baru dimasak',
      deadlineLabel: '2 jam lagi',
      description:
          'Sisa nasi dari acara kecil, masih bersih dan layak. Bisa diambil di lantai 2.',
      areaLabel: 'Kukusan Teknik, Depok',
      pickupInstruction: 'Bawa wadah makan sendiri jika memungkinkan',
      distanceMeters: 500,
      distanceLabel: '500 m',
      isMine: false,
      mapPosition: Offset(0.30, 0.72),
      ownerName: 'Himpunan Kos',
      ownerContact: 'WhatsApp · 0819-4402-1190',
    ),
    const FoodOffer(
      id: 'offer-5',
      pinNumber: 5,
      title: 'Apel merah 6 buah',
      category: FoodCategory.buah,
      condition: 'Segar & mulus',
      deadlineLabel: '3 hari lagi',
      description: 'Dibeli terlalu banyak, masih segar dan mulus semua.',
      areaLabel: 'Danau UI / Beji',
      pickupInstruction: 'Temui di gerbang kos dekat Danau UI',
      distanceMeters: 950,
      distanceLabel: '950 m',
      isMine: false,
      mapPosition: Offset(0.64, 0.62),
      ownerName: 'Nanda K.',
      ownerContact: 'WhatsApp · 0811-7762-9080',
    ),
    const FoodOffer(
      id: 'offer-6',
      pinNumber: 6,
      title: 'Tempe orek buatan sendiri',
      category: FoodCategory.lauk,
      condition: 'Masak semalam',
      deadlineLabel: 'Sampai besok',
      description:
          'Dimasak semalam, bungkus besar. Siap diambil kapan saja hari ini.',
      areaLabel: 'Beji, Depok',
      pickupInstruction: 'Hubungi lewat WhatsApp sebelum ke rumah',
      distanceMeters: 0,
      distanceLabel: '0 m (lokasi saya)',
      isMine: true,
      mapPosition: Offset(0.50, 0.48),
      ownerName: 'Jane Doe',
      ownerContact: 'WhatsApp · 0812-3456-7890',
    ),
  ];

  final List<AppNotification> _notifications = <AppNotification>[
    const AppNotification(
      id: 'notif-1',
      categoryLabel: 'Pengingat makanan',
      title: 'Bayam segar mendekati perkiraan kedaluwarsa',
      body: 'Perkiraan besok. Periksa kondisinya dan tentukan langkah berikutnya.',
      timeLabel: 'Hari ini, 09.00',
      foodName: 'Bayam segar',
      isRead: false,
      relatedFoodId: 'food-1',
    ),
    const AppNotification(
      id: 'notif-2',
      categoryLabel: 'Pengingat makanan',
      title: 'Susu kedelai perlu diperhatikan',
      body: 'Perkiraan 3 hari lagi. Simpan sesuai petunjuk pada kemasan.',
      timeLabel: 'Hari ini, 09.00',
      foodName: 'Susu kedelai',
      isRead: false,
      relatedFoodId: 'food-2',
    ),
    const AppNotification(
      id: 'notif-3',
      categoryLabel: 'Pengingat makanan',
      title: 'Roti gandum mencapai perkiraan kedaluwarsa hari ini',
      body:
          'Periksa kondisi roti dan tentukan apakah masih layak dikonsumsi.',
      timeLabel: 'Hari ini, 08.00',
      foodName: 'Roti gandum',
      isRead: true,
      relatedFoodId: 'food-3',
    ),
  ];

  bool get isAuthenticated => _isAuthenticated;
  int get selectedTabIndex => _selectedTabIndex;
  String? get focusedOfferIdForMap => _focusedOfferIdForMap;
  UserProfile get profile => _profile;

  UnmodifiableListView<FoodItem> get foods => UnmodifiableListView(_foods);

  List<FoodItem> get urgentFoods => _foods
      .where(
        (item) =>
            item.urgency == ExpiryUrgency.bahaya ||
            item.urgency == ExpiryUrgency.mendesak,
      )
      .toList(growable: false);

  UnmodifiableListView<FoodOffer> get offers => UnmodifiableListView(_offers);

  List<FoodOffer> get communityOffers =>
      _offers.where((offer) => !offer.isMine).toList(growable: false);

  List<FoodOffer> get myOffers =>
      _offers.where((offer) => offer.isMine).toList(growable: false);

  UnmodifiableListView<AppNotification> get notifications =>
      UnmodifiableListView(_notifications);

  int get unreadNotificationCount =>
      _notifications.where((item) => !item.isRead).length;

  FoodItem? getFoodById(String id) {
    for (final item in _foods) {
      if (item.id == id) return item;
    }
    return null;
  }

  FoodOffer? getOfferById(String id) {
    for (final offer in _offers) {
      if (offer.id == id) return offer;
    }
    return null;
  }

  String _nextId(String prefix) {
    _nextIdCounter += 1;
    return '$prefix-$_nextIdCounter';
  }

  String _normalizeUsername(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return _profile.username;
    return trimmed.startsWith('@') ? trimmed : '@$trimmed';
  }

  void setTabIndex(int index) {
    if (index < 0 || index > 3 || _selectedTabIndex == index) return;
    _selectedTabIndex = index;
    notifyListeners();
  }

  void focusOfferOnMap(String? offerId, {bool switchToMapTab = false}) {
    _focusedOfferIdForMap = offerId;
    if (switchToMapTab) {
      _selectedTabIndex = 3;
    }
    notifyListeners();
  }

  void login({
    required String username,
    required String password,
  }) {
    final cleanUsername = username.trim();
    if (cleanUsername.isNotEmpty) {
      _profile = _profile.copyWith(
        username: _normalizeUsername(cleanUsername),
      );
    }
    _isAuthenticated = true;
    notifyListeners();
  }

  void register({
    required String displayName,
    required String username,
    required String area,
    required String whatsapp,
    required String password,
  }) {
    _profile = _profile.copyWith(
      displayName: displayName.trim().isEmpty
          ? _profile.displayName
          : displayName.trim(),
      username: _normalizeUsername(username),
      area: area.trim().isEmpty ? _profile.area : area.trim(),
      whatsapp: whatsapp.trim().isEmpty ? _profile.whatsapp : whatsapp.trim(),
    );
    _isAuthenticated = true;
    notifyListeners();
  }

  void enterPreview() {
    _isAuthenticated = true;
    notifyListeners();
  }

  void logout() {
    _isAuthenticated = false;
    _selectedTabIndex = 0;
    _focusedOfferIdForMap = null;
    notifyListeners();
  }

  FoodItem addFood({
    required String name,
    required FoodCategory category,
    required DateTime purchasedAt,
    DateTime? expiresAt,
    bool isEstimated = false,
    String notes = '',
  }) {
    final item = FoodItem(
      id: _nextId('food'),
      name: name.trim(),
      category: category,
      purchasedAt: purchasedAt,
      expiresAt: expiresAt,
      isEstimated: isEstimated,
      notes: notes.trim(),
    );
    _foods.insert(0, item);
    notifyListeners();
    return item;
  }

  void updateFood(FoodItem updated) {
    final idx = _foods.indexWhere((item) => item.id == updated.id);
    if (idx == -1) return;
    _foods[idx] = updated;
    notifyListeners();
  }

  /// Removes a food item as consumed/saved and returns it for undo support.
  FoodItem? consumeFood(String id) {
    final idx = _foods.indexWhere((item) => item.id == id);
    if (idx == -1) return null;
    final removed = _foods.removeAt(idx);
    _profile = _profile.copyWith(savedCount: _profile.savedCount + 1);
    notifyListeners();
    return removed;
  }

  /// Restores a previously consumed food item (e.g. from SnackBar Undo).
  void restoreFood(FoodItem item, {int? index}) {
    if (_foods.any((existing) => existing.id == item.id)) return;
    final insertAt =
        index != null ? index.clamp(0, _foods.length) : 0;
    _foods.insert(insertAt, item);
    _profile = _profile.copyWith(
      savedCount: _profile.savedCount > 0 ? _profile.savedCount - 1 : 0,
    );
    notifyListeners();
  }

  FoodOffer createOffer({
    required String title,
    required FoodCategory category,
    required String condition,
    required String deadlineLabel,
    required String description,
    required String areaLabel,
    String pickupInstruction = '',
    String? sourceFoodId,
  }) {
    final nextPin = _offers.isEmpty
        ? 1
        : _offers
                .map((offer) => offer.pinNumber)
                .reduce((a, b) => a > b ? a : b) +
            1;
    final offer = FoodOffer(
      id: _nextId('offer'),
      pinNumber: nextPin,
      title: title.trim(),
      category: category,
      condition: condition.trim().isEmpty ? 'Masih baik' : condition.trim(),
      deadlineLabel:
          deadlineLabel.trim().isEmpty ? 'Hari ini' : deadlineLabel.trim(),
      description: description.trim(),
      areaLabel: areaLabel.trim().isEmpty ? _profile.area : areaLabel.trim(),
      pickupInstruction: pickupInstruction.trim().isEmpty
          ? 'Konfirmasi melalui WhatsApp sebelum mengambil'
          : pickupInstruction.trim(),
      distanceMeters: 0,
      distanceLabel: '0 m (lokasi saya)',
      isMine: true,
      mapPosition: const Offset(0.50, 0.48),
      sourceFoodId: sourceFoodId,
      ownerName: _profile.displayName,
      ownerContact: '${_profile.contactLabel} · ${_profile.whatsapp}',
    );
    _offers.insert(0, offer);

    if (sourceFoodId != null) {
      final foodIdx = _foods.indexWhere((item) => item.id == sourceFoodId);
      if (foodIdx != -1) {
        _foods[foodIdx] = _foods[foodIdx].copyWith(isShared: true);
      }
    }

    _profile = _profile.copyWith(sharedCount: _profile.sharedCount + 1);
    notifyListeners();
    return offer;
  }

  void updateOffer(FoodOffer updated) {
    final idx = _offers.indexWhere((offer) => offer.id == updated.id);
    if (idx == -1) return;
    _offers[idx] = updated;
    notifyListeners();
  }

  void claimOffer(String offerId) {
    final idx = _offers.indexWhere((offer) => offer.id == offerId);
    if (idx == -1 || _offers[idx].isClaimed) return;
    _offers[idx] = _offers[idx].copyWith(isClaimed: true);
    _profile = _profile.copyWith(savedCount: _profile.savedCount + 1);
    notifyListeners();
  }

  void markOfferPickedUp(String offerId) {
    final idx = _offers.indexWhere((offer) => offer.id == offerId);
    if (idx == -1) return;
    _offers[idx] = _offers[idx].copyWith(
      isClaimed: true,
      isPickedUp: true,
    );
    notifyListeners();
  }

  void deleteOffer(String offerId) {
    final idx = _offers.indexWhere((offer) => offer.id == offerId);
    if (idx == -1) return;
    final removed = _offers.removeAt(idx);
    if (removed.sourceFoodId != null) {
      final foodIdx =
          _foods.indexWhere((item) => item.id == removed.sourceFoodId);
      if (foodIdx != -1) {
        _foods[foodIdx] = _foods[foodIdx].copyWith(isShared: false);
      }
    }
    if (_focusedOfferIdForMap == offerId) {
      _focusedOfferIdForMap = null;
    }
    notifyListeners();
  }

  void markNotificationRead(String notificationId) {
    final idx =
        _notifications.indexWhere((item) => item.id == notificationId);
    if (idx == -1 || _notifications[idx].isRead) return;
    _notifications[idx] = _notifications[idx].copyWith(isRead: true);
    notifyListeners();
  }

  void markAllNotificationsRead() {
    var changed = false;
    for (var i = 0; i < _notifications.length; i++) {
      if (!_notifications[i].isRead) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
        changed = true;
      }
    }
    if (changed) {
      notifyListeners();
    }
  }

  void updateProfile(UserProfile updated) {
    _profile = updated;
    notifyListeners();
  }

  void toggleReminders(bool enabled) {
    if (_profile.expiryRemindersEnabled == enabled) return;
    _profile = _profile.copyWith(expiryRemindersEnabled: enabled);
    notifyListeners();
  }
}

/// InheritedNotifier scope exposing [AppState] across the widget tree.
class AppStateScope extends InheritedNotifier<AppState> {
  const AppStateScope({
    super.key,
    required AppState state,
    required super.child,
  }) : super(notifier: state);

  /// Subscribes the calling widget to [AppState] updates.
  static AppState of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null, 'No AppStateScope found in widget tree.');
    return scope!.notifier!;
  }

  /// Reads [AppState] without registering a rebuild dependency.
  static AppState read(BuildContext context) {
    final scope =
        context.getInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null, 'No AppStateScope found in widget tree.');
    return scope!.notifier!;
  }
}
