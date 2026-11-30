/// User profile and neighborhood contact preferences aligned with `ProfileSerializer`.
class UserProfile {
  const UserProfile({
    this.userId = 1,
    this.username = 'nadia',
    this.displayName = 'Nadia Putri',
    this.email = 'nadia@example.com',
    this.whatsappNumber = '6281234567890',
    this.lineId = 'nadia_pbp',
    this.defaultLocationId,
    this.area = 'Belum memilih lokasi bawaan',
    this.joinedLabel = 'bergabung Oktober 2026',
    this.expiryRemindersEnabled = true,
    this.savedCount = 0,
    this.sharedCount = 0,
  });

  /// Regex matching `userprofile/models.py`: `\A[1-9][0-9]{7,14}\Z`.
  static final RegExp whatsappRegex = RegExp(r'^[1-9][0-9]{7,14}$');
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final int userId;
  final String username;
  final String displayName;
  final String email;
  final String whatsappNumber;
  final String lineId;
  final String? defaultLocationId;
  final String area;
  final String joinedLabel;
  final bool expiryRemindersEnabled;
  final int savedCount;
  final int sharedCount;

  /// Compatibility alias for [whatsappNumber].
  String get whatsapp => whatsappNumber;

  String get contactLabel {
    if (whatsappNumber.isNotEmpty && lineId.isNotEmpty) {
      return 'WhatsApp & Line';
    }
    if (whatsappNumber.isNotEmpty) return 'WhatsApp';
    if (lineId.isNotEmpty) return 'Line';
    return 'Belum diatur';
  }

  bool get hasValidEmail => _emailRegex.hasMatch(email.trim());

  String? get whatsappLink {
    final cleaned = whatsappNumber.trim();
    if (cleaned.isEmpty || !whatsappRegex.hasMatch(cleaned)) return null;
    return 'https://wa.me/$cleaned';
  }

  String get initials {
    final source = displayName.trim().isNotEmpty ? displayName : username;
    final clean = source.replaceFirst('@', '').trim();
    final parts = clean.split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'TL';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  static bool isValidWhatsapp(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty || whatsappRegex.hasMatch(trimmed);
  }

  factory UserProfile.fromJson(
    Map<String, dynamic> json, {
    int? userId,
    String? area,
    String? joinedLabel,
    int? savedCount,
    int? sharedCount,
  }) {
    final uname = json['username']?.toString() ?? '';
    final rawDefaultLoc = json['default_location'];
    return UserProfile(
      userId: userId ?? (json['user_id'] as num?)?.toInt() ?? 1,
      username: uname,
      displayName: json['display_name']?.toString().trim().isNotEmpty == true
          ? json['display_name'].toString().trim()
          : uname,
      email: json['email']?.toString() ?? '',
      whatsappNumber: json['whatsapp_number']?.toString() ?? '',
      lineId: json['line_id']?.toString() ?? '',
      defaultLocationId: rawDefaultLoc?.toString(),
      area: area ?? 'Belum memilih lokasi bawaan',
      joinedLabel: joinedLabel ?? 'bergabung Oktober 2026',
      savedCount: savedCount ?? 0,
      sharedCount: sharedCount ?? 0,
    );
  }

  Map<String, dynamic> toPatchJson() {
    return <String, dynamic>{
      'email': email.trim(),
      'whatsapp_number': whatsappNumber.trim(),
      'line_id': lineId.trim(),
      'default_location':
          defaultLocationId != null ? int.tryParse(defaultLocationId!) : null,
    };
  }

  UserProfile copyWith({
    int? userId,
    String? username,
    String? displayName,
    String? email,
    String? whatsappNumber,
    String? lineId,
    String? defaultLocationId,
    bool clearDefaultLocation = false,
    String? area,
    String? joinedLabel,
    bool? expiryRemindersEnabled,
    int? savedCount,
    int? sharedCount,
  }) {
    return UserProfile(
      userId: userId ?? this.userId,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      whatsappNumber: whatsappNumber ?? this.whatsappNumber,
      lineId: lineId ?? this.lineId,
      defaultLocationId: clearDefaultLocation
          ? null
          : (defaultLocationId ?? this.defaultLocationId),
      area: area ?? this.area,
      joinedLabel: joinedLabel ?? this.joinedLabel,
      expiryRemindersEnabled:
          expiryRemindersEnabled ?? this.expiryRemindersEnabled,
      savedCount: savedCount ?? this.savedCount,
      sharedCount: sharedCount ?? this.sharedCount,
    );
  }
}
