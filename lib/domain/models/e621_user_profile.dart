/// Public profile metadata for an e621 user returned by `/users.json`.
class E621UserProfile {
  const E621UserProfile({
    required this.id,
    required this.name,
    required this.baseUploadLimit,
    required this.postUploadCount,
    this.uploadLimit,
    this.uploadSlots,
    this.uploadKarma = 0,
    this.canUploadFree = false,
    this.pendingUploadCount = 0,
  });

  factory E621UserProfile.fromJson(Map<String, dynamic> json) {
    return E621UserProfile(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] as String? ?? '').trim(),
      baseUploadLimit: (json['base_upload_limit'] as num?)?.toInt() ?? 0,
      postUploadCount: (json['post_upload_count'] as num?)?.toInt() ?? 0,
      uploadLimit: (json['upload_limit'] as num?)?.toInt(),
      uploadSlots: (json['upload_slots'] as num?)?.toInt(),
      uploadKarma: (json['upload_karma'] as num?)?.toInt() ?? 0,
      canUploadFree:
          (json['can_upload_free'] as bool? ?? false) ||
          (json['upload_karma_free'] as bool? ?? false),
      pendingUploadCount: (json['pending_upload_count'] as num?)?.toInt() ?? 0,
    );
  }

  final int id;
  final String name;
  final int baseUploadLimit;
  final int postUploadCount;
  final int? uploadLimit;
  final int? uploadSlots;
  final int uploadKarma;
  final bool canUploadFree;
  final int pendingUploadCount;

  /// Maximum concurrent queued upload slots allowed for the user.
  int get effectiveUploadLimit {
    if (uploadLimit != null) return uploadLimit!;
    if (uploadSlots != null) return uploadSlots! + pendingUploadCount;
    return baseUploadLimit;
  }

  /// Remaining available upload slots (`upload_slots` when provided by the API).
  int get remainingUploadSlots {
    if (uploadSlots != null) {
      return uploadSlots! < 0 ? 0 : uploadSlots!;
    }
    final remaining = effectiveUploadLimit - pendingUploadCount;
    return remaining < 0 ? 0 : remaining;
  }

  bool get isUploadLimitReached => !canUploadFree && remainingUploadSlots == 0;

  E621UserProfile copyWith({
    int? id,
    String? name,
    int? baseUploadLimit,
    int? postUploadCount,
    int? uploadLimit,
    int? uploadSlots,
    int? uploadKarma,
    bool? canUploadFree,
    int? pendingUploadCount,
  }) {
    return E621UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      baseUploadLimit: baseUploadLimit ?? this.baseUploadLimit,
      postUploadCount: postUploadCount ?? this.postUploadCount,
      uploadLimit: uploadLimit ?? this.uploadLimit,
      uploadSlots: uploadSlots ?? this.uploadSlots,
      uploadKarma: uploadKarma ?? this.uploadKarma,
      canUploadFree: canUploadFree ?? this.canUploadFree,
      pendingUploadCount: pendingUploadCount ?? this.pendingUploadCount,
    );
  }
}
