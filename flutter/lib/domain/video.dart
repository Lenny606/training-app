class Video {
  const Video({
    required this.id,
    required this.youtubeId,
    required this.title,
    required this.url,
    required this.createdAt,
  });

  factory Video.fromJson(Map<String, dynamic> json) => Video(
    id: json['id'] as String,
    youtubeId: json['youtubeId'] as String,
    title: json['title'] as String,
    url: json['url'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
  );

  final String id;
  final String youtubeId;
  final String title;
  final String url;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'youtubeId': youtubeId,
    'title': title,
    'url': url,
    'createdAt': createdAt.toUtc().toIso8601String(),
  };
}
