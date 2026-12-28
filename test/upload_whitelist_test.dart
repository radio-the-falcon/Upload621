import 'package:flutter_test/flutter_test.dart';
import 'package:upload621/domain/models/upload_whitelist.dart';

void main() {
  group('UploadWhitelist', () {
    test('accepts whitelisted domains and paths', () {
      expect(
        UploadWhitelist.matchUrl('https://d.furaffinity.net/art/wolf.png')
            ?.name,
        'FurAffinity',
      );
      expect(
        UploadWhitelist.matchUrl(
          'https://cdn.discordapp.com/attachments/123/456/img.png',
        )?.name,
        'Discord',
      );
      expect(
        UploadWhitelist.matchUrl(
          'https://bsky.social/xrpc/com.atproto.sync.getBlob?did=abc&cid=xyz',
        )?.name,
        'Bluesky (old)',
      );
      expect(
        UploadWhitelist.matchUrl('https://aryion.com/g4/data/12345.png')?.name,
        "aryion.com / Eka's Portal",
      );
      expect(
        UploadWhitelist.matchUrl(
          'https://upload.wikimedia.org/wikipedia/commons/a/ab/Test.png',
        )?.name,
        'Wikimedia',
      );
    });

    test('rejects non-whitelisted domains and disallowed paths', () {
      expect(
        UploadWhitelist.validateUrl('https://example.com/art.png'),
        contains('upload whitelist'),
      );
      expect(
        UploadWhitelist.validateUrl('https://aryion.com/g4/view/12345'),
        contains('upload whitelist'),
      );
      expect(
        UploadWhitelist.validateUrl('not a url'),
        contains('valid http:// or https://'),
      );
    });

    test('rewrites cdn.bsky.app URLs to whitelisted getBlob URLs', () {
      const cdnUrl =
          'https://cdn.bsky.app/img/feed_fullsize/plain/did:plc:zqj6vixzhntlx2svgawev3jj/bafkreibagckbu47bfrmu2ndyd6ccprwwo53l7by44efdr2pdovxsmcphna';
      const expected =
          'https://bsky.social/xrpc/com.atproto.sync.getBlob?cid=bafkreibagckbu47bfrmu2ndyd6ccprwwo53l7by44efdr2pdovxsmcphna&did=did:plc:zqj6vixzhntlx2svgawev3jj';

      expect(UploadWhitelist.suggestWhitelistedUrl(cdnUrl), expected);
      expect(UploadWhitelist.suggestWhitelistedUrl('$cdnUrl@jpeg'), expected);
      expect(UploadWhitelist.matchUrl(expected)?.name, 'Bluesky (old)');
      expect(
        UploadWhitelist.suggestWhitelistedUrl('https://example.com/a.png'),
        isNull,
      );
    });

    test('rewrites Discord, Dropbox, Imgur, Reddit, and Weibo URLs', () {
      const discord =
          'https://media.discordapp.net/attachments/1/2/art.png?ex=abc&width=400&height=300';
      expect(
        UploadWhitelist.suggestWhitelistedUrl(discord),
        'https://cdn.discordapp.com/attachments/1/2/art.png?ex=abc',
      );

      const dropbox =
          'https://www.dropbox.com/scl/fi/abc123/art.png?rlkey=xyz&dl=0';
      expect(
        UploadWhitelist.suggestWhitelistedUrl(dropbox),
        'https://dl.dropboxusercontent.com/scl/fi/abc123/art.png?rlkey=xyz',
      );

      expect(
        UploadWhitelist.suggestWhitelistedUrl('https://imgur.com/aBcDe12.png'),
        'https://i.imgur.com/aBcDe12.png',
      );
      expect(
        UploadWhitelist.suggestWhitelistedUrl('https://imgur.com/a/album123'),
        isNull,
      );

      expect(
        UploadWhitelist.suggestWhitelistedUrl(
          'https://preview.redd.it/wolf-art-v0-abc123.png?width=640&format=png',
        ),
        'https://i.redd.it/wolf-art-v0-abc123.png',
      );

      expect(
        UploadWhitelist.suggestWhitelistedUrl(
          'https://wx2.sinaimg.cn/mw2000/006abcgy1.jpg',
        ),
        'https://wx2.sinaimg.cn/original/006abcgy1.jpg',
      );
    });
  });
}
