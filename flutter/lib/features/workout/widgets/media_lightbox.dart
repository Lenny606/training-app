import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/plan.dart';
import '../../../widgets/auth_image.dart';
import '../../../widgets/report_image_dialog.dart';

bool isVideoMedia(Media media) => media.mimeType.startsWith('video/');

Future<void> showMediaLightbox(
  BuildContext context, {
  required List<Media> media,
  required int initialIndex,
  required MediaAccess access,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    useSafeArea: false,
    builder: (context) =>
        MediaLightbox(media: media, initialIndex: initialIndex, access: access),
  );
}

class MediaLightbox extends StatefulWidget {
  const MediaLightbox({
    super.key,
    required this.media,
    required this.initialIndex,
    required this.access,
  });

  final List<Media> media;
  final int initialIndex;
  final MediaAccess access;

  @override
  State<MediaLightbox> createState() => _MediaLightboxState();
}

class _MediaLightboxState extends State<MediaLightbox> {
  late int _index = widget.initialIndex.clamp(0, widget.media.length - 1);

  void _step(int delta) {
    final count = widget.media.length;
    if (count < 2) return;
    setState(() => _index = (_index + delta + count) % count);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.media[_index];
    final many = widget.media.length > 1;
    final url = widget.access.urlFor(item);
    final headers = widget.access.headers();
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _step(-1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _step(1),
      },
      child: Focus(
        autofocus: true,
        child: Dialog.fullscreen(
          backgroundColor: Colors.transparent,
          child: SafeArea(
            child: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 64,
                      vertical: 72,
                    ),
                    child: isVideoMedia(item)
                        ? widget.access.videoBuilder(
                            context,
                            url,
                            headers,
                            true,
                          )
                        : AuthImage(
                            key: ValueKey(item.id),
                            url: url,
                            headers: headers,
                            fit: BoxFit.contain,
                            semanticLabel: item.originalName,
                          ),
                  ),
                ),
                if (item.isAiGenerated)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: _LightboxButton(
                      tooltip: 'Report AI image',
                      icon: Icons.flag_outlined,
                      onPressed: () => showReportImageDialog(
                        context,
                        media: item,
                        report: widget.access.report,
                      ),
                    ),
                  ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: _LightboxButton(
                    tooltip: 'Close lightbox',
                    icon: Icons.close,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                if (many) ...[
                  Positioned(
                    left: 8,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _LightboxButton(
                        tooltip: 'Previous media',
                        icon: Icons.chevron_left,
                        onPressed: () => _step(-1),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 8,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _LightboxButton(
                        tooltip: 'Next media',
                        icon: Icons.chevron_right,
                        onPressed: () => _step(1),
                      ),
                    ),
                  ),
                ],
                Positioned(
                  left: 72,
                  right: 72,
                  bottom: 16,
                  child: Text(
                    item.originalName,
                    key: const ValueKey('lightbox-name'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w600,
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

class _LightboxButton extends StatelessWidget {
  const _LightboxButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: Colors.white24,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 48),
      ),
      icon: Icon(icon, size: 28),
    );
  }
}
