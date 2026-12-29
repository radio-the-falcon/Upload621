import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Minimal, unobtrusive footer crediting the author with clickable links.
class AppCreditFooter extends StatelessWidget {
  const AppCreditFooter({super.key});

  static const String _githubUrl =
      'https://github.com/radio-the-falcon/Upload621';
  static const String _blueskyUrl =
      'https://bsky.app/profile/radiothefalcon.bsky.social';

  static final Future<String?> _versionFuture = _loadVersion();

  static Future<String?> _loadVersion() async {
    try {
      final pubspec = await rootBundle.loadString('pubspec.yaml');
      final match = RegExp(
        r'^version:\s*([^\s#]+)',
        multiLine: true,
      ).firstMatch(pubspec);
      return match?.group(1);
    } catch (_) {
      return null;
    }
  }

  Future<void> _openUrl(String url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final mutedStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
      fontSize: 12,
    );

    return Center(
      child: FutureBuilder<String?>(
        future: _versionFuture,
        builder: (context, snapshot) {
          final version = snapshot.data;
          final title = version == null
              ? 'Upload621: Made by Radio the Falcon 🐦🦅'
              : 'Upload621 v$version: Made by Radio the Falcon 🐦🦅';

          return Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(title, style: mutedStyle),
              Text('·', style: mutedStyle),
              _FooterLink(
                label: 'GitHub',
                url: _githubUrl,
                style: mutedStyle,
                onTap: () => _openUrl(_githubUrl),
              ),
              Text('·', style: mutedStyle),
              _FooterLink(
                label: 'Bluesky',
                url: _blueskyUrl,
                style: mutedStyle,
                onTap: () => _openUrl(_blueskyUrl),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink({
    required this.label,
    required this.url,
    required this.style,
    required this.onTap,
  });

  final String label;
  final String url;
  final TextStyle? style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: url,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
          child: Text(
            label,
            style: style?.copyWith(
              decoration: TextDecoration.underline,
              decorationColor: style?.color,
            ),
          ),
        ),
      ),
    );
  }
}
