import 'package:flutter/foundation.dart';

import 'models/food_item.dart';
import 'models/food_offer.dart';

/// Canonical named route constants for TitikLapar screens.
abstract final class AppRoutes {
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String register = '/register';
  static const String shell = '/app';
  static const String home = '/home';
  static const String inventory = '/inventory';
  static const String addFood = '/food/add';
  static const String editFood = '/food/edit';
  static const String sharing = '/sharing';
  static const String createOffer = '/offers/create';
  static const String offerDetail = '/offers/detail';
  static const String map = '/map';
  static const String notifications = '/notifications';
  static const String profile = '/profile';
  static const String editProfile = '/profile/edit';
}

typedef FoodItemCallback = void Function(FoodItem food);
typedef FoodOfferCallback = void Function(FoodOffer offer);
typedef OfferIdCallback = void Function(String offerId);

/// Strongly typed navigation callback contract shared across screen workers.
class TitikRouteCallbacks {
  const TitikRouteCallbacks({
    this.onOpenAddFood,
    this.onEditFood,
    this.onShareFood,
    this.onOpenCreateOffer,
    this.onOpenOfferDetail,
    this.onOpenMapForOffer,
    this.onOpenNotifications,
    this.onOpenProfile,
    this.onOpenEditProfile,
    this.onOpenOnboarding,
    this.onOpenLogin,
    this.onOpenRegister,
    this.onEnterApp,
  });

  final VoidCallback? onOpenAddFood;
  final FoodItemCallback? onEditFood;
  final FoodItemCallback? onShareFood;
  final VoidCallback? onOpenCreateOffer;
  final FoodOfferCallback? onOpenOfferDetail;
  final OfferIdCallback? onOpenMapForOffer;
  final VoidCallback? onOpenNotifications;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onOpenEditProfile;
  final VoidCallback? onOpenOnboarding;
  final VoidCallback? onOpenLogin;
  final VoidCallback? onOpenRegister;
  final VoidCallback? onEnterApp;
}
