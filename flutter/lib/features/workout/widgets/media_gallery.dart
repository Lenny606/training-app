import 'package:flutter/material.dart';

import '../../../domain/plan.dart';
import '../../../widgets/auth_image.dart';
import 'media_lightbox.dart';

class MediaGallery extends StatelessWidget {
  const MediaGallery({super.key, required this.media, required this.access});

  final List<Media> media;
  final MediaAccess access;

  @override
  Widget build(BuildContext context) {
    if (media.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 84,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth - 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < media.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  _Thumbnail(
                    item: media[i],
                    access: access,
                    onTap: () => showMediaLightbox(
                      context,
                      media: media,
                      initialIndex: i,
                      access: access,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({
    required this.item,
    required this.access,
    required this.onTap,
  });

  final Media item;
  final MediaAccess access;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final video = isVideoMedia(item);
    final url = access.urlFor(item);
    final headers = access.headers();
    return Semantics(
      button: true,
      label: video
          ? 'Preview video ${item.originalName}'
          : 'View image ${item.originalName}',
      excludeSemantics: true,
      child: SizedBox(
        width: 112,
        height: 80,
        child: Material(
          color: scheme.surfaceContainerHighest,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: scheme.outlineVariant),
          ),
          child: InkWell(
            onTap: onTap,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (video)
                  access.videoBuilder(context, url, headers, false)
                else
                  AuthImage(url: url, headers: headers),
                Positioned(
                  left: 4,
                  bottom: 4,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: Icon(
                        video ? Icons.movie_outlined : Icons.zoom_in,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
