import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '../../data/media_api.dart';
import '../../domain/plan.dart';
import '../../widgets/auth_image.dart';
import '../../widgets/report_image_dialog.dart';
import '../workout/widgets/media_lightbox.dart' show isVideoMedia;
import 'media_picker.dart';
import '../../state/plan_editor_controller.dart' show adminErrorMessage;

enum _Busy { none, uploading, generating }

/// Attaches media to one activity. Uploaded files are linked to the activity
/// only when the plan is saved.
class MediaEditor extends StatefulWidget {
  const MediaEditor({
    super.key,
    required this.media,
    required this.onChanged,
    required this.activityName,
    required this.api,
    required this.picker,
    required this.access,
    this.activityDescription,
  });

  final List<Media> media;
  final ValueChanged<List<Media>> onChanged;
  final String activityName;
  final String? activityDescription;
  final MediaApi api;
  final MediaPicker picker;
  final MediaAccess access;

  @override
  State<MediaEditor> createState() => _MediaEditorState();
}

class _MediaEditorState extends State<MediaEditor> {
  _Busy _busy = _Busy.none;
  String? _error;
  late List<Media> _items = widget.media;

  @override
  void didUpdateWidget(MediaEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _items = widget.media;
  }

  Future<void> _pickAndUpload(Future<List<XFile>> Function() pick) async {
    final List<XFile> files;
    try {
      files = await pick();
    } on Object catch (error) {
      if (mounted) {
        setState(
          () => _error = adminErrorMessage(
            error,
            fallback: 'Could not open the picker.',
          ),
        );
      }
      return;
    }
    if (files.isEmpty || !mounted) return;
    setState(() {
      _busy = _Busy.uploading;
      _error = null;
    });
    // Keep going after a bad file so one rejection does not discard the rest.
    for (final file in files) {
      try {
        final uploaded = await widget.api.upload(file);
        if (!mounted) return;
        _items = [..._items, uploaded];
        widget.onChanged(_items);
      } on Object catch (error) {
        if (!mounted) return;
        setState(
          () => _error = adminErrorMessage(
            error,
            fallback: 'Failed to upload one or more files.',
          ),
        );
      }
    }
    if (mounted) setState(() => _busy = _Busy.none);
  }

  Future<void> _generate() async {
    setState(() {
      _busy = _Busy.generating;
      _error = null;
    });
    try {
      final generated = await widget.api.generateImage(
        name: widget.activityName.trim(),
        description: widget.activityDescription,
      );
      if (!mounted) return;
      _items = [..._items, generated];
      widget.onChanged(_items);
    } on Object catch (error) {
      if (!mounted) return;
      setState(
        () => _error = adminErrorMessage(
          error,
          fallback: 'Failed to generate image with AI.',
        ),
      );
    }
    if (mounted) setState(() => _busy = _Busy.none);
  }

  void _remove(Media item) {
    _items = [
      for (final m in _items)
        if (m.id != item.id) m,
    ];
    widget.onChanged(_items);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final busy = _busy != _Busy.none;
    final camera = widget.picker.supportsCamera;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (busy)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Semantics(
              liveRegion: true,
              child: Row(
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    _busy == _Busy.generating ? 'Generating…' : 'Uploading…',
                  ),
                ],
              ),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _action(
                icon: Icons.upload_outlined,
                label: 'Upload',
                onPressed: () => _pickAndUpload(widget.picker.pickFiles),
              ),
              if (camera)
                _action(
                  icon: Icons.photo_camera_outlined,
                  label: 'Take photo',
                  onPressed: () => _pickAndUpload(() async {
                    final photo = await widget.picker.takePhoto();
                    return [?photo];
                  }),
                ),
              if (camera)
                _action(
                  icon: Icons.videocam_outlined,
                  label: 'Record video',
                  onPressed: () => _pickAndUpload(() async {
                    final video = await widget.picker.recordVideo();
                    return [?video];
                  }),
                ),
              _action(
                icon: Icons.auto_awesome_outlined,
                label: 'Generate with AI',
                onPressed: widget.activityName.trim().isEmpty
                    ? null
                    : _generate,
              ),
              Text('max 50 MB', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: Text(_error!, style: TextStyle(color: scheme.error)),
                ),
              ),
            ),
          ),
        if (_items.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final item in _items)
                _Preview(
                  key: ValueKey(item.id),
                  item: item,
                  access: widget.access,
                  onRemove: () => _remove(item),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _action({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
  }) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    super.key,
    required this.item,
    required this.access,
    required this.onRemove,
  });

  final Media item;
  final MediaAccess access;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final video = isVideoMedia(item);
    final url = access.urlFor(item);
    final headers = access.headers();
    return SizedBox(
      width: 112,
      child: Column(
        children: [
          SizedBox(
            width: 112,
            height: 80,
            child: Semantics(
              image: true,
              label: video ? 'Video ${item.originalName}' : item.originalName,
              excludeSemantics: true,
              child: Material(
                color: scheme.surfaceContainerHighest,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: scheme.outlineVariant),
                ),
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
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          child: Text(
                            video ? 'VIDEO' : 'IMAGE',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          TextButton.icon(
            onPressed: onRemove,
            icon: const Icon(Icons.close, size: 16),
            label: const Text('Remove'),
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: scheme.error,
            ),
          ),
          if (item.isAiGenerated)
            TextButton.icon(
              onPressed: () => showReportImageDialog(
                context,
                media: item,
                report: access.report,
              ),
              icon: const Icon(Icons.flag_outlined, size: 16),
              label: const Text('Report'),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            ),
        ],
      ),
    );
  }
}
