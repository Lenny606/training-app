class ChatModelInfo {
  const ChatModelInfo({
    required this.id,
    required this.label,
    required this.provider,
  });

  factory ChatModelInfo.fromJson(Map<String, dynamic> json) => ChatModelInfo(
    id: json['id'] as String,
    label: json['label'] as String,
    provider: json['provider'] as String,
  );

  final String id;
  final String label;

  /// `openai` or `anthropic`.
  final String provider;

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'provider': provider,
  };
}
