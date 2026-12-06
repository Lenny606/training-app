class ApiTokenSummary {
  const ApiTokenSummary({
    required this.id,
    required this.name,
    required this.lastUsedAt,
    required this.createdAt,
  });

  factory ApiTokenSummary.fromJson(Map<String, dynamic> json) {
    final lastUsed = json['lastUsedAt'] as String?;
    return ApiTokenSummary(
      id: json['id'] as String,
      name: json['name'] as String,
      lastUsedAt: lastUsed == null ? null : DateTime.parse(lastUsed),
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  final String id;
  final String name;
  final DateTime? lastUsedAt;
  final DateTime createdAt;

  // `lastUsedAt` is nullable rather than optional in the API contract, so it is always written.
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'lastUsedAt': lastUsedAt?.toUtc().toIso8601String(),
    'createdAt': createdAt.toUtc().toIso8601String(),
  };
}
