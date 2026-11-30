import 'food_item.dart';

/// Email delivery status aligned with Django `Notification.EmailStatus`.
enum EmailStatus {
  skipped('SKIPPED', 'Tidak dikirim'),
  pending('PENDING', 'Menunggu'),
  sending('SENDING', 'Sedang diproses'),
  sent('SENT', 'Diterima layanan email'),
  failed('FAILED', 'Gagal');

  const EmailStatus(this.apiCode, this.label);

  final String apiCode;
  final String label;

  static EmailStatus fromApiCode(String? code) {
    return switch (code?.trim().toUpperCase()) {
      'PENDING' => EmailStatus.pending,
      'SENDING' => EmailStatus.sending,
      'SENT' => EmailStatus.sent,
      'FAILED' => EmailStatus.failed,
      'SKIPPED' => EmailStatus.skipped,
      _ => EmailStatus.skipped,
    };
  }
}

/// Represents an H-7/H-3/H-1 food expiry notification aligned with `NotificationSerializer`.
class AppNotification {
  AppNotification({
    required this.id,
    this.foodItemId,
    required this.foodName,
    required this.title,
    required this.body,
    required this.isRead,
    DateTime? createdAt,
    String? timeLabel,
    this.reminderDays,
    this.expiryDate,
    this.emailStatus = EmailStatus.skipped,
    this.emailSentAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        timeLabel = timeLabel ??
            _formatTimeLabel(createdAt ?? DateTime.now());

  final String id;
  final String? foodItemId;
  final String foodName;
  final String title;
  final String body;
  final bool isRead;
  final DateTime createdAt;
  final String timeLabel;
  final int? reminderDays;
  final DateTime? expiryDate;
  final EmailStatus emailStatus;
  final DateTime? emailSentAt;

  /// Compatibility alias for screens referencing [relatedFoodId].
  String? get relatedFoodId => foodItemId;

  String get reminderBadgeLabel =>
      reminderDays != null ? 'H-$reminderDays' : 'Pengingat';

  static String _formatTimeLabel(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${formatIndonesianDate(dt)}, $hh.$mm';
  }

  static String _extractFoodNameFromTitle(String title) {
    final match = RegExp(r'^Pengingat\s+H-\d+\s*:\s*(.+)$').firstMatch(title);
    if (match != null) {
      return match.group(1)?.trim() ?? 'Makanan';
    }
    return title.isNotEmpty ? title : 'Makanan';
  }

  factory AppNotification.fromJson(
    Map<String, dynamic> json, {
    String? foodName,
  }) {
    final title = json['title']?.toString() ?? '';
    final created = parseDateTime(json['created_at']);
    final rawExpiry = json['expiry_date'];
    final rawEmailSent = json['email_sent_at'];

    return AppNotification(
      id: json['id']?.toString() ?? '',
      foodItemId: json['food_item']?.toString(),
      foodName: foodName ?? _extractFoodNameFromTitle(title),
      title: title,
      body: json['message']?.toString() ?? '',
      isRead: json['is_read'] as bool? ?? false,
      createdAt: created,
      timeLabel: _formatTimeLabel(created),
      reminderDays: (json['reminder_days'] as num?)?.toInt(),
      expiryDate: rawExpiry != null ? parseDateOnly(rawExpiry) : null,
      emailStatus: EmailStatus.fromApiCode(json['email_status']?.toString()),
      emailSentAt:
          rawEmailSent != null ? parseDateTime(rawEmailSent) : null,
    );
  }

  AppNotification copyWith({
    String? id,
    String? foodItemId,
    bool clearFoodItemId = false,
    String? foodName,
    String? title,
    String? body,
    bool? isRead,
    DateTime? createdAt,
    String? timeLabel,
    int? reminderDays,
    DateTime? expiryDate,
    EmailStatus? emailStatus,
    DateTime? emailSentAt,
  }) {
    return AppNotification(
      id: id ?? this.id,
      foodItemId: clearFoodItemId ? null : (foodItemId ?? this.foodItemId),
      foodName: foodName ?? this.foodName,
      title: title ?? this.title,
      body: body ?? this.body,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
      timeLabel: timeLabel ?? this.timeLabel,
      reminderDays: reminderDays ?? this.reminderDays,
      expiryDate: expiryDate ?? this.expiryDate,
      emailStatus: emailStatus ?? this.emailStatus,
      emailSentAt: emailSentAt ?? this.emailSentAt,
    );
  }
}
