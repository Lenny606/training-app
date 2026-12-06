import 'package:flutter/material.dart';

import '../../data/content_signals.dart';
import '../../data/videos_api.dart';
import '../../domain/video.dart';
import '../../domain/youtube.dart';
import '../../theme.dart';
import '../../widgets/async_view.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/window_class.dart';
import '../videos/videos_screen.dart' show openOnYouTube;
import '../../state/plan_editor_controller.dart' show adminErrorMessage;

const invalidYouTubeUrlMessage = 'Not a valid YouTube URL.';

class VideosAdminPane extends StatefulWidget {
  const VideosAdminPane({
    super.key,
    required this.api,
    required this.signals,
    this.openUrl = openOnYouTube,
    this.showThumbnails = true,
  });

  final VideosApi api;
  final ContentSignals signals;
  final Future<void> Function(String youtubeId) openUrl;

  /// Tests switch the network thumbnails off.
  final bool showThumbnails;

  @override
  State<VideosAdminPane> createState() => _VideosAdminPaneState();
}

class _VideosAdminPaneState extends State<VideosAdminPane> {
  final _title = TextEditingController();
  final _url = TextEditingController();
  List<Video>? _videos;
  Object? _loadError;
  bool _loading = true;
  bool _busy = false;
  String? _formError;
  String? _editingId;
  String? _listError;

  @override
  void initState() {
    super.initState();
    _title.addListener(() => setState(() {}));
    _fetch();
  }

  @override
  void dispose() {
    _title.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _fetch({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final videos = await widget.api.list();
      if (!mounted) return;
      setState(() {
        _videos = videos;
        _loadError = null;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        if (_videos == null) _loadError = error;
        _loading = false;
      });
    }
  }

  Future<void> _add() async {
    final title = _title.text.trim();
    final url = _url.text.trim();
    if (title.isEmpty) return;
    if (parseYouTubeId(url) == null) {
      setState(() => _formError = invalidYouTubeUrlMessage);
      return;
    }
    setState(() {
      _busy = true;
      _formError = null;
    });
    try {
      await widget.api.create(url: url, title: title);
      if (!mounted) return;
      _title.clear();
      _url.clear();
      widget.signals.videosChanged();
      await _fetch(silent: true);
    } on Object catch (error) {
      if (mounted) {
        setState(
          () => _formError = adminErrorMessage(
            error,
            fallback: 'Could not add the video.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Video video) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete “${video.title}”?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _listError = null);
    try {
      await widget.api.remove(video.id);
      widget.signals.videosChanged();
      await _fetch(silent: true);
    } on Object catch (error) {
      if (mounted) {
        setState(
          () => _listError = adminErrorMessage(
            error,
            fallback: 'Could not delete the video.',
          ),
        );
      }
    }
  }

  Future<String?> _save(Video video, String title, String url) async {
    if (title.trim().isEmpty) return 'Enter a title.';
    if (parseYouTubeId(url) == null) return invalidYouTubeUrlMessage;
    try {
      await widget.api.update(video.id, title: title.trim(), url: url.trim());
      widget.signals.videosChanged();
      await _fetch(silent: true);
      if (mounted) setState(() => _editingId = null);
      return null;
    } on Object catch (error) {
      return adminErrorMessage(error, fallback: 'Could not save the video.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final apex = context.apexColors;
    final videos = _videos ?? const <Video>[];
    return AsyncView(
      isLoading: _loading,
      error: _videos == null ? _loadError : null,
      errorMessage: _loadError == null
          ? null
          : adminErrorMessage(
              _loadError!,
              fallback: 'Could not load your videos.',
            ),
      onRetry: _fetch,
      child: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Semantics(
              header: true,
              child: Text('Videos', style: theme.textTheme.titleLarge),
            ),
            const SizedBox(height: 4),
            Text(
              'YouTube links shown on the Videos page.',
              style: TextStyle(color: apex.inkSoft),
            ),
            const SizedBox(height: 16),
            _AddForm(
              title: _title,
              url: _url,
              busy: _busy,
              error: _formError,
              onSubmit: _add,
            ),
            const SizedBox(height: 16),
            if (_listError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    _listError!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              ),
            if (videos.isEmpty)
              Text('No videos yet.', style: TextStyle(color: apex.inkSoft)),
            for (final video in videos)
              _VideoRow(
                key: ValueKey(video.id),
                video: video,
                editing: _editingId == video.id,
                showThumbnail: widget.showThumbnails,
                onEdit: () => setState(() => _editingId = video.id),
                onCancel: () => setState(() => _editingId = null),
                onSave: (title, url) => _save(video, title, url),
                onDelete: () => _delete(video),
                onOpen: () => widget.openUrl(video.youtubeId),
              ),
          ],
        ),
      ),
    );
  }
}

InputDecoration _decoration(String label, {String? hint}) => InputDecoration(
  labelText: label,
  hintText: hint,
  border: const OutlineInputBorder(),
  isDense: true,
  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
);

class _AddForm extends StatelessWidget {
  const _AddForm({
    required this.title,
    required this.url,
    required this.busy,
    required this.error,
    required this.onSubmit,
  });

  final TextEditingController title;
  final TextEditingController url;
  final bool busy;
  final String? error;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: title,
          maxLength: 200,
          textInputAction: TextInputAction.next,
          decoration: _decoration('Title').copyWith(counterText: ''),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: url,
          maxLength: 500,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => onSubmit(),
          decoration: _decoration(
            'YouTube URL',
            hint: 'https://www.youtube.com/watch?v=…',
          ).copyWith(counterText: ''),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(error!, style: TextStyle(color: scheme.error)),
            ),
          ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: busy || title.text.trim().isEmpty ? null : onSubmit,
            icon: busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.add),
            label: const Text('Add'),
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          ),
        ),
      ],
    );
  }
}

class _VideoRow extends StatefulWidget {
  const _VideoRow({
    super.key,
    required this.video,
    required this.editing,
    required this.showThumbnail,
    required this.onEdit,
    required this.onCancel,
    required this.onSave,
    required this.onDelete,
    required this.onOpen,
  });

  final Video video;
  final bool editing;
  final bool showThumbnail;
  final VoidCallback onEdit;
  final VoidCallback onCancel;
  final Future<String?> Function(String title, String url) onSave;
  final VoidCallback onDelete;
  final VoidCallback onOpen;

  @override
  State<_VideoRow> createState() => _VideoRowState();
}

class _VideoRowState extends State<_VideoRow> {
  late final TextEditingController _title = TextEditingController(
    text: widget.video.title,
  );
  late final TextEditingController _url = TextEditingController(
    text: widget.video.url,
  );
  String? _error;
  bool _busy = false;

  @override
  void didUpdateWidget(_VideoRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.editing && !oldWidget.editing) {
      _title.text = widget.video.title;
      _url.text = widget.video.url;
      _error = null;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onSave(_title.text, _url.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final apex = context.apexColors;
    final scheme = Theme.of(context).colorScheme;
    final video = widget.video;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: apex.line),
    );
    if (widget.editing) {
      return Card(
        margin: const EdgeInsets.only(bottom: 8),
        elevation: 0,
        shape: shape,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _title,
                maxLength: 200,
                decoration: _decoration('Title').copyWith(counterText: ''),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _url,
                maxLength: 500,
                keyboardType: TextInputType.url,
                decoration: _decoration(
                  'YouTube URL',
                ).copyWith(counterText: ''),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(_error!, style: TextStyle(color: scheme.error)),
                  ),
                ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _busy ? null : widget.onCancel,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _busy ? null : _save,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    child: const Text('Save'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: shape,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Row(
          children: [
            if (widget.showThumbnail) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  width: 64,
                  height: 40,
                  child: Image.network(
                    'https://i.ytimg.com/vi/${video.youtubeId}/default.jpg',
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                    errorBuilder: (context, error, stack) => ColoredBox(
                      color: scheme.surfaceContainerHighest,
                      child: Icon(Icons.videocam_outlined, color: apex.inkSoft),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    video.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextButton(
                    onPressed: widget.onOpen,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: EdgeInsets.zero,
                      alignment: Alignment.centerLeft,
                      foregroundColor: apex.inkSoft,
                    ),
                    child: Text('${video.youtubeId} ↗'),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Edit video ${video.title}',
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              onPressed: widget.onEdit,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Delete video ${video.title}',
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              color: scheme.error,
              onPressed: widget.onDelete,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ),
    );
  }
}
