final RegExp _idPattern = RegExp(r'^[\w-]{11}$');
final RegExp _hostPrefix = RegExp(r'^(www|m|music)\.');

/// Extracts the 11-char video id from any common YouTube URL form or a bare id.
String? parseYouTubeId(String input) {
  final value = input.trim();
  if (_idPattern.hasMatch(value)) return value;

  final Uri uri;
  try {
    uri = Uri.parse(value.contains('://') ? value : 'https://$value');
  } on FormatException {
    return null;
  }

  final host = uri.host.replaceFirst(_hostPrefix, '');
  String? id;
  if (host == 'youtu.be') {
    final parts = uri.path.split('/');
    id = parts.length > 1 ? parts[1] : null;
  } else if (host == 'youtube.com' || host == 'youtube-nocookie.com') {
    final parts = uri.path.split('/');
    final kind = parts.length > 1 ? parts[1] : null;
    final rest = parts.length > 2 ? parts[2] : null;
    if (kind == 'watch') {
      id = uri.queryParametersAll['v']?.first;
    } else if (const ['shorts', 'embed', 'live', 'v'].contains(kind)) {
      id = rest;
    }
  }
  return id != null && _idPattern.hasMatch(id) ? id : null;
}

String youTubeWatchUrl(String id) => 'https://www.youtube.com/watch?v=$id';

String youTubeThumbnailUrl(String id) =>
    'https://i.ytimg.com/vi/$id/hqdefault.jpg';
