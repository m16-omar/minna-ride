/// Someone the rider trusts. SOS texts them the rider's location.
class EmergencyContact {
  const EmergencyContact({required this.name, required this.phone, this.id});

  final int? id; // null for contacts saved only on this phone (demo mode)
  final String name;
  final String phone;

  factory EmergencyContact.fromJson(Map<String, dynamic> j) =>
      EmergencyContact(id: j['id'], name: j['name'] ?? '', phone: j['phone'] ?? '');

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'phone': phone};
}

/// Categories match the server's SupportTicket.CATEGORY_CHOICES.
const supportCategories = <String, String>{
  'ride': 'Problem with a ride',
  'payment': 'Payment or fare',
  'driver': 'Driver behaviour',
  'lost_item': 'Lost item',
  'safety': 'Safety concern',
  'account': 'Account or app',
  'other': 'Something else',
};

/// A problem the rider reported from Help & Support, with the team's reply.
class SupportTicket {
  const SupportTicket({
    required this.category,
    required this.message,
    required this.createdAt,
    this.id,
    this.rideId,
    this.rideSummary = '',
    this.status = 'open',
    this.reply = '',
  });

  final int? id;
  final int? rideId;
  final String rideSummary;
  final String category;
  final String message;
  final String status; // open, resolved
  final String reply;
  final DateTime createdAt;

  bool get isOpen => status == 'open';
  String get categoryLabel => supportCategories[category] ?? 'Something else';

  factory SupportTicket.fromJson(Map<String, dynamic> j) => SupportTicket(
        id: j['id'],
        rideId: j['ride'],
        rideSummary: j['ride_summary'] ?? '',
        category: j['category'] ?? 'other',
        message: j['message'] ?? '',
        status: j['status'] ?? 'open',
        reply: j['reply'] ?? '',
        createdAt: DateTime.tryParse(j['created_at'] ?? '') ?? DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'ride': rideId,
        'ride_summary': rideSummary,
        'category': category,
        'message': message,
        'status': status,
        'reply': reply,
        'created_at': createdAt.toIso8601String(),
      };
}
