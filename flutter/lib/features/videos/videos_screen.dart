import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/api_exception.dart';
import '../../domain/video.dart';
import '../../domain/youtube.dart';
import '../../widgets/async_view.dart';
import '../../widgets/services_scope.dart';
import '../../widgets/window_class.dart';
import 'youtube_card.dart';
import 'youtube_player_view.dart';

String videosErrorMessage(Object? error) {
  if (error is NetworkException) {
    return 'Could not reach the server. Check your connection and try again.';
  }
  if (error is ApiException) return error.message;
  return 'Could not load your videos.';
}

Future<void> openOnYouTube(String youtubeId) async {
  try {
    await launchUrl(
      Uri.parse(youTubeWatchUrl(youtubeId)),
      mode: LaunchMode.externalApplication,
    );
  } on Object {
    // No browser or handler available; there is nothing better to do.
  }
}

class VideosScreen extends StatefulWidget {
  const VideosScreen({
    super.key,
    this.loadVideos,
    this.playerBuilder = _defaultPlayerBuilder,
    this.openUrl = openOnYouTube,
    this.onOpenAdmin,
  });

  /// Defaults to `VideosApi.list` from the services scope.
  final Future<List<Video>> Function()? loadVideos;
  final YouTubePlayerBuilder playerBuilder;
  final Future<void> Function(String youtubeId) openUrl;
  final VoidCallback? onOpenAdmin;

  static Widget _defaultPlayerBuilder(BuildContext context, String youtubeId) =>
      YouTubePlayerView(key: ValueKey(youtubeId), youtubeId: youtubeId);

  @override
  State<VideosScreen> createState() => _VideosScreenState();
}

class _VideosScreenState extends State<VideosScreen> {
  Future<List<Video>> Function()? _load;
  ValueNotifier<int>? _videosSignal;
  List<Video>? _videos;
  Object? _error;
  bool _loading = true;
  String? _playingId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_load != null) return;
    final services = widget.loadVideos == null
        ? ServicesScope.of(context)
        : ServicesScope.maybeOf(context);
    _load = widget.loadVideos ?? services!.videos.list;
    _videosSignal = services?.content.videos
      ?..addListener(_handleVideosChanged);
    _fetch();
  }

  void _handleVideosChanged() => _fetch(silent: true);

  @override
  void dispose() {
    _videosSignal?.removeListener(_handleVideosChanged);
    super.dispose();
  }

  Future<void> _fetch({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final videos = await _load!();
      if (!mounted) return;
      setState(() {
        _videos = videos;
        _error = null;
        _loading = false;
        if (!videos.any((v) => v.id == _playingId)) _playingId = null;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView(
      isLoading: _loading,
      error: _videos == null ? _error : null,
      errorMessage: videosErrorMessage(_error),
      onRetry: _fetch,
      child: RefreshIndicator(
        onRefresh: () => _fetch(silent: true),
        child: _buildList(context, _videos ?? const []),
      ),
    );
  }

  Widget _buildList(BuildContext context, List<Video> videos) {
    final theme = Theme.of(context);
    final wide = windowClassOf(context) == WindowClass.expanded;
    final header = Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text('Videos', style: theme.textTheme.headlineSmall),
            ),
          ),
          if (videos.isNotEmpty)
            Text(
              '${videos.length} ${videos.length == 1 ? 'video' : 'videos'}',
              style: theme.textTheme.labelMedium,
            ),
        ],
      ),
    );

    Widget card(Video v) => YouTubeCard(
      video: v,
      playing: _playingId == v.id,
      onPlay: () => setState(() => _playingId = v.id),
      onOpen: () => widget.openUrl(v.youtubeId),
      playerBuilder: widget.playerBuilder,
    );

    return ContentWidth(
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = 16.0;
          final scale = MediaQuery.textScalerOf(context).scale(1);
          final tileWidth = wide
              ? (constraints.maxWidth - 32 - gap) / 2
              : constraints.maxWidth - 32;
          // 16:9 media + card padding + a two-line title and the link button.
          final tileHeight =
              (tileWidth - 16) * 9 / 16 + 16 + 4 + 12 + 48 * scale;
          return CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                sliver: SliverToBoxAdapter(child: header),
              ),
              if (videos.isEmpty)
                SliverPadding(
                  padding: const EdgeInsets.all(16),
                  sliver: SliverToBoxAdapter(
                    child: _EmptyState(onOpenAdmin: widget.onOpenAdmin),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: wide ? 2 : 1,
                      mainAxisSpacing: gap,
                      crossAxisSpacing: gap,
                      mainAxisExtent: tileHeight,
                    ),
                    itemCount: videos.length,
                    itemBuilder: (context, i) => card(videos[i]),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({this.onOpenAdmin});

  final VoidCallback? onOpenAdmin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const Text('No videos yet — add some in Administration.'),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onOpenAdmin ?? () => context.go('/admin'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            child: const Text('Open Administration'),
          ),
        ],
      ),
    );
  }
}
