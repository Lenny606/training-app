import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../theme_controller.dart';
import 'api_client.dart';
import 'api_tokens_api.dart';
import 'auth_service.dart';
import 'chat_api.dart';
import 'connectivity_state.dart';
import 'local_store.dart';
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
    return AppServices(
      connectivity: connectivity,
      localStore: store,
      api: api,
      auth: auth,
      plans: PlansApi(api),
      videos: VideosApi(api),
      apiTokens: ApiTokensApi(api),
      chat: ChatApi(api),
      theme: ThemeController(store),
    );
  }
}
