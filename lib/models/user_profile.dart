/// User profile and neighborhood contact preferences.
class UserProfile {
  const UserProfile({
    this.displayName = 'Jane Doe',
    this.username = '@nadia',
    this.joinedLabel = 'bergabung September 2026',
    this.area = 'Beji, Depok',
    this.whatsapp = '0812-3456-7890',
    this.contactLabel = 'WhatsApp',
    this.expiryRemindersEnabled = true,
    this.savedCount = 14,
    this.sharedCount = 6,
  });

  final String displayName;
  final String username;
  final String joinedLabel;
  final String area;
  final String whatsapp;
  final String contactLabel;
  final bool expiryRemindersEnabled;
  final int savedCount;
  final int sharedCount;

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'TL';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  UserProfile copyWith({
    String? displayName,
    String? username,
    String? joinedLabel,
    String? area,
    String? whatsapp,
    String? contactLabel,
    bool? expiryRemindersEnabled,
    int? savedCount,
    int? sharedCount,
  }) {
    return UserProfile(
      displayName: displayName ?? this.displayName,
      username: username ?? this.username,
      joinedLabel: joinedLabel ?? this.joinedLabel,
      area: area ?? this.area,
      whatsapp: whatsapp ?? this.whatsapp,
      contactLabel: contactLabel ?? this.contactLabel,
      expiryRemindersEnabled:
          expiryRemindersEnabled ?? this.expiryRemindersEnabled,
      savedCount: savedCount ?? this.savedCount,
      sharedCount: sharedCount ?? this.sharedCount,
    );
  }
}
