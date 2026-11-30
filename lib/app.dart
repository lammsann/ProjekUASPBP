import 'dart:async';

import 'package:flutter/material.dart';

import 'app_routes.dart';
import 'models/food_item.dart';
import 'models/food_offer.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/inventory/makananku_screen.dart';
import 'screens/inventory/tambah_makanan_screen.dart';
import 'screens/location/lokasi_tersimpan_screen.dart';
import 'screens/map/peta_berbagi_screen.dart';
import 'screens/notifications/notifikasi_screen.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/profile/edit_profil_screen.dart';
import 'screens/profile/profil_screen.dart';
import 'screens/profile/server_settings_sheet.dart';
import 'screens/sharing/buat_penawaran_screen.dart';
import 'screens/sharing/detail_penawaran_screen.dart';
import 'screens/sharing/papan_berbagi_screen.dart';
import 'services/session_storage.dart';
import 'state/app_state.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';

enum _AuthFlowStep {
  onboarding,
  login,
  register,
}

/// Root widget for the TitikLapar mobile application.
class TitikLaparApp extends StatefulWidget {
  const TitikLaparApp({
    super.key,
    this.initialState,
    this.skipOnboarding = false,
    this.restoreOnInit = true,
  });

  final AppState? initialState;
  final bool skipOnboarding;
  final bool restoreOnInit;

  @override
  State<TitikLaparApp> createState() => _TitikLaparAppState();
}

class _TitikLaparAppState extends State<TitikLaparApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final AppState _ownedState;
  late final bool _ownsState;
  _AuthFlowStep _authStep = _AuthFlowStep.onboarding;

  AppState get _appState => widget.initialState ?? _ownedState;

  @override
  void initState() {
    super.initState();
    _ownsState = widget.initialState == null;
    _ownedState = widget.initialState ??
        AppState(
          startAuthenticated: widget.skipOnboarding,
          sessionStorage: widget.restoreOnInit
              ? PrefsSessionStorage()
              : MemorySessionStorage(),
        );
    if (_ownsState && widget.restoreOnInit && !widget.skipOnboarding) {
      unawaited(_restoreSessionSafely());
    }
  }

  Future<void> _restoreSessionSafely() async {
    try {
      await _ownedState.restoreSession();
    } catch (_) {
      // Ignore storage plugin failures in headless widget tests.
    }
  }

  @override
  void dispose() {
    if (_ownsState) {
      _ownedState.dispose();
    }
    super.dispose();
  }

  NavigatorState? get _nav => _navigatorKey.currentState;

  void _pushPage(Widget page, {String? routeName}) {
    _nav?.push<void>(
      MaterialPageRoute<void>(
        settings: routeName != null ? RouteSettings(name: routeName) : null,
        builder: (_) => page,
      ),
    );
  }

  void _setAuthStep(_AuthFlowStep step) {
    setState(() {
      _authStep = step;
    });
  }

  void _openLocations() {
    _pushPage(
      const LokasiTersimpanScreen(),
      routeName: AppRoutes.locations,
    );
  }

  void _openEditProfile() {
    _pushPage(
      EditProfilScreen(onOpenLocations: _openLocations),
      routeName: AppRoutes.editProfile,
    );
  }

  void _openFoodDetail(FoodItem food) {
    final navContext = _navigatorKey.currentContext;
    if (navContext == null) return;
    unawaited(showFoodDetailSheet(navContext, food, _buildCallbacks()));
  }

  void _openServerSettings() {
    final navContext = _navigatorKey.currentContext;
    if (navContext == null) return;
    unawaited(showServerSettingsSheet(navContext));
  }

  void _openOnboardingFromApp() {
    _pushPage(
      OnboardingScreen(
        onRegister: () {
          unawaited(_appState.logout());
          _nav?.popUntil((route) => route.isFirst);
          _setAuthStep(_AuthFlowStep.register);
        },
        onLogin: () {
          unawaited(_appState.logout());
          _nav?.popUntil((route) => route.isFirst);
          _setAuthStep(_AuthFlowStep.login);
        },
        onPreview: () async {
          await _appState.enterPreview();
          _nav?.popUntil((route) => route.isFirst);
        },
      ),
      routeName: AppRoutes.onboarding,
    );
  }

  TitikRouteCallbacks _buildCallbacks() {
    return TitikRouteCallbacks(
      onOpenAddFood: () => _pushPage(
        const TambahMakananScreen(),
        routeName: AppRoutes.addFood,
      ),
      onOpenFoodDetail: _openFoodDetail,
      onEditFood: (FoodItem food) => _pushPage(
        TambahMakananScreen(initialItem: food),
        routeName: AppRoutes.editFood,
      ),
      onShareFood: (FoodItem food) => _pushPage(
        BuatPenawaranScreen(
          preselectedFoodId: food.id,
          onOpenLocations: _openLocations,
        ),
        routeName: AppRoutes.createOffer,
      ),
      onOpenCreateOffer: () => _pushPage(
        BuatPenawaranScreen(onOpenLocations: _openLocations),
        routeName: AppRoutes.createOffer,
      ),
      onOpenOfferDetail: (FoodOffer offer) => _pushPage(
        DetailPenawaranScreen(
          offerId: offer.id,
          onLihatLokasi: (String offerId) {
            _nav?.popUntil((route) => route.isFirst);
            _appState.focusOfferOnMap(offerId, switchToMapTab: true);
          },
          onEditOffer: (FoodOffer target) => _pushPage(
            BuatPenawaranScreen(
              initialOffer: target,
              onOpenLocations: _openLocations,
            ),
            routeName: AppRoutes.createOffer,
          ),
        ),
        routeName: AppRoutes.offerDetail,
      ),
      onOpenMapForOffer: (String offerId) {
        _nav?.popUntil((route) => route.isFirst);
        _appState.focusOfferOnMap(offerId, switchToMapTab: true);
      },
      onOpenLocations: _openLocations,
      onOpenNotifications: () => _pushPage(
        NotifikasiScreen(
          onOpenInventory: () {
            _nav?.popUntil((route) => route.isFirst);
            _appState.setTabIndex(1);
          },
          onOpenFoodDetail: _openFoodDetail,
          onOpenEditProfile: _openEditProfile,
        ),
        routeName: AppRoutes.notifications,
      ),
      onOpenProfile: () => _pushPage(
        ProfilScreen(callbacks: _buildCallbacks()),
        routeName: AppRoutes.profile,
      ),
      onOpenEditProfile: _openEditProfile,
      onOpenServerSettings: _openServerSettings,
      onDeleteAccountDone: () {
        _nav?.popUntil((route) => route.isFirst);
        _setAuthStep(_AuthFlowStep.login);
      },
      onOpenOnboarding: _openOnboardingFromApp,
      onOpenLogin: () {
        _nav?.popUntil((route) => route.isFirst);
        _setAuthStep(_AuthFlowStep.login);
      },
      onOpenRegister: () {
        _nav?.popUntil((route) => route.isFirst);
        _setAuthStep(_AuthFlowStep.register);
      },
      onEnterApp: () async {
        await _appState.enterPreview();
        _nav?.popUntil((route) => route.isFirst);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final callbacks = _buildCallbacks();

    return AppStateScope(
      state: _appState,
      child: AnimatedBuilder(
        animation: _appState,
        builder: (context, _) {
          return MaterialApp(
            title: 'TitikLapar',
            debugShowCheckedModeBanner: false,
            navigatorKey: _navigatorKey,
            theme: AppTheme.light,
            home: _buildRootScreen(callbacks),
          );
        },
      ),
    );
  }

  Widget _buildRootScreen(TitikRouteCallbacks callbacks) {
    if (_appState.isAuthenticated) {
      return MainShell(callbacks: callbacks);
    }

    return switch (_authStep) {
      _AuthFlowStep.onboarding => OnboardingScreen(
          onRegister: () => _setAuthStep(_AuthFlowStep.register),
          onLogin: () => _setAuthStep(_AuthFlowStep.login),
          onPreview: () => _appState.enterPreview(),
        ),
      _AuthFlowStep.login => LoginScreen(
          onLoginSuccess: () => setState(() {}),
          onGoToRegister: () => _setAuthStep(_AuthFlowStep.register),
          onBack: () => _setAuthStep(_AuthFlowStep.onboarding),
        ),
      _AuthFlowStep.register => RegisterScreen(
          onRegisterSuccess: () => setState(() {}),
          onGoToLogin: () => _setAuthStep(_AuthFlowStep.login),
          onBack: () => _setAuthStep(_AuthFlowStep.onboarding),
        ),
    };
  }
}

/// Primary 4-tab Material 3 shell after onboarding/authentication.
class MainShell extends StatelessWidget {
  const MainShell({
    super.key,
    required this.callbacks,
  });

  final TitikRouteCallbacks callbacks;

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final tabIndex = state.selectedTabIndex;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: IndexedStack(
        index: tabIndex,
        children: <Widget>[
          HomeScreen(
            callbacks: callbacks,
            onSwitchTab: state.setTabIndex,
          ),
          MakanankuScreen(callbacks: callbacks),
          PapanBerbagiScreen(callbacks: callbacks),
          PetaBerbagiScreen(callbacks: callbacks),
        ],
      ),
      floatingActionButton: _buildContextualFab(tabIndex),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(
            top: BorderSide(color: AppColors.divider, width: 1),
          ),
        ),
        child: NavigationBar(
          selectedIndex: tabIndex,
          onDestinationSelected: state.setTabIndex,
          destinations: const <NavigationDestination>[
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Beranda',
            ),
            NavigationDestination(
              icon: Icon(Icons.kitchen_outlined),
              selectedIcon: Icon(Icons.kitchen_rounded),
              label: 'Makananku',
            ),
            NavigationDestination(
              icon: Icon(Icons.volunteer_activism_outlined),
              selectedIcon: Icon(Icons.volunteer_activism_rounded),
              label: 'Berbagi',
            ),
            NavigationDestination(
              icon: Icon(Icons.map_outlined),
              selectedIcon: Icon(Icons.map_rounded),
              label: 'Peta',
            ),
          ],
        ),
      ),
    );
  }

  Widget? _buildContextualFab(int tabIndex) {
    if (tabIndex == 1 && callbacks.onOpenAddFood != null) {
      return FloatingActionButton.extended(
        key: const Key('main-shell-fab-add-food'),
        onPressed: callbacks.onOpenAddFood,
        backgroundColor: AppColors.teal,
        foregroundColor: AppColors.surface,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah'),
      );
    }
    if (tabIndex == 2 && callbacks.onOpenCreateOffer != null) {
      return FloatingActionButton.extended(
        key: const Key('main-shell-fab-create-offer'),
        onPressed: callbacks.onOpenCreateOffer,
        backgroundColor: AppColors.teal,
        foregroundColor: AppColors.surface,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tawarkan'),
      );
    }
    return null;
  }
}
