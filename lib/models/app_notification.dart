/// Represents an expiry reminder or sharing update notification.
class AppNotification {
  const AppNotification({
    required this.id,
    this.categoryLabel = 'Pengingat makanan',
    required this.title,
    required this.body,
    required this.timeLabel,
    required this.foodName,
    required this.isRead,
    this.relatedFoodId,
  });

  final String id;
  final String categoryLabel;
  final String title;
  final String body;
  final String timeLabel;
  final String foodName;
  final bool isRead;
  final String? relatedFoodId;

  AppNotification copyWith({
    String? id,
    String? categoryLabel,
    String? title,
    String? body,
    String? timeLabel,
    String? foodName,
    bool? isRead,
    String? relatedFoodId,
    bool clearRelatedFoodId = false,
  }) {
    return AppNotification(
      id: id ?? this.id,
      categoryLabel: categoryLabel ?? this.categoryLabel,
      title: title ?? this.title,
      body: body ?? this.body,
      timeLabel: timeLabel ?? this.timeLabel,
      foodName: foodName ?? this.foodName,
      isRead: isRead ?? this.isRead,
      relatedFoodId:
          clearRelatedFoodId ? null : (relatedFoodId ?? this.relatedFoodId),
    );
  }
}
