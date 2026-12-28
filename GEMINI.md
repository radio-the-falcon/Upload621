# Upload621 Project Guidelines

## Running Flutter Commands
- **`flutter analyze`**: Run inside the sandbox (`BypassSandbox: false`).
- **`flutter test`**: Run **outside** the sandbox (`BypassSandbox: true`). `flutter_tester` connects to a loopback `127.0.0.1` WebSocket to load test files, which fails with HTTP 403 inside the sandbox.

## Architecture Notes
- The app uses `RemoteUploadRepository` (`lib/data/repositories/upload_repository.dart`) and `E621ApiService` (`lib/data/services/e621_api_service.dart`) in `lib/main.dart` for live e621 `/uploads.json` posting.
- `DummyUploadRepository` is kept for widget tests (`test/widget_test.dart`).
- Credentials and upload error logs (`error_logs`) are persisted in `~/.upload621` via `CredentialsStorage`.
