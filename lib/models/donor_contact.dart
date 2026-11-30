/// Public donor contact returned by `GET /api/contacts/<user_id>/`.
///
/// Deliberately omits private email and exact coordinates.
class DonorContact {
  const DonorContact({
    required this.username,
    this.whatsappNumber = '',
    this.lineId = '',
  });

  final String username;
  final String whatsappNumber;
  final String lineId;

  String? get whatsappUrl =>
      whatsappNumber.trim().isNotEmpty ? 'https://wa.me/${whatsappNumber.trim()}' : null;

  bool get hasAnyContact =>
      whatsappNumber.trim().isNotEmpty || lineId.trim().isNotEmpty;

  factory DonorContact.fromJson(Map<String, dynamic> json) {
    return DonorContact(
      username: json['username']?.toString() ?? '',
      whatsappNumber: json['whatsapp_number']?.toString() ?? '',
      lineId: json['line_id']?.toString() ?? '',
    );
  }
}
