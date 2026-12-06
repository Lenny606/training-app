import '../domain/chat_model_info.dart';
import 'api_client.dart';

class ChatSessionSummary {
  const ChatSessionSummary({
    required this.id,
    required this.modelId,
    required this.updatedAt,
    required this.title,
  });

  factory ChatSessionSummary.fromJson(Map<String, dynamic> json) =>
      ChatSessionSummary(
        id: json['id'] as String,
        modelId: json['modelId'] as String,
        updatedAt: DateTime.parse(json['updatedAt'] as String),
        title: json['title'] as String?,
      );

  final String id;
  final String modelId;
  final DateTime updatedAt;
  final String? title;
}

class ChatModels {
  const ChatModels({required this.models, required this.defaultModel});

  final List<ChatModelInfo> models;
  final String defaultModel;
}

class ChatApi {
  const ChatApi(this._api);

  final ApiClient _api;

  /// Newest first.
  Future<List<ChatSessionSummary>> listSessions() async {
    final json = await _api.getJson('/api/chat/sessions');
    return (json['sessions'] as List<dynamic>)
        .map((s) => ChatSessionSummary.fromJson(s as Map<String, dynamic>))
        .toList();
  }

  Future<void> deleteSession(String sessionId) async {
    await _api.delete('/api/chat/sessions/${Uri.encodeComponent(sessionId)}');
  }

  /// Raw `{ id, role, content, parts }` maps; the chat reducer owns their
  /// interpretation.
  Future<List<Map<String, dynamic>>> getMessages(String sessionId) async {
    final json = await _api.getJson(
      '/api/chat?sessionId=${Uri.encodeQueryComponent(sessionId)}',
    );
    return (json['messages'] as List<dynamic>)
        .map((m) => m as Map<String, dynamic>)
        .toList();
  }

  Future<ChatModels> listModels() async {
    final json = await _api.getJson('/api/v1/chat/models');
    return ChatModels(
      models: (json['models'] as List<dynamic>)
          .map((m) => ChatModelInfo.fromJson(m as Map<String, dynamic>))
          .toList(),
      defaultModel: json['defaultModel'] as String,
    );
  }
}
