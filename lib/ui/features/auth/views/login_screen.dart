import 'package:flutter/material.dart';
import 'package:upload621/ui/core/widgets/app_brand_title.dart';
import 'package:upload621/ui/core/widgets/app_credit_footer.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../view_models/auth_view_model.dart';

/// Prompts the user to create and paste an e621 API key when none is saved.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.viewModel});

  final AuthViewModel viewModel;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final TextEditingController _usernameController;
  late final TextEditingController _apiKeyController;
  bool _obscureApiKey = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController();
    _apiKeyController = TextEditingController();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      !_isSaving &&
      _usernameController.text.trim().isNotEmpty &&
      _apiKeyController.text.trim().isNotEmpty;

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _pasteApiKey() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) return;
    setState(() {
      _apiKeyController.text = text;
    });
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    setState(() => _isSaving = true);
    await widget.viewModel.saveCredentials(
      username: _usernameController.text,
      apiKey: _apiKeyController.text,
    );
    if (mounted) {
      setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final error = widget.viewModel.errorMessage;

    return Scaffold(
      appBar: AppBar(title: const AppBrandTitle()),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Sign in with e621 API Key',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'Your credentials are saved locally in ~/.upload621.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurface.withValues(alpha: 0.72),
                  ),
                ),
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'How to get your API key',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 12),
                        _InstructionStep(
                          number: 1,
                          text: 'Go to e621.net and log in to your account.',
                          linkLabel: 'Open e621.net',
                          onOpenLink: () => _openUrl('https://e621.net'),
                        ),
                        const SizedBox(height: 10),
                        _InstructionStep(
                          number: 2,
                          text: 'Go to e621.net/api_keys and create a new API key.',
                          linkLabel: 'Open e621.net/api_keys',
                          onOpenLink: () =>
                              _openUrl('https://e621.net/api_keys'),
                        ),
                        const SizedBox(height: 10),
                        const _InstructionStep(
                          number: 3,
                          text: 'Paste your username and API key below to continue.',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _usernameController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'e621 Username',
                    hintText: 'Your e621 username',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _apiKeyController,
                  obscureText: _obscureApiKey,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'API Key',
                    hintText: 'Paste your e621 API key',
                    prefixIcon: const Icon(Icons.key_outlined),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: _obscureApiKey
                              ? 'Show API key'
                              : 'Hide API key',
                          onPressed: () =>
                              setState(() => _obscureApiKey = !_obscureApiKey),
                          icon: Icon(
                            _obscureApiKey
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Paste from clipboard',
                          onPressed: _pasteApiKey,
                          icon: const Icon(Icons.content_paste),
                        ),
                      ],
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _submit(),
                ),
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    error,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colorScheme.error),
                  ),
                ],
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _canSubmit ? _submit : null,
                  icon: const Icon(Icons.login),
                  label: Text(_isSaving ? 'Saving...' : 'Save & Continue'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                ),
                const SizedBox(height: 24),
                const AppCreditFooter(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InstructionStep extends StatelessWidget {
  const _InstructionStep({
    required this.number,
    required this.text,
    this.linkLabel,
    this.onOpenLink,
  });

  final int number;
  final String text;
  final String? linkLabel;
  final VoidCallback? onOpenLink;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 11,
          backgroundColor: colorScheme.primary.withValues(alpha: 0.2),
          child: Text(
            '$number',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: colorScheme.primary,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(text, style: Theme.of(context).textTheme.bodyMedium),
              if (linkLabel != null && onOpenLink != null)
                TextButton.icon(
                  onPressed: onOpenLink,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.open_in_new, size: 14),
                  label: Text(linkLabel!),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
