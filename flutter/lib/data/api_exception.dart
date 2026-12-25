/// An error response from the server (any non-2xx status or an unusable body).
class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
    this.issues,
  });

  final int statusCode;

  /// `validation`, `unauthorized`, `forbidden`, `not_found`, `conflict`,
  /// `rate_limited`, `internal`, or `invalid_response` for a 2xx body that is
  /// not the expected JSON object.
  final String code;
  final String message;
  final List<dynamic>? issues;

  /// Builds an exception from an `{ "error": { code, message, issues } }` body.
  /// Older endpoints answer with plain text, so the code is derived from the
  /// status and the text becomes the message.
  factory ApiException.fromResponse(int statusCode, Object? decodedBody) {
    if (decodedBody is Map<String, dynamic>) {
      final error = decodedBody['error'];
      if (error is Map<String, dynamic>) {
        final issues = error['issues'];
        return ApiException(
          statusCode: statusCode,
          code: error['code'] as String? ?? codeForStatus(statusCode),
          message: error['message'] as String? ?? 'Request failed.',
          issues: issues is List<dynamic> ? issues : null,
        );
      }
    }
    return ApiException(
      statusCode: statusCode,
      code: codeForStatus(statusCode),
      message: decodedBody is String && decodedBody.trim().isNotEmpty
          ? _shorten(decodedBody.trim())
          : 'Request failed ($statusCode).',
    );
  }

  static String codeForStatus(int status) => switch (status) {
    400 => 'validation',
    401 => 'unauthorized',
    403 => 'forbidden',
    404 => 'not_found',
    409 => 'conflict',
    429 => 'rate_limited',
    _ => 'internal',
  };

  // Plain-text bodies can be whole HTML error pages; keep the message UI-sized.
  static String _shorten(String text) =>
      text.length > 200 ? '${text.substring(0, 200)}…' : text;

  @override
  String toString() => 'ApiException($statusCode, $code)';
}

/// The server could not be reached (socket error, DNS, timeout).
class NetworkException implements Exception {
  const NetworkException([this.message = 'Network request failed.']);

  final String message;

  @override
  String toString() => 'NetworkException($message)';
}

/// The session is gone for good: the access token was rejected and refreshing
/// it did not help.
class AuthExpiredException implements Exception {
  const AuthExpiredException();

  @override
  String toString() => 'AuthExpiredException';
}
