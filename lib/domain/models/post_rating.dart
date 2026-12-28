/// Content rating for an e621 post.
enum PostRating {
  safe(code: 's', label: 'Safe'),
  questionable(code: 'q', label: 'Questionable'),
  explicit(code: 'e', label: 'Explicit');

  const PostRating({required this.code, required this.label});

  /// Short API code expected by the e621 `/uploads.json` endpoint.
  final String code;

  /// Human-readable label shown in the UI.
  final String label;
}
