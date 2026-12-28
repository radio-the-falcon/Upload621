/// A single domain + path rule from e621's upload whitelist.
class UploadWhitelistRule {
  UploadWhitelistRule({
    required String domainPattern,
    required String pathPattern,
    required this.name,
    required this.urlStub,
  })  : _domainRegex = RegExp('^($domainPattern)\$', caseSensitive: false),
        _pathRegex = RegExp('^($pathPattern)\$');

  final String name;
  final String urlStub;
  final RegExp _domainRegex;
  final RegExp _pathRegex;

  bool matches(Uri uri) {
    if (uri.host.isEmpty) return false;
    final pathAndQuery = uri.hasQuery ? '${uri.path}?${uri.query}' : uri.path;
    return _domainRegex.hasMatch(uri.host) &&
        (_pathRegex.hasMatch(uri.path) || _pathRegex.hasMatch(pathAndQuery));
  }
}

/// Validates `upload[direct_url]` values against e621's upload whitelist.
class UploadWhitelist {
  const UploadWhitelist._();

  static final List<UploadWhitelistRule> rules = [
    UploadWhitelistRule(
        domainPattern: r'.+\.4cdn\.org',
        pathPattern: r'\/.+',
        name: '4chan',
        urlStub: '*.4cdn.org/*'),
    UploadWhitelistRule(
        domainPattern: r'co\.llection\.pics',
        pathPattern: r'\/_images\/.+',
        name: '4chan repository "/co/llection"',
        urlStub: 'co.llection.pics/_images/*'),
    UploadWhitelistRule(
        domainPattern: r'vidya\.pics',
        pathPattern: r'\/_images\/.+',
        name: '4chan repository "/v/"',
        urlStub: 'vidya.pics/_images/*'),
    UploadWhitelistRule(
        domainPattern: r'agn\.ph',
        pathPattern: r'\/.+',
        name: 'AGNPH',
        urlStub: 'agn.ph/*'),
    UploadWhitelistRule(
        domainPattern: r'artconomy\.com',
        pathPattern: r'\/media\/.+',
        name: 'Artconomy',
        urlStub: 'artconomy.com/media/*'),
    UploadWhitelistRule(
        domainPattern: r'images\.artfight\.net',
        pathPattern: r'\/.+',
        name: 'ArtFight',
        urlStub: 'images.artfight.net/*'),
    UploadWhitelistRule(
        domainPattern: r'(cdn.\.)?artstation\.com',
        pathPattern: r'\/.+',
        name: 'Artstation',
        urlStub: 'artstation.com/* (or cdnX.artstation.com/*)'),
    UploadWhitelistRule(
        domainPattern: r'aryion\.com',
        pathPattern: r'\/g4\/data\/.+',
        name: "aryion.com / Eka's Portal",
        urlStub: 'aryion.com/g4/data/*'),
    UploadWhitelistRule(
        domainPattern: r'[-A-Za-z0-9]+\.[-A-Za-z0-9]+\.host\.bsky\.network',
        pathPattern: r'\/xrpc\/com\.atproto\.sync\.getBlob.*',
        name: 'Bluesky',
        urlStub: '*.*.host.bsky.network/xrpc/com.atproto.sync.getBlob*'),
    UploadWhitelistRule(
        domainPattern: r'bsky\.social',
        pathPattern: r'\/xrpc\/com\.atproto\.sync\.getBlob.*',
        name: 'Bluesky (old)',
        urlStub: 'bsky.social/xrpc/com.atproto.sync.getBlob*'),
    UploadWhitelistRule(
        domainPattern:
            r'[-a-z0-9]+-host-bsky-network-public\.[a-z0-9]+\.r2\.cloudflarestorage\.com',
        pathPattern: r'\/blocks\/.+',
        name: 'Bluesky (r2)',
        urlStub: '*-host-bsky-network-public.*.r2.cloudflarestorage.com/blocks/*'),
    UploadWhitelistRule(
        domainPattern: r'img\.booru\.org',
        pathPattern: r'\/.+',
        name: 'Booru.org',
        urlStub: 'img.booru.org/*'),
    UploadWhitelistRule(
        domainPattern: r'cdn\.cara\.app',
        pathPattern: r'\/production\/posts\/.+',
        name: 'Cara',
        urlStub: 'cdn.cara.app/production/posts/*'),
    UploadWhitelistRule(
        domainPattern: r'files\.catbox\.moe',
        pathPattern: r'\/.+',
        name: 'Catbox',
        urlStub: 'files.catbox.moe/*'),
    UploadWhitelistRule(
        domainPattern: r'staging\.cohostcdn\.org',
        pathPattern: r'\/attachment\/.+',
        name: 'Cohost',
        urlStub: 'staging.cohostcdn.org/attachment/*'),
    UploadWhitelistRule(
        domainPattern: r'cdn\.donmai\.us',
        pathPattern: r'\/.+',
        name: 'Danbooru',
        urlStub: 'cdn.donmai.us/*'),
    UploadWhitelistRule(
        domainPattern: r'derpicdn\.net',
        pathPattern: r'\/.+',
        name: 'Derpibooru',
        urlStub: 'derpicdn.net/*'),
    UploadWhitelistRule(
        domainPattern: r'[^.]+\.deviantart\.(net|com)',
        pathPattern: r'\/.+',
        name: 'DeviantArt',
        urlStub: '*.deviantart.com/* (or .net)'),
    UploadWhitelistRule(
        domainPattern: r'images-wixmp(-.+)?\.wixmp\.com',
        pathPattern: r'\/.+',
        name: 'DeviantArt (wixmp)',
        urlStub: 'images-wixmp-*.wixmp.com/*'),
    UploadWhitelistRule(
        domainPattern: r'cdn\.discordapp\.com',
        pathPattern: r'\/.+',
        name: 'Discord',
        urlStub: 'cdn.discordapp.com/*'),
    UploadWhitelistRule(
        domainPattern: r'dl\.dropboxusercontent\.com',
        pathPattern: r'\/.+',
        name: 'Dropbox',
        urlStub: 'dl.dropboxusercontent.com/*'),
    UploadWhitelistRule(
        domainPattern: r'[^.]+\.fbcdn\.net',
        pathPattern: r'\/.+',
        name: 'Facebook',
        urlStub: '*.fbcdn.net/*'),
    UploadWhitelistRule(
        domainPattern: r'fchan\.us',
        pathPattern: r'\/.+',
        name: 'fchan',
        urlStub: 'fchan.us/*'),
    UploadWhitelistRule(
        domainPattern: r'static\.f-list\.net',
        pathPattern: r'\/images\/charimage\/.+',
        name: 'F-List.net',
        urlStub: 'static.f-list.net/images/charimage/*'),
    UploadWhitelistRule(
        domainPattern: r'[^.]+\.furaffinity\.net',
        pathPattern: r'\/.+',
        name: 'FurAffinity',
        urlStub: '*.furaffinity.net/*'),
    UploadWhitelistRule(
        domainPattern: r'd3gz42uwgl1r1y\.cloudfront\.net',
        pathPattern: r'\/.+',
        name: 'FurryNetwork',
        urlStub: 'd3gz42uwgl1r1y.cloudfront.net/*'),
    UploadWhitelistRule(
        domainPattern: r'gelbooru\.com',
        pathPattern: r'\/.+',
        name: 'Gelbooru',
        urlStub: 'gelbooru.com/*'),
    UploadWhitelistRule(
        domainPattern: r'pictures\.hentai-foundry\.com',
        pathPattern: r'\/.+',
        name: 'Hentai Foundry',
        urlStub: 'pictures.hentai-foundry.com/*'),
    UploadWhitelistRule(
        domainPattern: r'[^.]+\.hiccears\.com',
        pathPattern: r'\/.+',
        name: 'Hiccears',
        urlStub: '*.hiccears.com/*'),
    UploadWhitelistRule(
        domainPattern: r'i\.ibb\.co',
        pathPattern: r'\/.+',
        name: 'imgbb',
        urlStub: 'i.ibb.co/*'),
    UploadWhitelistRule(
        domainPattern: r'i\.imgur\.com',
        pathPattern: r'\/.+',
        name: 'Imgur',
        urlStub: 'i.imgur.com/*'),
    UploadWhitelistRule(
        domainPattern: r'inkbunny\.net',
        pathPattern: r'\/.+',
        name: 'Inkbunny (new)',
        urlStub: 'inkbunny.net/*'),
    UploadWhitelistRule(
        domainPattern: r'[^.]+\.ib\.metapix\.net',
        pathPattern: r'\/.+',
        name: 'Inkbunny (old)',
        urlStub: '*.ib.metapix.net/*'),
    UploadWhitelistRule(
        domainPattern: r'itaku\.ee',
        pathPattern: r'\/api\/media(_.)?\/.+',
        name: 'Itaku',
        urlStub: 'itaku.ee/api/media/*'),
    UploadWhitelistRule(
        domainPattern: r'imglf.+\.lf127\.net',
        pathPattern: r'\/img\/.+',
        name: 'Lofter',
        urlStub: 'imglf*.lf127.net/img/*'),
    UploadWhitelistRule(
        domainPattern: r'cdn\.masto\.host',
        pathPattern: r'\/mastodonart\/media_attachments\/files\/.+',
        name: 'Mastodon (masto.host)',
        urlStub: 'cdn.masto.host/mastodonart/media_attachments/files/*'),
    UploadWhitelistRule(
        domainPattern: r'mastodon\.art',
        pathPattern: r'\/.+',
        name: 'Mastodon.art',
        urlStub: 'mastodon.art/*'),
    UploadWhitelistRule(
        domainPattern: r'media\.baraag\.net',
        pathPattern: r'\/.+',
        name: 'Baraag',
        urlStub: 'media.baraag.net/*'),
    UploadWhitelistRule(
        domainPattern: r'medias\.meow\.social',
        pathPattern: r'\/.+',
        name: 'Meow.social',
        urlStub: 'medias.meow.social/*'),
    UploadWhitelistRule(
        domainPattern: r'media\.misskeyusercontent\.com',
        pathPattern: r'\/io\/.+',
        name: 'Misskey',
        urlStub: 'media.misskeyusercontent.com/io/*'),
    UploadWhitelistRule(
        domainPattern: r'art\.ngfiles\.com',
        pathPattern: r'\/.+',
        name: 'Newgrounds',
        urlStub: 'art.ngfiles.com/*'),
    UploadWhitelistRule(
        domainPattern: r'pic\.nijie\.(net|info)',
        pathPattern: r'\/.+',
        name: 'Nijie',
        urlStub: 'pic.nijie.net/* (or .info)'),
    UploadWhitelistRule(
        domainPattern: r'.+\.paheal\.net',
        pathPattern: r'\/.+',
        name: 'Paheal',
        urlStub: '*.paheal.net/*'),
    UploadWhitelistRule(
        domainPattern: r'(.+\.)?patreon\.com',
        pathPattern: r'\/.+',
        name: 'Patreon',
        urlStub: 'patreon.com/* (or *.patreon.com/*)'),
    UploadWhitelistRule(
        domainPattern: r'c10\.patreonusercontent\.com',
        pathPattern: r'\/.+',
        name: 'Patreon CDN',
        urlStub: 'c10.patreonusercontent.com/*'),
    UploadWhitelistRule(
        domainPattern: r'img\.pawoo\.net',
        pathPattern: r'\/.+',
        name: 'Pawoo',
        urlStub: 'img.pawoo.net/*'),
    UploadWhitelistRule(
        domainPattern: r'images\.picarto\.tv',
        pathPattern: r'\/gallery\/.+',
        name: 'Picarto',
        urlStub: 'images.picarto.tv/gallery/*'),
    UploadWhitelistRule(
        domainPattern: r'piczel\.tv',
        pathPattern: r'\/.+',
        name: 'piczel.tv',
        urlStub: 'piczel.tv/*'),
    UploadWhitelistRule(
        domainPattern: r'img.\.pillowfort\.social',
        pathPattern: r'\/posts\/.+',
        name: 'Pillowfort',
        urlStub: 'imgX.pillowfort.social/posts/*'),
    UploadWhitelistRule(
        domainPattern: r'.+\.pximg\.net',
        pathPattern: r'\/.+',
        name: 'Pixiv',
        urlStub: '*.pximg.net/*'),
    UploadWhitelistRule(
        domainPattern: r'downloads\.fanbox\.cc',
        pathPattern: r'\/.+',
        name: 'Pixiv Fanbox',
        urlStub: 'downloads.fanbox.cc/*'),
    UploadWhitelistRule(
        domainPattern: r'images\.plurk\.com',
        pathPattern: r'\/.+',
        name: 'Plurk',
        urlStub: 'images.plurk.com/*'),
    UploadWhitelistRule(
        domainPattern: r'i\.redd\.it',
        pathPattern: r'\/.+',
        name: 'Reddit',
        urlStub: 'i.redd.it/*'),
    UploadWhitelistRule(
        domainPattern: r'.+\.rule34\.xxx',
        pathPattern: r'\/.+',
        name: 'Rule34.xxx',
        urlStub: '*.rule34.xxx/*'),
    UploadWhitelistRule(
        domainPattern: r'www\.sofurryfiles\.com',
        pathPattern: r'\/.+',
        name: 'SoFurry',
        urlStub: 'www.sofurryfiles.com/*'),
    UploadWhitelistRule(
        domainPattern: r'sonic\.sega\.jp',
        pathPattern: r'\/sonicchannel\/enjoy\/image\/.+',
        name: 'Sonic Channel',
        urlStub: 'sonic.sega.jp/sonicchannel/enjoy/image/*'),
    UploadWhitelistRule(
        domainPattern: r'.+\.tumblr\.com',
        pathPattern: r'\/.+',
        name: 'Tumblr',
        urlStub: '*.tumblr.com/*'),
    UploadWhitelistRule(
        domainPattern: r'media\.tumblr\.com',
        pathPattern: r'\/.+',
        name: 'Tumblr (media)',
        urlStub: 'media.tumblr.com/*'),
    UploadWhitelistRule(
        domainPattern: r'.+\.twimg\.com',
        pathPattern: r'\/.+',
        name: 'Twitter',
        urlStub: '*.twimg.com/*'),
    UploadWhitelistRule(
        domainPattern: r'u18chan\.com',
        pathPattern: r'\/.+',
        name: 'U-18Chan',
        urlStub: 'u18chan.com/*'),
    UploadWhitelistRule(
        domainPattern: r'us-p\.vclart\.net',
        pathPattern: r'\/.+',
        name: 'VCL',
        urlStub: 'us-p.vclart.net/*'),
    UploadWhitelistRule(
        domainPattern: r'.+\.userapi\.com',
        pathPattern: r'\/.+',
        name: 'VK.com',
        urlStub: '*.userapi.com/*'),
    UploadWhitelistRule(
        domainPattern: r'cdn\.weasyl\.com',
        pathPattern: r'\/.+',
        name: 'Weasyl',
        urlStub: 'cdn.weasyl.com/*'),
    UploadWhitelistRule(
        domainPattern: r'wx.+\.sinaimg\.cn',
        pathPattern: r'\/original\/.+',
        name: 'Weibo',
        urlStub: 'wx*.sinaimg.cn/original/*'),
    UploadWhitelistRule(
        domainPattern: r'upload\.wikimedia\.org',
        pathPattern: r'\/.+',
        name: 'Wikimedia',
        urlStub: 'upload.wikimedia.org/*'),
    UploadWhitelistRule(
        domainPattern: r'cdn\.woof\.tech',
        pathPattern: r'\/media_attachments\/files\/.+',
        name: 'Woof Tech',
        urlStub: 'cdn.woof.tech/media_attachments/files/*'),
  ];

  /// Returns the matching whitelist rule for [rawUrl], or `null` if not allowed.
  static UploadWhitelistRule? matchUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return null;
    }

    for (final rule in rules) {
      if (rule.matches(uri)) return rule;
    }
    return null;
  }

  /// Validates [rawUrl], returning an error message or `null` if whitelisted.
  static String? validateUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;

    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return 'Enter a valid http:// or https:// URL.';
    }

    if (matchUrl(trimmed) == null) {
      return 'URL is not on e621\'s upload whitelist. Download and upload the file instead.';
    }
    return null;
  }

  static final RegExp _blueskyCdnPathRegex = RegExp(
    r'^/img/[^/]+/plain/(did:[^/]+)/([^/@]+)(?:@[^/]+)?$',
  );
  static final RegExp _imgurDirectFilePathRegex = RegExp(
    r'^/([A-Za-z0-9]+\.(?:png|jpe?g|gif|webp|mp4))$',
    caseSensitive: false,
  );
  static final RegExp _weiboDomainRegex = RegExp(
    r'^wx.+\.sinaimg\.cn$',
    caseSensitive: false,
  );
  static final RegExp _weiboNonOriginalPathRegex = RegExp(
    r'^/(?:mw\d+|large|bmiddle|orj\d+|thumb\d+|small|square)/(.+)$',
  );

  /// Suggests a whitelisted replacement URL when a known non-whitelisted CDN,
  /// proxy, or share URL can be deterministically rewritten to its original.
  static String? suggestWhitelistedUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return null;
    }

    final host = uri.host.toLowerCase();

    // Bluesky CDN -> ATProto getBlob
    if (host == 'cdn.bsky.app') {
      final match = _blueskyCdnPathRegex.firstMatch(uri.path);
      if (match == null) return null;
      final did = match.group(1)!;
      final cid = match.group(2)!;
      return 'https://bsky.social/xrpc/com.atproto.sync.getBlob?cid=$cid&did=$did';
    }

    // Discord media proxy -> CDN original
    if (host == 'media.discordapp.net' &&
        uri.path.startsWith('/attachments/')) {
      final filteredQuery = Map<String, String>.from(uri.queryParameters)
        ..remove('width')
        ..remove('height')
        ..remove('format');
      return Uri(
        scheme: 'https',
        host: 'cdn.discordapp.com',
        path: uri.path,
        queryParameters: filteredQuery.isEmpty ? null : filteredQuery,
      ).toString();
    }

    // Dropbox share link -> dl.dropboxusercontent.com
    if ((host == 'www.dropbox.com' || host == 'dropbox.com') &&
        (uri.path.startsWith('/s/') || uri.path.startsWith('/scl/fi/'))) {
      final filteredQuery = Map<String, String>.from(uri.queryParameters)
        ..remove('dl');
      return Uri(
        scheme: 'https',
        host: 'dl.dropboxusercontent.com',
        path: uri.path,
        queryParameters: filteredQuery.isEmpty ? null : filteredQuery,
      ).toString();
    }

    // Imgur direct filename on page host -> i.imgur.com
    if (host == 'imgur.com' ||
        host == 'www.imgur.com' ||
        host == 'm.imgur.com') {
      final match = _imgurDirectFilePathRegex.firstMatch(uri.path);
      if (match == null) return null;
      return 'https://i.imgur.com/${match.group(1)!}';
    }

    // Reddit preview -> i.redd.it
    if (host == 'preview.redd.it' && uri.path.length > 1) {
      return 'https://i.redd.it${uri.path}';
    }

    // Weibo resized path -> /original/
    if (_weiboDomainRegex.hasMatch(host)) {
      final match = _weiboNonOriginalPathRegex.firstMatch(uri.path);
      if (match == null) return null;
      return 'https://$host/original/${match.group(1)!}';
    }

    return null;
  }
}
