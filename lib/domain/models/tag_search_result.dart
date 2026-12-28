/// A tag suggestion returned by e621's `GET /tags.json` endpoint.
class TagSearchResult {
  const TagSearchResult({
    required this.name,
    required this.postCount,
    required this.category,
  });

  factory TagSearchResult.fromJson(Map<String, dynamic> json) {
    return TagSearchResult(
      name: json['name'] as String? ?? '',
      postCount: json['post_count'] as int? ?? 0,
      category: json['category'] as int? ?? 0,
    );
  }

  final String name;
  final int postCount;
  final int category;

  /// Human-readable category name matching e621's tag category IDs.
  String get categoryLabel => switch (category) {
    0 => 'general',
    1 => 'artist',
    2 => 'contributor',
    3 => 'copyright',
    4 => 'character',
    5 => 'species',
    6 => 'invalid',
    7 => 'meta',
    8 => 'lore',
    _ => 'tag',
  };

  /// Compact formatted post count (e.g. `12.4k` or `42`).
  String get formattedCount {
    if (postCount >= 1000000) {
      return '${(postCount / 1000000).toStringAsFixed(1)}M';
    }
    if (postCount >= 1000) {
      return '${(postCount / 1000).toStringAsFixed(1)}k';
    }
    return postCount.toString();
  }
}
