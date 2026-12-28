import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:upload621/data/services/credentials_storage.dart';
import 'package:upload621/domain/models/e621_credentials.dart';

void main() {
  group('CredentialsStorage', () {
    late Directory tempDir;
    late CredentialsStorage storage;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('upload621_creds_test_');
      storage = CredentialsStorage(homeDirectoryPath: tempDir.path);
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('returns null when .upload621 does not exist', () async {
      expect(await storage.load(), isNull);
    });

    test('saves, loads, and clears credentials in .upload621', () async {
      const creds = E621Credentials(
        username: 'wolf_user',
        apiKey: 'secret_api_key_123',
      );

      await storage.save(creds);

      final expectedFile = File(
        '${tempDir.path}${Platform.pathSeparator}.upload621'
        '${Platform.pathSeparator}credentials.json',
      );
      expect(expectedFile.existsSync(), isTrue);

      final loaded = await storage.load();
      expect(loaded?.username, 'wolf_user');
      expect(loaded?.apiKey, 'secret_api_key_123');

      await storage.clear();
      expect(expectedFile.existsSync(), isFalse);
      expect(await storage.load(), isNull);
    });

    test(
      'migrates legacy .upload621 file into .upload621/credentials.json',
      () async {
        final legacyFile = File(
          '${tempDir.path}${Platform.pathSeparator}.upload621',
        );
        await legacyFile.writeAsString(
          '{"username": "legacy_user", "api_key": "legacy_key"}',
        );

        final loaded = await storage.load();
        expect(loaded?.username, 'legacy_user');
        expect(loaded?.apiKey, 'legacy_key');
        expect(
          Directory('${tempDir.path}${Platform.pathSeparator}.upload621')
              .existsSync(),
          isTrue,
        );
        expect(
          File(
            '${tempDir.path}${Platform.pathSeparator}.upload621'
            '${Platform.pathSeparator}credentials.json',
          ).existsSync(),
          isTrue,
        );
      },
    );
  });
}
