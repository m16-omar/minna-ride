class AppUser {
  const AppUser({required this.phone, this.id, this.name = '', this.email = ''});

  final int? id;
  final String phone;
  final String name;
  final String email;

  bool get hasProfile => name.trim().isNotEmpty;
  String get firstName => name.trim().isEmpty ? 'there' : name.trim().split(' ').first;
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'MR';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'],
        phone: j['phone'] ?? '',
        name: j['name'] ?? '',
        email: j['email'] ?? '',
      );

  Map<String, dynamic> toJson() => {'id': id, 'phone': phone, 'name': name, 'email': email};

  AppUser copyWith({String? name, String? email}) =>
      AppUser(id: id, phone: phone, name: name ?? this.name, email: email ?? this.email);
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
