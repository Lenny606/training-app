import 'package:flutter/material.dart';

import '../domain/plan.dart';

/// Builds the video view for a media item. [interactive] is false for the
/// static preview in the gallery and true inside the lightbox.
typedef MediaVideoBuilder =
    Widget Function(
      BuildContext context,
      Uri url,
      Map<String, String> headers,
      bool interactive,
    );

typedef ReportMedia =
    Future<void> Function(Media media, String reason, String details);

/// Where uploaded media lives and how to authorise requests for it.
class MediaAccess {
  const MediaAccess({
    required this.baseUri,
    required this.headers,
    required this.videoBuilder,
    required this.report,
  });

  final Uri baseUri;

  /// Evaluated per request because the access token rotates.
  final Map<String, String> Function() headers;
  final MediaVideoBuilder videoBuilder;
  final ReportMedia report;

  Uri urlFor(Media media) =>
      baseUri.resolve('/uploads/${Uri.encodeComponent(media.fileName)}');
}

/// `Image.network` with the bearer header, which plain image widgets do not send.
class AuthImage extends StatelessWidget {
  const AuthImage({
    super.key,
    required this.url,
    required this.headers,
    this.fit = BoxFit.cover,
    this.semanticLabel,
  });

  final Uri url;
  final Map<String, String> headers;
  final BoxFit fit;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Image.network(
      url.toString(),
      headers: headers,
      fit: fit,
      semanticLabel: semanticLabel,
      errorBuilder: (context, error, stackTrace) => ColoredBox(
        color: scheme.surfaceContainerHighest,
        child: Center(
          child: Icon(Icons.broken_image_outlined, color: scheme.outline),
        ),
      ),
    );
  }
}
