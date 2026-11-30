import 'package:flutter/material.dart';

import 'food_item.dart';

/// Represents a community food-sharing offer on the board and neighborhood map.
class FoodOffer {
  const FoodOffer({
    required this.id,
    required this.pinNumber,
    required this.title,
    required this.category,
    required this.condition,
    required this.deadlineLabel,
    required this.description,
    required this.areaLabel,
    required this.pickupInstruction,
    required this.distanceMeters,
    required this.distanceLabel,
    required this.isMine,
    this.isClaimed = false,
    this.isPickedUp = false,
    required this.mapPosition,
    this.sourceFoodId,
    this.ownerName = 'Tetangga Sekitar',
    this.ownerContact = 'WhatsApp · Konfirmasi setelah klaim',
  });

  final String id;
  final int pinNumber;
  final String title;
  final FoodCategory category;
  final String condition;
  final String deadlineLabel;
  final String description;
  final String areaLabel;
  final String pickupInstruction;
  final int distanceMeters;
  final String distanceLabel;
  final bool isMine;
  final bool isClaimed;
  final bool isPickedUp;

  /// Normalized coordinates (0..1, 0..1) on the stylized Depok/Kukusan/Beji map.
  final Offset mapPosition;
  final String? sourceFoodId;
  final String ownerName;
  final String ownerContact;

  FoodOffer copyWith({
    String? id,
    int? pinNumber,
    String? title,
    FoodCategory? category,
    String? condition,
    String? deadlineLabel,
    String? description,
    String? areaLabel,
    String? pickupInstruction,
    int? distanceMeters,
    String? distanceLabel,
    bool? isMine,
    bool? isClaimed,
    bool? isPickedUp,
    Offset? mapPosition,
    String? sourceFoodId,
    bool clearSourceFoodId = false,
    String? ownerName,
    String? ownerContact,
  }) {
    return FoodOffer(
      id: id ?? this.id,
      pinNumber: pinNumber ?? this.pinNumber,
      title: title ?? this.title,
      category: category ?? this.category,
      condition: condition ?? this.condition,
      deadlineLabel: deadlineLabel ?? this.deadlineLabel,
      description: description ?? this.description,
      areaLabel: areaLabel ?? this.areaLabel,
      pickupInstruction: pickupInstruction ?? this.pickupInstruction,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      distanceLabel: distanceLabel ?? this.distanceLabel,
      isMine: isMine ?? this.isMine,
      isClaimed: isClaimed ?? this.isClaimed,
      isPickedUp: isPickedUp ?? this.isPickedUp,
      mapPosition: mapPosition ?? this.mapPosition,
      sourceFoodId:
          clearSourceFoodId ? null : (sourceFoodId ?? this.sourceFoodId),
      ownerName: ownerName ?? this.ownerName,
      ownerContact: ownerContact ?? this.ownerContact,
    );
  }
}
