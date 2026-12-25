import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../state/admin_plans_controller.dart';
import '../theme_controller.dart';
import 'api_client.dart';
import 'api_tokens_api.dart';
import 'auth_service.dart';
import 'chat_api.dart';
import 'connectivity_state.dart';
import 'content_signals.dart';
import 'local_store.dart';
import 'media_api.dart';
import 'plans_api.dart';
import 'token_store.dart';
import 'videos_api.dart';

/// The object graph of the data layer, built once at startup.
class AppServices {
  const AppServices({
    required this.connectivity,
    required this.localStore,
    required this.api,
    required this.auth,
    required this.plans,
    required this.videos,
    required this.apiTokens,
    required this.chat,
    required this.media,
    required this.content,
    required this.admin,
    required this.theme,
  });

  final ConnectivityState connectivity;
  final LocalStore localStore;
  final ApiClient api;
  final AuthService auth;
  final PlansApi plans;
  final VideosApi videos;
  final ApiTokensApi apiTokens;
  final ChatApi chat;
  final MediaApi media;
  final ContentSignals content;
  final AdminPlansController admin;
  final ThemeController theme;

  static Future<AppServices> create({
    http.Client? client,
    TokenStore? tokenStore,
    LocalStore? localStore,
    Uri? baseUri,
    bool? useBearer,
  }) async {
    final bearer = useBearer ?? !kIsWeb;
    final connectivity = ConnectivityState();
    final store = localStore ?? await LocalStore.open();
    late final AuthService auth;
    final api = ApiClient(
      baseUri: baseUri,
      client: client ?? http.Client(),
      tokens: LazyTokenProvider(() => auth),
      connectivity: connectivity,
      useBearer: bearer,
    );
    auth = AuthService(
      api: api,
      tokenStore:
          tokenStore ?? (bearer ? SecureTokenStore() : const NoopTokenStore()),
      localStore: store,
    );
    final content = ContentSignals();
    final plans = PlansApi(api);
    final admin = AdminPlansController(api: plans, signals: content);
    // The list and any draft belong to one account; never show them to the next.
    auth.addListener(() {
      if (auth.status != AuthStatus.signedIn) admin.reset();
    });
    return AppServices(
      connectivity: connectivity,
      localStore: store,
      api: api,
      auth: auth,
      plans: plans,
      videos: VideosApi(api),
      apiTokens: ApiTokensApi(api),
      chat: ChatApi(api),
      media: MediaApi(api),
      content: content,
      admin: admin,
      theme: ThemeController(store),
    );
  }
}
