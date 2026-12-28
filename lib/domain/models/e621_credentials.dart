/// Saved e621 account credentials stored locally in `~/.upload621`.
class E621Credentials {
  const E621Credentials({
    required this.username,
    required this.apiKey,
  });

  factory E621Credentials.fromJson(Map<String, dynamic> json) {
    return E621Credentials(
      username: (json['username'] as String? ?? '').trim(),
      apiKey: (json['api_key'] as String? ?? '').trim(),
    );
  }

  final String username;
  final String apiKey;

  bool get isValid => username.isNotEmpty && apiKey.isNotEmpty;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'username': username,
      'api_key': apiKey,
    };
  }
}
