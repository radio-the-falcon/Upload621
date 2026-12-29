import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:upload621/data/models/upload_request_dto.dart';
import 'package:upload621/data/services/credentials_storage.dart';
import 'package:upload621/data/services/e621_api_service.dart';
import 'package:upload621/domain/models/e621_credentials.dart';
import 'package:upload621/domain/models/e621_pool.dart';
import 'package:upload621/domain/models/post_rating.dart';
import 'package:upload621/domain/models/upload_draft.dart';

void main() {
  group('E621ApiService', () {
    late Directory tempDir;
    late CredentialsStorage storage;
    const creds = E621Credentials(
      username: 'radio_falcon',
      apiKey: 'test_secret_key',
    );

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('upload621_api_test_');
      storage = CredentialsStorage(homeDirectoryPath: tempDir.path);
      await storage.save(creds);
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test(
      'sends Basic Auth, custom User-Agent, and multipart upload fields',
      () async {
        late http.BaseRequest capturedRequest;
        final client = MockClient((request) async {
          capturedRequest = request;
          return http.Response(
            jsonEncode({
              'success': true,
              'location': '/posts/5551234',
              'post_id': 5551234,
            }),
            200,
          );
        });

        final service = E621ApiService(
          client: client,
          credentialsStorage: storage,
        );

        final response = await service.createUpload(
          UploadRequestDto(
            tagString: 'solo wolf',
            rating: 's',
            source: 'https://d.furaffinity.net/art/wolf.png',
            fileName: 'wolf.png',
            fileBytes: Uint8List.fromList([1, 2, 3, 4]),
          ),
          credentials: creds,
        );

        expect(capturedRequest.method, 'POST');
        expect(capturedRequest.url.toString(), 'https://e621.net/uploads.json');
        expect(
          capturedRequest.headers['User-Agent'],
          'Upload621 by radio_falcon',
        );
        final expectedAuth = base64Encode(
          utf8.encode('radio_falcon:test_secret_key'),
        );
        expect(capturedRequest.headers['Authorization'], 'Basic $expectedAuth');

        expect(response.success, isTrue);
        expect(response.postId, 5551234);
        expect(response.location, '/posts/5551234');
        expect(await storage.loadErrorLogs(), isEmpty);
      },
    );

    test('returns duplicate info on HTTP 412', () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'success': false,
            'reason': 'duplicate',
            'location': '/posts/424242',
            'post_id': 424242,
          }),
          412,
        );
      });

      final service = E621ApiService(
        client: client,
        credentialsStorage: storage,
      );

      final response = await service.createUpload(
        const UploadRequestDto(
          tagString: 'solo wolf',
          rating: 's',
          source: '',
          directUrl: 'https://d.furaffinity.net/art/wolf.png',
        ),
        credentials: creds,
      );

      expect(response.isDuplicate, isTrue);
      expect(response.postId, 424242);
      expect(response.location, '/posts/424242');
    });

    test(
      'logs error to .upload621 on HTTP error while preserving credentials',
      () async {
        final client = MockClient((request) async {
          return http.Response(
            jsonEncode({'success': false, 'reason': 'Invalid tag string'}),
            422,
          );
        });

        final service = E621ApiService(
          client: client,
          credentialsStorage: storage,
        );

        await expectLater(
          () => service.createUpload(
            const UploadRequestDto(
              tagString: 'bad',
              rating: 's',
              source: '',
              directUrl: 'https://d.furaffinity.net/art/wolf.png',
            ),
            credentials: creds,
          ),
          throwsA(isA<E621ApiException>()),
        );

        final savedCreds = await storage.load();
        expect(savedCreds?.username, 'radio_falcon');
        expect(savedCreds?.apiKey, 'test_secret_key');

        final logs = await storage.loadErrorLogs();
        expect(logs, hasLength(1));
        expect(logs.first.statusCode, 422);
        expect(logs.first.message, 'Invalid tag string');
        expect(logs.first.responseBody, contains('Invalid tag string'));
      },
    );

    test(
      'searchTags queries /tags.json with prefix, order, and category',
      () async {
        late http.BaseRequest capturedRequest;
        final client = MockClient((request) async {
          capturedRequest = request;
          return http.Response(
            jsonEncode([
              {'name': 'wolf', 'post_count': 42150, 'category': 5},
              {'name': 'wolf_ears', 'post_count': 890, 'category': 0},
            ]),
            200,
          );
        });

        final service = E621ApiService(
          client: client,
          credentialsStorage: storage,
        );

        final results = await service.searchTags(
          'wolf',
          categories: const [5],
          credentials: creds,
        );

        expect(capturedRequest.method, 'GET');
        expect(capturedRequest.url.path, '/tags.json');
        expect(
          capturedRequest.url.queryParameters['search[name_matches]'],
          'wolf*',
        );
        expect(capturedRequest.url.queryParameters['search[category]'], '5');
        expect(capturedRequest.url.queryParameters['search[order]'], 'count');
        expect(
          capturedRequest.url.queryParameters['search[hide_empty]'],
          'true',
        );
        expect(
          capturedRequest.headers['User-Agent'],
          'Upload621 by radio_falcon',
        );

        expect(results, hasLength(1));
        expect(results[0].name, 'wolf');
        expect(results[0].formattedCount, '42.1k');
        expect(results[0].categoryLabel, 'species');
      },
    );

    test(
      'createUpload with onProgress preserves multipart content-type boundary',
      () async {
        String? capturedContentType;
        var reportedSent = 0;
        var reportedTotal = 0;

        final client = MockClient((request) async {
          capturedContentType = request.headers['content-type'];
          return http.Response(
            jsonEncode({
              'success': true,
              'location': '/posts/999',
              'post_id': 999,
            }),
            200,
          );
        });

        final service = E621ApiService(client: client);
        final dto = UploadRequestDto.fromDraft(
          UploadDraft(
            sourceType: MediaSourceType.remoteUrl,
            mediaUrl: 'https://cdn.donmai.us/original/test.png',
            rating: PostRating.safe,
            generalTags: const ['solo'],
            noAvailableSource: true,
          ),
        );

        final response = await service.createUpload(
          dto,
          credentials: creds,
          onProgress: (sent, total) {
            reportedSent = sent;
            reportedTotal = total;
          },
        );

        expect(response.postId, 999);
        expect(
          capturedContentType,
          startsWith('multipart/form-data; boundary='),
        );
        expect(reportedTotal, greaterThan(0));
        expect(reportedSent, reportedTotal);
      },
    );

    test(
      'createPool posts pool[name], pool[description], pool[category]',
      () async {
        late http.Request captured;
        final client = MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'id': 77,
              'name': 'My_Comic',
              'description': 'Chapter 1',
              'category': 'series',
              'is_active': true,
              'is_locked': false,
              'post_ids': [],
              'post_count': 0,
            }),
            201,
          );
        });

        final service = E621ApiService(client: client);
        final pool = await service.createPool(
          name: 'My_Comic',
          description: 'Chapter 1',
          category: PoolCategory.series,
          credentials: creds,
        );

        expect(captured.method, 'POST');
        expect(captured.url.toString(), 'https://e621.net/pools.json');
        expect(captured.bodyFields['pool[name]'], 'My_Comic');
        expect(captured.bodyFields['pool[description]'], 'Chapter 1');
        expect(captured.bodyFields['pool[category]'], 'series');
        expect(pool.id, 77);
        expect(pool.name, 'My_Comic');
      },
    );

    test('updatePool puts space-delimited pool[post_ids]', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'id': 77,
            'name': 'My_Comic',
            'description': '',
            'category': 'series',
            'is_active': true,
            'is_locked': false,
            'post_ids': [101, 102, 103],
            'post_count': 3,
          }),
          200,
        );
      });

      final service = E621ApiService(client: client);
      final pool = await service.updatePool(
        poolId: 77,
        postIds: const [101, 102, 103],
        credentials: creds,
      );

      expect(captured.method, 'PUT');
      expect(captured.url.toString(), 'https://e621.net/pools/77.json');
      expect(captured.bodyFields['pool[post_ids]'], '101 102 103');
      expect(pool.postIds, [101, 102, 103]);
    });

    test('updatePool handles HTTP 204 No Content with empty body', () async {
      final client = MockClient((request) async {
        return http.Response('', 204);
      });

      final service = E621ApiService(client: client);
      final pool = await service.updatePool(
        poolId: 77,
        postIds: const [101, 102],
        credentials: creds,
      );

      expect(pool.id, 77);
      expect(pool.postIds, [101, 102]);
      expect(pool.effectivePostCount, 2);
    });

    test('searchPools and getPool parse pool responses', () async {
      final client = MockClient((request) async {
        if (request.url.path == '/pools.json') {
          return http.Response(
            jsonEncode([
              {
                'id': 12,
                'name': 'Test_Series',
                'description': 'Desc',
                'category': 'collection',
                'post_ids': [1, 2],
                'post_count': 2,
              },
            ]),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'id': 12,
            'name': 'Test_Series',
            'description': 'Desc',
            'category': 'collection',
            'post_ids': [1, 2],
            'post_count': 2,
          }),
          200,
        );
      });

      final service = E621ApiService(client: client);
      final searchResults = await service.searchPools(
        'Test',
        credentials: creds,
      );
      expect(searchResults, hasLength(1));
      expect(searchResults.first.id, 12);
      expect(searchResults.first.category, PoolCategory.collection);

      final single = await service.getPool(12, credentials: creds);
      expect(single.postIds, [1, 2]);
    });

    test(
      'E621ApiService fetchCurrentUserProfile fetches upload_slots',
      () async {
        final client = MockClient((request) async {
          if (request.url.path == '/users.json') {
            expect(
              request.url.queryParameters['search[name_matches]'],
              'Tester',
            );
            return http.Response(
              jsonEncode([
                {
                  'id': 111,
                  'name': 'tester_other',
                  'base_upload_limit': 5,
                  'post_upload_count': 2,
                  'can_upload_free': false,
                },
                {
                  'id': 54321,
                  'name': 'tester',
                  'base_upload_limit': 10,
                  'post_upload_count': 42,
                  'upload_karma': 20,
                  'can_upload_free': false,
                },
              ]),
              200,
            );
          }
          if (request.url.path == '/users/54321/upload_limit.json') {
            return http.Response(
              jsonEncode({'id': 54321, 'upload_slots': 8}),
              200,
            );
          }
          return http.Response('Not found', 404);
        });

        final service = E621ApiService(
          client: client,
          profileRequestDelay: Duration.zero,
        );
        final profile = await service.fetchCurrentUserProfile(
          const E621Credentials(username: 'Tester', apiKey: 'secret_key'),
        );

        expect(profile, isNotNull);
        expect(profile!.id, 54321);
        expect(profile.name, 'tester');
        expect(profile.uploadSlots, 8);
        expect(profile.uploadKarma, 20);
        expect(profile.remainingUploadSlots, 8);
        expect(profile.postUploadCount, 42);
      },
    );
  });
}
