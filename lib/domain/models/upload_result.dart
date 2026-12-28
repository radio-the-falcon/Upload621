/// Result returned after an upload completes.
class UploadResult {
  const UploadResult({
    required this.postId,
    required this.postUrl,
    this.isDummy = false,
    this.isDuplicate = false,
  });

  /// ID of the created (or existing duplicate) post on the imageboard.
  final int postId;

  /// Full browser URL to view the post.
  final String postUrl;

  /// Indicates whether this result came from the dummy stub rather than the live API.
  final bool isDummy;

  /// Indicates whether e621 returned HTTP 412 (`reason: "duplicate"`).
  final bool isDuplicate;
}
