enum Role {
  user,
  admin;

  static Role fromJson(Object? value) {
    for (final role in Role.values) {
      if (role.name == value) return role;
    }
    throw FormatException('Unknown role: $value');
  }

  String toJson() => name;
}

class PublicUser {
  const PublicUser({required this.id, required this.email, required this.role});

  factory PublicUser.fromJson(Map<String, dynamic> json) => PublicUser(
    id: json['id'] as String,
    email: json['email'] as String,
    role: Role.fromJson(json['role']),
  );

  final String id;
  final String email;
  final Role role;

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'role': role.toJson(),
  };
}
