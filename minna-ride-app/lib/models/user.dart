class AppUser {
  const AppUser({required this.phone, this.id, this.name = '', this.email = '', this.rating, this.ratingCount = 0});

  final int? id;
  final String phone;
  final String name;
  final String email;

  /// Average of the stars drivers gave this rider; null until the first rated trip.
  final double? rating;
  final int ratingCount;

  bool get hasProfile => name.trim().isNotEmpty;
  String get firstName => name.trim().isEmpty ? 'there' : name.trim().split(' ').first;
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'MR';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  /// The API's `name` falls back to the phone number when no name is set, so
  /// prefer first/last name; locally saved users only have `name`.
  factory AppUser.fromJson(Map<String, dynamic> j) {
    final hasParts = j.containsKey('first_name') || j.containsKey('last_name');
    final name = hasParts ? '${j['first_name'] ?? ''} ${j['last_name'] ?? ''}'.trim() : (j['name'] ?? '') as String;
    final r = j['rating'];
    return AppUser(
      id: j['id'],
      phone: j['phone'] ?? '',
      name: name,
      email: j['email'] ?? '',
      rating: r == null ? null : double.tryParse('$r'),
      ratingCount: (j['rating_count'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() =>
      {'id': id, 'phone': phone, 'name': name, 'email': email, 'rating': rating, 'rating_count': ratingCount};

  AppUser copyWith({String? name, String? email, double? rating, int? ratingCount}) => AppUser(
        id: id,
        phone: phone,
        name: name ?? this.name,
        email: email ?? this.email,
        rating: rating ?? this.rating,
        ratingCount: ratingCount ?? this.ratingCount,
      );
}

class WalletTxn {
  const WalletTxn({required this.amount, required this.kind, required this.description, required this.createdAt});

  final double amount; // positive = money in
  final String kind; // topup, ride, tip, earning, refund
  final String description;
  final DateTime createdAt;

  factory WalletTxn.fromJson(Map<String, dynamic> j) => WalletTxn(
        amount: double.tryParse('${j['amount']}') ?? 0,
        kind: j['kind'] ?? '',
        description: j['description'] ?? '',
        createdAt: DateTime.tryParse(j['created_at'] ?? '') ?? DateTime.now(),
      );

  Map<String, dynamic> toJson() =>
      {'amount': amount, 'kind': kind, 'description': description, 'created_at': createdAt.toIso8601String()};
}
