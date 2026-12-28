# Upload621 Project Guidelines

## Running Flutter Commands
- **`flutter analyze`**: Run inside the sandbox (`BypassSandbox: false`).
- **`flutter test`**: Run **outside** the sandbox (`BypassSandbox: true`). `flutter_tester` connects to a loopback `127.0.0.1` WebSocket to load test files, which fails with HTTP 403 inside the sandbox.

## Architecture Notes
- The app currently uses `DummyUploadRepository` in `lib/main.dart` for UI development and tweaking.
- `E621ApiService` (`lib/data/services/e621_api_service.dart`) and `RemoteUploadRepository` (`lib/data/repositories/upload_repository.dart`) are stubbed out for future e621 `/uploads.json` integration.
