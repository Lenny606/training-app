const int maxUploadBytes = 50 * 1024 * 1024;

const _mimeByExtension = <String, String>{
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'gif': 'image/gif',
  'webp': 'image/webp',
  'heic': 'image/heic',
  'heif': 'image/heif',
  'bmp': 'image/bmp',
  'avif': 'image/avif',
  'svg': 'image/svg+xml',
  'mp4': 'video/mp4',
  'm4v': 'video/x-m4v',
  'mov': 'video/quicktime',
  'webm': 'video/webm',
  '3gp': 'video/3gpp',
  'mkv': 'video/x-matroska',
};

/// Pickers do not always report a MIME type (Android camera files, some web
/// pickers), so fall back to the file extension.
String? mimeTypeFor({String? reported, required String fileName}) {
  if (reported != null && reported.isNotEmpty) return reported;
  final dot = fileName.lastIndexOf('.');
  if (dot < 0 || dot == fileName.length - 1) return null;
  return _mimeByExtension[fileName.substring(dot + 1).toLowerCase()];
}

/// Returns the message to show when the file must not be uploaded, else `null`.
String? uploadRejection({
  required String fileName,
  required String? mimeType,
  required int size,
}) {
  final isMedia =
      mimeType != null &&
      (mimeType.startsWith('image/') || mimeType.startsWith('video/'));
  if (!isMedia) {
    return 'File "$fileName" is not supported. Please upload an image or a video.';
  }
  if (size > maxUploadBytes) {
    return 'File "$fileName" is too large. Max size is 50MB.';
  }
  return null;
}
