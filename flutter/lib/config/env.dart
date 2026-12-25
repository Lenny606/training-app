const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
const appEnv = String.fromEnvironment('APP_ENV', defaultValue: 'dev');

/// An empty base URL means "same origin", which is how the web build is served
/// next to the API under `/app/`.
Uri apiBaseUri() {
  if (apiBaseUrl.isEmpty) return Uri.parse(Uri.base.origin);
  return Uri.parse(apiBaseUrl);
}
