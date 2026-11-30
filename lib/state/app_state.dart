import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import '../models/app_notification.dart';
import '../models/donor_contact.dart';
import '../models/food_item.dart';
import '../models/food_offer.dart';
import '../models/saved_location.dart';
import '../models/user_profile.dart';
import '../services/api_client.dart';
import '../services/api_config.dart';
import '../services/local_repository.dart';
import '../services/nominatim_service.dart';
import '../services/remote_repository.dart';
import '../services/session_storage.dart';
import '../services/titiklapar_repository.dart';

/// Paginated, filtered, and sorted result for Papan Berbagi (6 per page).
class BoardOffersPage {
  const BoardOffersPage({
    required this.offers,
    required this.totalCount,
    required this.allCount,
    required this.visibleCount,
    required this.pageNumber,
    required this.hasMore,
    required this.hasOrigin,
    required this.effectiveRadiusKm,
    required this.effectiveSortBy,
  });

  final List<FoodOffer> offers;
  final int totalCount;
  final int allCount;
  final int visibleCount;
  final int pageNumber;
  final bool hasMore;
  final bool hasOrigin;
  final int? effectiveRadiusKm;
  final String effectiveSortBy;
}

/// Central reactive application state for TitikLapar.
class AppState extends ChangeNotifier {
  AppState({
    TitikLaparRepository? repository,
    ApiConfig? apiConfig,
    SessionStorage? sessionStorage,
    NominatimService? nominatimService,
    this._httpClient,
    bool startAuthenticated = false,
  })  : _customRepository = repository,
        _apiConfig = apiConfig ?? const ApiConfig(),
        _sessionStorage = sessionStorage ?? MemorySessionStorage(),
        _nominatimService = nominatimService ?? NominatimService(),
        _isAuthenticated = startAuthenticated {
    _repository = _customRepository ?? _buildRepositoryForConfig(_apiConfig);
    if (_isAuthenticated && _repository is LocalTitikLaparRepository) {
      _hydrateSyncFromLocal(_repository as LocalTitikLaparRepository);
    }
  }

  static const int offersPerPage = 6;

  final TitikLaparRepository? _customRepository;
  final SessionStorage _sessionStorage;
  final NominatimService _nominatimService;
  final http.Client? _httpClient;

  late TitikLaparRepository _repository;
  ApiConfig _apiConfig;

  String? _token;
  int? _userId;
  bool _isAuthenticated;
  bool _isLoading = false;
  String? _errorMessage;
  int _selectedTabIndex = 0;
  String? _focusedOfferIdForMap;

  UserProfile _profile = const UserProfile();
  List<FoodItem> _foods = <FoodItem>[];
  List<SavedLocation> _locations = <SavedLocation>[];
  List<FoodOffer> _offers = <FoodOffer>[];
  List<MapPin> _mapPins = <MapPin>[];
  List<AppNotification> _notifications = <AppNotification>[];

  TitikLaparRepository get repository => _repository;
  ApiConfig get apiConfig => _apiConfig;
  String? get authToken => _token;
  int? get currentUserId => _userId;
  bool get isAuthenticated => _isAuthenticated;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  int get selectedTabIndex => _selectedTabIndex;
  String? get focusedOfferIdForMap => _focusedOfferIdForMap;
  UserProfile get profile => _profile;

  UnmodifiableListView<FoodItem> get foods => UnmodifiableListView(_foods);
  UnmodifiableListView<SavedLocation> get locations =>
      UnmodifiableListView(_locations);
  UnmodifiableListView<FoodOffer> get offers => UnmodifiableListView(_offers);
  UnmodifiableListView<MapPin> get mapPins => UnmodifiableListView(_mapPins);
  UnmodifiableListView<AppNotification> get notifications =>
      UnmodifiableListView(_notifications);

  /// User's selected default location, or `null` if none is chosen.
  SavedLocation? get defaultLocation {
    final defId = _profile.defaultLocationId;
    if (defId == null || defId.isEmpty) return null;
    for (final loc in _locations) {
      if (loc.id == defId) return loc;
    }
    return null;
  }

  /// Active pins grouped by identical 3-decimal public coordinates.
  List<MapPinCluster> get clusteredMapPins => MapPinCluster.groupPins(_mapPins);

  // Exact `TitikLapar/views.py` dashboard getters.
  bool _needsAttention(FoodItem item) {
    if (item.status != FoodStatus.stored && item.status != FoodStatus.offered) {
      return false;
    }
    final days = item.daysUntilExpiration;
    return days >= 0 && days <= 3;
  }

  int get storedCount =>
      _foods.where((item) => item.status == FoodStatus.stored).length;

  int get attentionCount => _foods.where(_needsAttention).length;

  List<FoodItem> get attentionFoods {
    final matching = _foods.where(_needsAttention).toList()
      ..sort((a, b) {
        final expCmp = a.expiresAt.compareTo(b.expiresAt);
        return expCmp != 0 ? expCmp : a.id.compareTo(b.id);
      });
    return matching.take(3).toList(growable: false);
  }

  List<FoodOffer> get myActiveOffers {
    final matching = _offers
        .where((offer) => offer.isMine && offer.isActive && !offer.isExpired)
        .toList()
      ..sort((a, b) {
        final expCmp = a.expirationDate.compareTo(b.expirationDate);
        return expCmp != 0 ? expCmp : a.id.compareTo(b.id);
      });
    return matching.take(3).toList(growable: false);
  }

  int get sharedCount => _offers
      .where((offer) => offer.isMine && offer.isActive && !offer.isExpired)
      .length;

  List<AppNotification> get quickNotifications =>
      _notifications.where((item) => !item.isRead).take(3).toList(growable: false);

  /// Active foods approaching expiry (`<= 3` days, including expired active foods).
  List<FoodItem> get urgentFoods => _foods
      .where(
        (item) =>
            item.status != FoodStatus.consumed &&
            (item.urgency == ExpiryUrgency.bahaya ||
                item.urgency == ExpiryUrgency.mendesak),
      )
      .toList(growable: false);

  /// Foods eligible to be shared via `SharedPostForm` (`STORED` and not expired).
  List<FoodItem> get shareableFoods => _foods
      .where((item) => item.status == FoodStatus.stored && !item.isExpired)
      .toList(growable: false);

  List<FoodOffer> get communityOffers =>
      _offers.where((offer) => !offer.isMine).toList(growable: false);

  List<FoodOffer> get myOffers =>
      _offers.where((offer) => offer.isMine).toList(growable: false);

  int get unreadNotificationCount =>
      _notifications.where((item) => !item.isRead).length;

  TitikLaparRepository _buildRepositoryForConfig(ApiConfig config) {
    if (config.isLocalDemo) {
      return LocalTitikLaparRepository();
    }
    final client = TitikApiClient(
      client: _httpClient,
      baseUrlProvider: () => _apiConfig.normalizedBaseUrl,
      tokenProvider: () => _token,
    );
    return RemoteTitikLaparRepository(
      apiClient: client,
      currentUserIdProvider: () => _userId,
    );
  }

  void _hydrateSyncFromLocal(LocalTitikLaparRepository local) {
    _userId = local.currentUserId;
    _profile = local.syncProfileSnapshot();
    _foods = local.syncFoodsSnapshot();
    _locations = local.syncLocationsSnapshot();
    _offers = local.syncPostsSnapshot();
    _mapPins = local.syncMapPinsSnapshot();
    _notifications = local.syncNotificationsSnapshot();
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  Future<T> _runTask<T>(Future<T> Function() action) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      return await action();
    } catch (err) {
      _errorMessage = err.toString();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Switches between [ApiMode.localDemo] and [ApiMode.liveBackend], persisting config.
  Future<void> switchConfig(ApiConfig newConfig) async {
    if (_apiConfig == newConfig && _customRepository == null) return;
    _apiConfig = newConfig;
    if (_customRepository == null) {
      _repository = _buildRepositoryForConfig(newConfig);
    }
    _token = null;
    _userId = null;
    _isAuthenticated = false;
    _selectedTabIndex = 0;
    _focusedOfferIdForMap = null;
    _foods = <FoodItem>[];
    _locations = <SavedLocation>[];
    _offers = <FoodOffer>[];
    _mapPins = <MapPin>[];
    _notifications = <AppNotification>[];
    _profile = const UserProfile();
    _errorMessage = null;

    await _sessionStorage.save(
      SessionData(
        mode: _apiConfig.mode,
        baseUrl: _apiConfig.normalizedBaseUrl,
      ),
    );
    notifyListeners();
  }

  /// Restores saved server config and DRF token session on app launch.
  Future<bool> restoreSession() async {
    final saved = await _sessionStorage.load();
    _apiConfig = saved.apiConfig;
    if (_customRepository == null) {
      _repository = _buildRepositoryForConfig(_apiConfig);
    }

    if (_apiConfig.isLocalDemo) {
      if (saved.hasToken) {
        _token = saved.token;
        _userId = saved.userId ?? 1;
        _isAuthenticated = true;
        if (_repository is LocalTitikLaparRepository) {
          _hydrateSyncFromLocal(_repository as LocalTitikLaparRepository);
        }
        await loadAll();
        return true;
      }
      notifyListeners();
      return false;
    }

    if (!saved.hasToken) {
      _isAuthenticated = false;
      notifyListeners();
      return false;
    }

    _token = saved.token;
    _userId = saved.userId;
    try {
      await loadAll();
      _isAuthenticated = true;
      notifyListeners();
      return true;
    } catch (_) {
      _token = null;
      _userId = null;
      _isAuthenticated = false;
      await _sessionStorage.clearAuth();
      notifyListeners();
      return false;
    }
  }

  /// Fetches profile, locations, foods, posts, pins, and notifications.
  Future<void> loadAll() async {
    await _runTask(() async {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        _repository.getProfile(),
        _repository.listLocations(),
        _repository.listFoods(),
        _repository.listPosts(),
        _repository.getMapPins(),
        _repository.listNotifications(),
      ]);

      final loadedProfile = results[0] as UserProfile;
      final loadedLocations = results[1] as List<SavedLocation>;
      final loadedFoods = results[2] as List<FoodItem>;
      final loadedOffers = results[3] as List<FoodOffer>;
      final loadedPins = results[4] as List<MapPin>;
      final loadedNotifications = results[5] as List<AppNotification>;

      _locations = loadedLocations;
      _foods = loadedFoods;
      _mapPins = loadedPins;
      _notifications = loadedNotifications;

      SavedLocation? defaultLoc;
      if (loadedProfile.defaultLocationId != null) {
        for (final loc in loadedLocations) {
          if (loc.id == loadedProfile.defaultLocationId) {
            defaultLoc = loc;
            break;
          }
        }
      }

      _profile = loadedProfile.copyWith(
        area: defaultLoc?.areaName ?? 'Belum memilih lokasi bawaan',
        savedCount: loadedProfile.savedCount > 0
            ? loadedProfile.savedCount
            : loadedFoods
                .where((f) => f.status == FoodStatus.consumed)
                .length,
        sharedCount: loadedProfile.sharedCount > 0
            ? loadedProfile.sharedCount
            : loadedOffers.where((o) => o.isMine).length,
      );

      _offers = _enrichOffers(loadedOffers, defaultLoc);
    });
  }

  List<FoodOffer> _enrichOffers(
    List<FoodOffer> rawOffers,
    SavedLocation? origin,
  ) {
    final foodById = <String, FoodItem>{
      for (final f in _foods) f.id: f,
    };
    return <FoodOffer>[
      for (var i = 0; i < rawOffers.length; i++)
        _enrichSingleOffer(
          rawOffers[i],
          pinNumber: i + 1,
          foodById: foodById,
          origin: origin,
        ),
    ];
  }

  FoodOffer _enrichSingleOffer(
    FoodOffer offer, {
    required int pinNumber,
    required Map<String, FoodItem> foodById,
    required SavedLocation? origin,
  }) {
    final ownedFood = foodById[offer.foodItemId];
    double? dist = offer.distanceKm;
    if (dist == null && origin != null) {
      final (pubLat, pubLon) = publicCoordinates(offer.latitude, offer.longitude);
      dist = distanceKm(origin.latitude, origin.longitude, pubLat, pubLon);
    }
    return offer.copyWith(
      pinNumber: pinNumber,
      category: ownedFood?.category ?? offer.category,
      imageUrl: ownedFood != null && ownedFood.imageUrl.isNotEmpty
          ? ownedFood.imageUrl
          : offer.imageUrl,
      distanceKm: dist,
      clearDistanceKm: dist == null,
      distanceLabel: dist != null ? formatDistance(dist) : offer.areaLabel,
    );
  }

  FoodItem? getFoodById(String id) {
    for (final item in _foods) {
      if (item.id == id) return item;
    }
    return null;
  }

  SavedLocation? getLocationById(String id) {
    for (final loc in _locations) {
      if (loc.id == id) return loc;
    }
    return null;
  }

  FoodOffer? getOfferById(String id) {
    for (final offer in _offers) {
      if (offer.id == id) return offer;
    }
    return null;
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

  /// Exact mirror of `SharedPost/services.py:get_board_context` with 6/page pagination.
  BoardOffersPage getBoardOffers({
    String query = '',
    FoodCategory? category,
    bool mineOnly = false,
    int? radiusKm,
    String sortBy = 'nearest',
    int page = 1,
  }) {
    final origin = defaultLocation;
    final hasOrigin = origin != null;
    const allowedRadius = <int>{1, 2, 5, 10};
    final effectiveRadiusKm =
        hasOrigin && radiusKm != null && allowedRadius.contains(radiusKm)
            ? radiusKm
            : null;
    final effectiveSort =
        hasOrigin && sortBy == 'nearest' ? 'nearest' : 'newest';

    final cleanQuery = query.trim().toLowerCase();
    final filtered = <FoodOffer>[];

    for (final offer in _offers) {
      if (!offer.isActive || offer.isExpired) continue;
      if (category != null && offer.category != category) continue;
      if (cleanQuery.isNotEmpty) {
        final inTitle = offer.title.toLowerCase().contains(cleanQuery);
        final inArea = offer.areaLabel.toLowerCase().contains(cleanQuery);
        if (!inTitle && !inArea) continue;
      }

      double? dist = offer.distanceKm;
      if (hasOrigin) {
        final (pubLat, pubLon) =
            publicCoordinates(offer.latitude, offer.longitude);
        dist = distanceKm(origin.latitude, origin.longitude, pubLat, pubLon);
        if (effectiveRadiusKm != null && dist > effectiveRadiusKm) {
          continue;
        }
      }

      filtered.add(
        offer.copyWith(
          distanceKm: hasOrigin ? dist : null,
          clearDistanceKm: !hasOrigin,
          distanceLabel:
              hasOrigin && dist != null ? formatDistance(dist) : offer.areaLabel,
        ),
      );
    }

    final allCount = filtered.length;
    var scoped = mineOnly
        ? filtered.where((offer) => offer.isMine).toList()
        : filtered;

    // Sort by newest first (`-created_at`), then stabilize nearest if requested.
    scoped.sort((a, b) {
      final createdCmp = b.createdAt.compareTo(a.createdAt);
      return createdCmp != 0 ? createdCmp : b.id.compareTo(a.id);
    });
    if (effectiveSort == 'nearest' && hasOrigin) {
      scoped.sort((a, b) {
        final da = a.distanceKm ?? double.infinity;
        final db = b.distanceKm ?? double.infinity;
        return da.compareTo(db);
      });
    }

    final safePage = page < 1 ? 1 : page;
    final totalCount = scoped.length;
    final maxVisible = math.min(safePage * offersPerPage, totalCount);
    final shown = scoped.take(maxVisible).toList(growable: false);

    return BoardOffersPage(
      offers: shown,
      totalCount: totalCount,
      allCount: allCount,
      visibleCount: shown.length,
      pageNumber: safePage,
      hasMore: shown.length < totalCount,
      hasOrigin: hasOrigin,
      effectiveRadiusKm: effectiveRadiusKm,
      effectiveSortBy: effectiveSort,
    );
  }

  Future<RegisterResult> register({
    required String username,
    required String email,
    required String password1,
    required String password2,
  }) async {
    return _runTask(() async {
      return _repository.register(
        username: username,
        email: email,
        password1: password1,
        password2: password2,
      );
    });
  }

  Future<AuthSessionResult> login({
    required String username,
    required String password,
  }) async {
    return _runTask(() async {
      final session = await _repository.login(
        username: username,
        password: password,
      );
      _token = session.token;
      _userId = session.userId;
      _isAuthenticated = true;
      await _sessionStorage.save(
        SessionData(
          token: session.token,
          userId: session.userId,
          username: session.username,
          mode: _apiConfig.mode,
          baseUrl: _apiConfig.normalizedBaseUrl,
        ),
      );
      await _reloadQuietly();
      return session;
    });
  }

  /// Enters the offline demo experience as the preloaded `nadia` account.
  Future<void> enterPreview() async {
    if (!_apiConfig.isLocalDemo) {
      await switchConfig(const ApiConfig(mode: ApiMode.localDemo));
    }
    _token = 'local-demo-token-1';
    _userId = 1;
    _isAuthenticated = true;
    if (_repository is LocalTitikLaparRepository) {
      _hydrateSyncFromLocal(_repository as LocalTitikLaparRepository);
    }
    await _sessionStorage.save(
      SessionData(
        token: _token,
        userId: _userId,
        username: _profile.username,
        mode: _apiConfig.mode,
        baseUrl: _apiConfig.normalizedBaseUrl,
      ),
    );
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      if (_isAuthenticated) {
        await _repository.logout();
      }
    } catch (_) {
      // Clear local session regardless of network errors during logout.
    } finally {
      _token = null;
      _userId = null;
      _isAuthenticated = false;
      _selectedTabIndex = 0;
      _focusedOfferIdForMap = null;
      await _sessionStorage.clearAuth();
      notifyListeners();
    }
  }

  Future<void> deleteAccount({
    required String password,
    required bool confirm,
  }) async {
    await _runTask(() async {
      await _repository.deleteAccount(password: password, confirm: confirm);
      _token = null;
      _userId = null;
      _isAuthenticated = false;
      _selectedTabIndex = 0;
      _focusedOfferIdForMap = null;
      _foods = <FoodItem>[];
      _locations = <SavedLocation>[];
      _offers = <FoodOffer>[];
      _mapPins = <MapPin>[];
      _notifications = <AppNotification>[];
      _profile = const UserProfile();
      await _sessionStorage.clearAuth();
    });
  }

  Future<void> _reloadQuietly() async {
    final results = await Future.wait<dynamic>(<Future<dynamic>>[
      _repository.getProfile(),
      _repository.listLocations(),
      _repository.listFoods(),
      _repository.listPosts(),
      _repository.getMapPins(),
      _repository.listNotifications(),
    ]);
    final loadedProfile = results[0] as UserProfile;
    _locations = results[1] as List<SavedLocation>;
    _foods = results[2] as List<FoodItem>;
    final loadedOffers = results[3] as List<FoodOffer>;
    _mapPins = results[4] as List<MapPin>;
    _notifications = results[5] as List<AppNotification>;

    SavedLocation? defLoc;
    if (loadedProfile.defaultLocationId != null) {
      defLoc = getLocationById(loadedProfile.defaultLocationId!);
    }
    _profile = loadedProfile.copyWith(
      area: defLoc?.areaName ?? 'Belum memilih lokasi bawaan',
    );
    _offers = _enrichOffers(loadedOffers, defLoc);
  }

  Future<void> refreshFoods({String? search, String? ordering}) async {
    await _runTask(() async {
      _foods = await _repository.listFoods(search: search, ordering: ordering);
    });
  }

  Future<FoodItem> addFood({
    required String name,
    required FoodCategory category,
    DateTime? purchasedAt,
    DateTime? expiresAt,
    String imageUrl = '',
    String notes = '',
    bool isEstimated = false,
  }) async {
    return _runTask(() async {
      final created = await _repository.createFood(
        name: name,
        category: category,
        purchaseDate: purchasedAt,
        expirationDate: expiresAt,
        imageUrl: imageUrl,
        notes: notes,
        isEstimated: isEstimated,
      );
      _foods = <FoodItem>[created, ..._foods];
      _notifications = await _repository.listNotifications();
      return created;
    });
  }

  Future<FoodItem> updateFood(FoodItem updated) async {
    return _runTask(() async {
      final saved = await _repository.updateFood(
        updated.id,
        name: updated.name,
        category: updated.category,
        purchaseDate: updated.purchasedAt,
        expirationDate: updated.expiresAt,
        imageUrl: updated.imageUrl,
        notes: updated.notes,
        isEstimated: updated.isEstimated,
      );
      await _reloadQuietly();
      return saved;
    });
  }

  Future<FoodItem> changeFoodStatus(String id, FoodStatus status) async {
    return _runTask(() async {
      final saved = await _repository.changeFoodStatus(id, status);
      await _reloadQuietly();
      return saved;
    });
  }

  Future<FoodItem?> consumeFood(String id) async {
    return changeFoodStatus(id, FoodStatus.consumed);
  }

  Future<void> deleteFood(String id) async {
    await _runTask(() async {
      await _repository.deleteFood(id);
      await _reloadQuietly();
    });
  }

  Future<void> refreshLocations({String? search}) async {
    await _runTask(() async {
      _locations = await _repository.listLocations(search: search);
    });
  }

  Future<SavedLocation> createLocation({
    required String areaName,
    required double latitude,
    required double longitude,
    bool makeDefault = false,
  }) async {
    return _runTask(() async {
      final created = await _repository.createLocation(
        areaName: areaName,
        latitude: latitude,
        longitude: longitude,
      );
      if (makeDefault) {
        await _repository.setDefaultLocation(created.id);
      }
      await _reloadQuietly();
      return created;
    });
  }

  Future<SavedLocation> updateLocation(
    String id, {
    required String areaName,
    required double latitude,
    required double longitude,
    bool makeDefault = false,
  }) async {
    return _runTask(() async {
      final updated = await _repository.updateLocation(
        id,
        areaName: areaName,
        latitude: latitude,
        longitude: longitude,
      );
      if (makeDefault) {
        await _repository.setDefaultLocation(updated.id);
      }
      await _reloadQuietly();
      return updated;
    });
  }

  Future<void> deleteLocation(String id) async {
    await _runTask(() async {
      await _repository.deleteLocation(id);
      await _reloadQuietly();
    });
  }

  Future<void> setDefaultLocation(String locationId) async {
    await _runTask(() async {
      await _repository.setDefaultLocation(locationId);
      await _reloadQuietly();
    });
  }

  Future<void> refreshMapPins() async {
    await _runTask(() async {
      _mapPins = await _repository.getMapPins();
    });
  }

  Future<List<GeocodingCandidate>> searchAddress(String query) {
    return _nominatimService.search(
      query,
      offlineFallback: _apiConfig.isLocalDemo,
    );
  }

  Future<void> refreshPosts({
    String? search,
    FoodCategory? category,
    bool mineOnly = false,
    String? ordering,
  }) async {
    await _runTask(() async {
      final posts = await _repository.listPosts(
        search: search,
        category: category,
        mineOnly: mineOnly,
        ordering: ordering,
      );
      _offers = _enrichOffers(posts, defaultLocation);
    });
  }

  Future<FoodOffer> createOffer({
    required String foodItemId,
    required String locationId,
    required String description,
  }) async {
    return _runTask(() async {
      final created = await _repository.createPost(
        foodItemId: foodItemId,
        locationId: locationId,
        description: description,
      );
      await _reloadQuietly();
      return getOfferById(created.id) ?? created;
    });
  }

  Future<FoodOffer> updateOffer(
    String id, {
    required String locationId,
    required String description,
  }) async {
    return _runTask(() async {
      final updated = await _repository.updatePost(
        id,
        locationId: locationId,
        description: description,
      );
      await _reloadQuietly();
      return getOfferById(updated.id) ?? updated;
    });
  }

  Future<void> deleteOffer(String id) async {
    await _runTask(() async {
      await _repository.deletePost(id);
      if (_focusedOfferIdForMap == id) {
        _focusedOfferIdForMap = null;
      }
      await _reloadQuietly();
    });
  }

  Future<FoodOffer> completeOffer(String id) async {
    return _runTask(() async {
      final completed = await _repository.completePost(id);
      if (_focusedOfferIdForMap == id) {
        _focusedOfferIdForMap = null;
      }
      await _reloadQuietly();
      return completed;
    });
  }

  Future<DonorContact> getDonorContact(int userId) {
    return _repository.getDonorContact(userId);
  }

  Future<void> refreshNotifications() async {
    await _runTask(() async {
      await _repository.refreshNotifications();
      _notifications = await _repository.listNotifications();
    });
  }

  Future<AppNotification> markNotificationRead(String notificationId) async {
    return _runTask(() async {
      final updated = await _repository.markNotificationRead(notificationId);
      final idx = _notifications.indexWhere((n) => n.id == notificationId);
      if (idx != -1) {
        final copy = List<AppNotification>.from(_notifications);
        copy[idx] = updated;
        _notifications = copy;
      }
      return updated;
    });
  }

  Future<void> markAllNotificationsRead() async {
    await _runTask(() async {
      final unread = _notifications.where((n) => !n.isRead).toList();
      for (final item in unread) {
        await _repository.markNotificationRead(item.id);
      }
      _notifications = await _repository.listNotifications();
    });
  }

  Future<UserProfile> updateProfile({
    required String email,
    required String whatsappNumber,
    required String lineId,
    String? defaultLocationId,
  }) async {
    return _runTask(() async {
      final updated = await _repository.updateProfile(
        email: email,
        whatsappNumber: whatsappNumber,
        lineId: lineId,
        defaultLocationId: defaultLocationId,
      );
      await _reloadQuietly();
      return updated;
    });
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
