/// Specification and validation rules for e621-supported upload media formats.
class AllowedMediaFormat {
  const AllowedMediaFormat({
    required this.name,
    required this.extensions,
    required this.maxSizeMiB,
    this.isVideo = false,
    this.notes,
  });

  final String name;
  final List<String> extensions;
  final int maxSizeMiB;
  final bool isVideo;
  final String? notes;

  int get maxSizeBytes => maxSizeMiB * 1024 * 1024;
}

class AllowedMediaFormats {
  const AllowedMediaFormats._();

  static const List<AllowedMediaFormat> all = [
    AllowedMediaFormat(
      name: 'PNG',
      extensions: ['png'],
      maxSizeMiB: 100,
      notes: 'APNG must use the .png extension (max 20 MiB for APNG).',
    ),
    AllowedMediaFormat(
      name: 'JPEG',
      extensions: ['jpg', 'jpeg'],
      maxSizeMiB: 100,
    ),
    AllowedMediaFormat(
      name: 'WebP',
      extensions: ['webp'],
      maxSizeMiB: 100,
    ),
    AllowedMediaFormat(
      name: 'GIF',
      extensions: ['gif'],
      maxSizeMiB: 20,
    ),
    AllowedMediaFormat(
      name: 'WebM',
      extensions: ['webm'],
      maxSizeMiB: 100,
      isVideo: true,
      notes:
          'Video: VP8 / VP9 / AV1 · Audio: Opus / Vorbis (VP9 + Opus preferred). '
          'YUV420 8-bit, mono/stereo 48/44.1 kHz, non-anamorphic. .mkv is not supported.',
    ),
    AllowedMediaFormat(
      name: 'MP4',
      extensions: ['mp4'],
      maxSizeMiB: 100,
      isVideo: true,
      notes:
          'Video: AV1 / H.264 · Audio: AAC / MP3 / Opus (AV1 only). '
          'H.265/HEVC is not supported. YUV420 8-bit, mono/stereo 48/44.1 kHz, non-anamorphic.',
    ),
  ];

  /// All file extensions accepted by the file picker.
  static List<String> get allowedExtensions => [
        for (final format in all) ...format.extensions,
      ];

  /// Looks up the format spec for a given filename or URL.
  static AllowedMediaFormat? matchFilenameOrUrl(String value) {
    final ext = extractExtension(value);
    if (ext == null) return null;

    for (final format in all) {
      if (format.extensions.contains(ext)) {
        return format;
      }
    }
    return null;
  }

  /// Extracts the lowercase file extension without a leading dot, ignoring query/fragment.
  static String? extractExtension(String value) {
    final cleaned = value.split('?').first.split('#').first.trim().toLowerCase();
    final dotIndex = cleaned.lastIndexOf('.');
    if (dotIndex == -1 || dotIndex == cleaned.length - 1) return null;
    final slashIndex = cleaned.lastIndexOf('/');
    final backslashIndex = cleaned.lastIndexOf('\\');
    if (dotIndex < slashIndex || dotIndex < backslashIndex) return null;
    return cleaned.substring(dotIndex + 1);
  }

  /// Validates a local file's extension and byte length, returning an error message or `null`.
  static String? validateLocalFile({
    required String fileName,
    int? sizeBytes,
  }) {
    final ext = extractExtension(fileName);
    if (ext == 'apng') {
      return 'APNG files must use the .png extension instead of .apng (max 20 MiB).';
    }

    final format = matchFilenameOrUrl(fileName);
    if (format == null) {
      return 'Unsupported file type${ext != null ? ' (.$ext)' : ''}. '
          'Allowed: ${allowedExtensions.map((e) => '.$e').join(', ')}.';
    }

    if (sizeBytes != null && sizeBytes > format.maxSizeBytes) {
      final actualMiB = (sizeBytes / (1024 * 1024)).toStringAsFixed(1);
      return '${format.name} files must be ${format.maxSizeMiB} MiB or smaller '
          '(selected file is $actualMiB MiB).';
    }

    return null;
  }

  /// Formats a byte count in MiB or KiB for display.
  static String formatBytes(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MiB';
    }
    if (bytes >= 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KiB';
    }
    return '$bytes B';
  }
}
