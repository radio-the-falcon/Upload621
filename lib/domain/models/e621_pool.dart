/// Category of an e621 pool.
enum PoolCategory {
  series('series', 'Series'),
  collection('collection', 'Collection');

  const PoolCategory(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static PoolCategory fromApiValue(String? value) {
    return switch (value) {
      'collection' => PoolCategory.collection,
      _ => PoolCategory.series,
    };
  }
}

/// Whether the user wants to create a new pool, use an existing one, or skip.
enum PoolActionMode { none, create, existing }

/// Represents an e621 pool returned by `/pools.json` or `/pools/<id>.json`.
class E621Pool {
  const E621Pool({
    required this.id,
    required this.name,
    this.description = '',
    this.category = PoolCategory.series,
    this.isActive = true,
    this.isLocked = false,
    this.postIds = const [],
    this.postCount,
  });

  final int id;
  final String name;
  final String description;
  final PoolCategory category;
  final bool isActive;
  final bool isLocked;
  final List<int> postIds;
  final int? postCount;

  int get effectivePostCount => postCount ?? postIds.length;

  /// Human-readable pool name with underscores replaced by spaces.
  String get displayName => name.replaceAll('_', ' ');

  factory E621Pool.fromJson(Map<String, dynamic> json) {
    final rawPostIds = json['post_ids'];
    final parsedPostIds = <int>[
      if (rawPostIds is List)
        for (final item in rawPostIds)
          if (item is int)
            item
          else if (int.tryParse(item.toString()) != null)
            int.parse(item.toString()),
    ];

    return E621Pool(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      category: PoolCategory.fromApiValue(json['category']?.toString()),
      isActive: json['is_active'] != false && json['is_active'] != 0,
      isLocked: json['is_locked'] == true || json['is_locked'] == 1,
      postIds: parsedPostIds,
      postCount: (json['post_count'] as num?)?.toInt(),
    );
  }
}

/// User-configured pool action for the current upload or bulk batch.
class PoolDraft {
  const PoolDraft({
    this.mode = PoolActionMode.none,
    this.name = '',
    this.description = '',
    this.category = PoolCategory.series,
    this.existingPoolId,
    this.existingPool,
    this.pendingSlotPostIds = const [],
  });

  final PoolActionMode mode;
  final String name;
  final String description;
  final PoolCategory category;
  final int? existingPoolId;
  final E621Pool? existingPool;
  final List<int?> pendingSlotPostIds;

  bool get isValid {
    return switch (mode) {
      PoolActionMode.none => true,
      PoolActionMode.create => name.trim().isNotEmpty,
      PoolActionMode.existing =>
        existingPool != null || (existingPoolId != null && existingPoolId! > 0),
    };
  }

  PoolDraft copyWith({
    PoolActionMode? mode,
    String? name,
    String? description,
    PoolCategory? category,
    int? existingPoolId,
    E621Pool? existingPool,
    List<int?>? pendingSlotPostIds,
    bool clearExistingPool = false,
  }) {
    return PoolDraft(
      mode: mode ?? this.mode,
      name: name ?? this.name,
      description: description ?? this.description,
      category: category ?? this.category,
      existingPoolId: clearExistingPool
          ? null
          : (existingPoolId ?? this.existingPoolId),
      existingPool: clearExistingPool
          ? null
          : (existingPool ?? this.existingPool),
      pendingSlotPostIds: pendingSlotPostIds ?? this.pendingSlotPostIds,
    );
  }
}
