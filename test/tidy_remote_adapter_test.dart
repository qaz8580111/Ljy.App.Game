import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ljy_app_game/app/tidy_remote_adapter.dart';

class _Cdn extends Fake implements HttpClient {
  int requests = 0;
  final seen = <_CdnRequest>[];
  late _CdnResponse Function(Uri) respond;

  @override
  set connectionTimeout(Duration? value) {}
  @override
  set autoUncompress(bool value) {}
  @override
  void close({bool force = false}) {}
  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    requests++;
    final request = _CdnRequest(respond(url));
    seen.add(request);
    return request;
  }
}

class _CdnRequest extends Fake implements HttpClientRequest {
  _CdnRequest(this.response);
  final _CdnResponse response;
  @override
  bool followRedirects = true;
  @override
  final _CdnHeaders headers = _CdnHeaders();
  @override
  Future<HttpClientResponse> close() async => response;
}

class _CdnHeaders extends Fake implements HttpHeaders {
  _CdnHeaders([this.contentType]);
  @override
  final ContentType? contentType;
  final sent = <String, Object>{};
  @override
  String? value(String name) => null;
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    sent[name] = value;
  }
}

class _CdnResponse extends Stream<List<int>> implements HttpClientResponse {
  _CdnResponse(
    this.statusCode,
    this.bytes, {
    this.reportedLength,
    String mime = 'png',
  }) : headers = _CdnHeaders(ContentType('image', mime));
  final List<int> bytes;
  final int? reportedLength;
  @override
  final int statusCode;
  @override
  final HttpHeaders headers;
  @override
  int get contentLength => reportedLength ?? bytes.length;
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream.value(bytes).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Transport implements TidyHostTransport {
  @override
  Object? sessionIdentity = Object();
  final requests = <TidyHostRequest>[];
  final rejected = <Object>[];
  late Future<TidyHostResponse> Function() respond;

  @override
  Future<TidyHostResponse> send(TidyHostRequest request) {
    requests.add(request);
    return respond();
  }

  @override
  void onUnauthorized(Object sessionIdentity) => rejected.add(sessionIdentity);
}

TidyHostResponse _response(
  int status, [
  Object? json,
  Map<String, String> headers = const {},
]) => TidyHostResponse(
  status: status,
  headers: headers,
  body: json == null
      ? const Stream.empty()
      : Stream.value(utf8.encode(jsonEncode(json))),
);

const _progress = {
  'Code': 1,
  'Message': '成功',
  'Data': {
    'starBalance': 9,
    'ownedSkus': ['remote_old'],
    'unlockedRoomIds': ['bedroom', 'study'],
  },
};

const _itemIds = [
  'blocks',
  'car',
  'ball',
  'puzzle',
  'socks',
  'shirt',
  'hat',
  'shoes',
  'picturebook',
  'storybook',
];

List<TidyRemoteItem> _initialItems() => [
  for (var i = 0; i < _itemIds.length; i++)
    TidyRemoteItem(
      itemId: _itemIds[i],
      x: 65.0 + 94 * (i % 6),
      y: 313.0 + 80 * (i ~/ 6),
    ),
];

const _task = TidyRemoteTask(triggerCount: 2, targetId: 'blocks');

const _settlementJson = {
  'correctCount': 10,
  'itemCount': 10,
  'score': 100,
  'taskCompleted': true,
  'scoreStars': 2,
  'taskStars': 1,
  'earnedStars': 3,
  'settledAt': '2026-12-19T08:01:00Z',
};

Matcher _failure(int? status) => throwsA(
  isA<TidyRemoteException>().having((e) => e.status, 'status', status),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Transport host;
  late TidyRemoteAdapter remote;
  TidyRemoteAdapter adapter({
    Duration timeout = const Duration(seconds: 10),
    Future<String?> Function()? directory,
  }) => TidyRemoteAdapter(
    baseUrl: Uri.parse('https://api.invalid/deployment/v1/'),
    transport: host,
    cdnHosts: const {'cdn.invalid'},
    timeout: timeout,
    cacheDirectory: directory,
  );

  setUp(() {
    host = _Transport()..respond = (() async => _response(200, _progress));
    remote = adapter();
  });

  test('匿名联调发送四个请求，不携带凭据或用户 ID', () async {
    final requests = <http.Request>[];
    final anonymous = TidyRemoteAdapter(
      baseUrl: Uri.parse('https://api.invalid'),
      transport: TidyAnonymousTransport(
        clientFactory: () => MockClient((request) async {
          requests.add(request);
          final payload = request.url.path.endsWith('/shop')
              ? {'Code': 1, 'Message': '', 'Data': []}
              : _progress;
          return http.Response.bytes(utf8.encode(jsonEncode(payload)), 200);
        }),
      ),
      cdnHosts: const {'cdn.invalid'},
    );
    expect((await anonymous.progress()).starBalance, 9);
    expect(await anonymous.shop(), isEmpty);
    expect((await anonymous.redeem('remote_old')).ownedSkus, {'remote_old'});
    expect((await anonymous.unlockRoom('study')).unlockedRoomIds, {
      'bedroom',
      'study',
    });
    expect(requests.map((r) => '${r.method} ${r.url.path}'), [
      'GET /api/tidy/progress',
      'GET /api/tidy/shop',
      'POST /api/tidy/redeem',
      'POST /api/tidy/unlock-room',
    ]);
    expect(requests.map((r) => r.body), [
      '',
      '',
      '{"sku":"remote_old"}',
      '{"roomId":"study"}',
    ]);
    for (final request in requests) {
      expect(request.url.hasQuery, isFalse);
      expect(
        request.headers.keys.map((key) => key.toLowerCase()),
        isNot(anyElement(isIn(['cookie', 'authorization']))),
      );
    }
  });

  test('匿名联调收到空 401 时提示配置且不重试', () async {
    var attempts = 0;
    final anonymous = TidyRemoteAdapter(
      baseUrl: Uri.parse('https://api.invalid'),
      transport: TidyAnonymousTransport(
        clientFactory: () => MockClient((_) async {
          attempts++;
          return http.Response('', 401);
        }),
      ),
      cdnHosts: const {},
    );
    await expectLater(
      anonymous.progress(),
      throwsA(
        isA<TidyRemoteException>()
            .having((error) => error.status, 'status', 401)
            .having((error) => error.message, 'message', contains('部署版本')),
      ),
    );
    expect(attempts, 1);
  });

  test('uses the configured prefix, parses progress and sends only the requested entitlement', () async {
    final progress = await remote.progress();
    expect(progress.starBalance, 9);
    expect(progress.ownedSkus, {'remote_old'});
    expect(progress.unlockedRoomIds, {'bedroom', 'study'});
    await remote.redeem('remote_old');
    await remote.unlockRoom('study');
    expect(host.requests.map((request) => request.uri.path), [
      '/deployment/v1/api/tidy/progress',
      '/deployment/v1/api/tidy/redeem',
      '/deployment/v1/api/tidy/unlock-room',
    ]);
    expect(host.requests.first.method, 'GET');
    expect(host.requests[1].method, 'POST');
    expect(host.requests[1].headers['Content-Type'], 'application/json');
    expect(jsonDecode(host.requests[1].body!), {'sku': 'remote_old'});
    expect(jsonDecode(host.requests[2].body!), {'roomId': 'study'});
    expect(
      host.requests.expand((request) => request.headers.keys),
      isNot(contains('Cookie')),
    );
  });

  test(
    'parses the catalog, retaining server order and timestamp text',
    () async {
      host.respond = () async => _response(200, {
        'Code': 1,
        'Message': '',
        'Data': [
          {
            'sku': 'remote_1',
            'displayName': '一',
            'imageUrl': 'https://cdn.invalid/a.png',
            'starPrice': 4294967295,
            'sortOrder': 1,
            'updatedAt': '2026-12-19 10:00:00',
          },
        ],
      });
      final entry = (await remote.shop()).single;
      expect(entry.sku, 'remote_1');
      expect(entry.starPrice, 4294967295);
      expect(entry.updatedAt, '2026-12-19 10:00:00');
    },
  );

  test(
    'handles empty 401 exactly once per adapter without JSON parsing',
    () async {
      host.respond = () async => _response(401);
      await expectLater(remote.progress(), _failure(401));
      await expectLater(remote.progress(), _failure(401));
      expect(host.rejected, [host.sessionIdentity]);
    },
  );

  test('old and initially anonymous adapters cannot send after sign-in or account switch', () async {
    host.sessionIdentity = null;
    final anonymous = adapter();
    host.sessionIdentity = Object();
    await expectLater(anonymous.redeem('remote_old'), _failure(401));
    await expectLater(remote.unlockRoom('study'), _failure(401));
    expect(host.requests, isEmpty);
  });

  test('a delayed 401 cannot invalidate the replacement session', () async {
    final reply = Completer<TidyHostResponse>();
    host.respond = () => reply.future;
    final pending = remote.progress();
    host.sessionIdentity = Object();
    reply.complete(_response(401));
    await expectLater(pending, _failure(401));
    expect(host.rejected, isEmpty);
  });

  test('maps framework errors, requires Code 1 on 200, and rejects malformed fields', () async {
    host.respond = () async => _response(409, {'title': 'Conflict'});
    await expectLater(
      remote.progress(),
      throwsA(
        isA<TidyRemoteException>()
            .having((e) => e.status, 'status', 409)
            .having((e) => e.message, 'message', '星星余额不足'),
      ),
    );
    host.respond = () async => _response(200, {..._progress, 'Code': 2});
    await expectLater(remote.progress(), _failure(200));
    host.respond = () async => _response(200, {
      ..._progress,
      'Data': {'starBalance': -1},
    });
    await expectLater(remote.progress(), _failure(200));
  });

  test(
    'times out the body even if the host has already returned headers',
    () async {
      final body = StreamController<List<int>>();
      host.respond = () async =>
          TidyHostResponse(status: 200, body: body.stream);
      await expectLater(
        adapter(timeout: const Duration(milliseconds: 20)).progress(),
        _failure(200),
      );
      await body.close();
    },
  );

  test(
    'downloads once, commits verified bytes and reuses the disk cache',
    () async {
      final root = await Directory.systemTemp.createTemp('tidy_cache_test');
      addTearDown(() => root.delete(recursive: true));
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder)
          .drawColor(const ui.Color(0xffffffff), ui.BlendMode.src);
      final picture = recorder.endRecording();
      final image = await picture.toImage(1, 1);
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!
          .buffer
          .asUint8List();
      image.dispose();
      picture.dispose();
      final cdn = _Cdn()..respond = (_) => _CdnResponse(200, png);
      const url = 'https://cdn.invalid/one.png';
      await HttpOverrides.runZoned(() async {
        final online = adapter(directory: () async => root.path);
        final results = await Future.wait([
          online.image(url),
          online.image(url),
        ]);
        expect(results, [png, png]);
        expect(cdn.requests, 1);
        expect(cdn.seen.single.followRedirects, isFalse);
        expect(cdn.seen.single.headers.sent.keys, isNot(contains('cookie')));
        final cache = Directory.fromUri(
          root.uri.resolve('ljy_tidy_images_v1/'),
        );
        final files = await cache.list().toList();
        expect(files.single.path, endsWith('.img'));
        final offline = adapter(directory: () async => root.path);
        expect(await offline.image(url), png);
        expect(cdn.requests, 1);
      }, createHttpClient: (_) => cdn);
    },
  );

  test('rejects redirects, malformed images and oversized streams', () async {
    final cdn = _Cdn()
      ..respond = (uri) => switch (uri.path) {
        '/redirect' => _CdnResponse(302, []),
        '/large' => _CdnResponse(
          200,
          List.filled(5 * 1024 * 1024 + 1, 0),
          reportedLength: -1,
        ),
        _ => _CdnResponse(200, [1, 2, 3]),
      };
    await HttpOverrides.runZoned(() async {
      final online = adapter(directory: () async => null);
      for (final name in ['redirect', 'large', 'invalid']) {
        expect(await online.image('https://cdn.invalid/$name'), isNull);
      }
      expect(cdn.requests, 3);
      expect(cdn.seen.every((request) => !request.followRedirects), isTrue);
    }, createHttpClient: (_) => cdn);
  });

  test('加载场景目录并解析房间状态', () async {
    host.respond = () async => _response(200, {
      'Code': 1,
      'Message': '',
      'Data': [
        {
          'roomId': 'bedroom',
          'displayName': '儿童房',
          'unlockStarPrice': 0,
          'unlocked': true,
        },
        {
          'roomId': 'kitchen',
          'displayName': '厨房',
          'unlockStarPrice': 10,
          'unlocked': false,
        },
      ],
    });
    final rooms = await remote.rooms();
    expect(rooms.length, 2);
    expect(rooms[1].roomId, 'kitchen');
    expect(rooms[1].unlockStarPrice, 10);
    expect(rooms[1].unlocked, isFalse);
    expect(host.requests.single.uri.path, '/deployment/v1/api/tidy/rooms');
    expect(host.requests.single.method, 'GET');
  });

  test('结算上传初始物品、任务与完整动作并解析 settlement 和 progress', () async {
    host.respond = () async => _response(200, {
      'Code': 1,
      'Message': '',
      'Data': {'settlement': _settlementJson, 'progress': _progress['Data']},
    });
    final result = await remote.settle(
      roomId: 'bedroom',
      characterId: 'cat',
      items: _initialItems(),
      task: _task,
      actions: const [
        TidyRemoteAction.move(itemId: 'blocks', x: 500, y: 200),
        TidyRemoteAction.deliver(itemId: 'blocks'),
      ],
    );
    expect(result.settlement.earnedStars, 3);
    expect(result.settlement.score, 100);
    expect(result.progress.starBalance, 9);
    expect(host.requests.last.uri.path, '/deployment/v1/api/tidy/settle');
    expect(host.requests.last.method, 'POST');
    final body = jsonDecode(host.requests.last.body!) as Map;
    expect(body.keys.toSet(), {
      'roomId',
      'characterId',
      'items',
      'task',
      'actions',
    });
    expect(body['roomId'], 'bedroom');
    expect(body['characterId'], 'cat');
    final items = body['items'] as List;
    expect(items.length, 10);
    expect(items.first, {'itemId': 'blocks', 'x': 65.0, 'y': 313.0});
    expect((items.first as Map).keys.toSet(), {'itemId', 'x', 'y'});
    expect(body['task'], {'triggerCount': 2, 'targetId': 'blocks'});
    final actions = body['actions'] as List;
    expect(actions[0], {
      'type': 'move',
      'itemId': 'blocks',
      'x': 500.0,
      'y': 200.0,
    });
    expect(actions[1], {'type': 'deliver', 'itemId': 'blocks'});
    expect((actions[1] as Map).containsKey('x'), isFalse);
    expect((actions[1] as Map).containsKey('y'), isFalse);

    await remote.settle(
      roomId: 'kitchen',
      items: _initialItems(),
      task: _task,
      actions: const [],
    );
    final secondBody = jsonDecode(host.requests.last.body!) as Map;
    expect(secondBody.containsKey('characterId'), isFalse);
    expect(secondBody['roomId'], 'kitchen');
    expect(secondBody['actions'], isEmpty);
  });

  test('星星流水支持 limit 与 cursor 分页并解析记录', () async {
    host.respond = () async => _response(200, {
      'Code': 1,
      'Message': '',
      'Data': {
        'items': [
          {
            'transactionId': '128',
            'type': 'round_reward',
            'delta': 1,
            'balanceAfter': 12,
            'itemRef': null,
            'createdAt': '2026-12-19T08:01:00Z',
          },
          {
            'transactionId': '127',
            'type': 'redeem',
            'delta': -5,
            'balanceAfter': 11,
            'itemRef': 'cat_sticker',
            'createdAt': '2026-12-19T07:59:00Z',
          },
        ],
        'nextCursor': 'MTI3',
      },
    });
    final page = await remote.starTransactions(limit: 50, cursor: 'MTI4');
    expect(page.items.length, 2);
    expect(page.items.first.delta, 1);
    expect(page.items.last.itemRef, 'cat_sticker');
    expect(page.nextCursor, 'MTI3');
    expect(host.requests.single.uri.queryParameters, {
      'limit': '50',
      'cursor': 'MTI4',
    });
  });

  test('新接口错误返回 errorCode 并保留 Retry-After', () async {
    host.respond = () async => _response(
      429,
      {
        'Code': 0,
        'Message': '请求过于频繁，请稍后重试',
        'Data': {'errorCode': 'RATE_LIMITED'},
      },
      {'Retry-After': '7'},
    );
    await expectLater(
      remote.settle(
        roomId: 'bedroom',
        characterId: 'cat',
        items: _initialItems(),
        task: _task,
        actions: const [],
      ),
      throwsA(
        isA<TidyRemoteException>()
            .having((e) => e.status, 'status', 429)
            .having((e) => e.errorCode, 'errorCode', 'RATE_LIMITED')
            .having(
              (e) => e.retryAfter,
              'retryAfter',
              const Duration(seconds: 7),
            )
            .having((e) => e.message, 'message', '请求过于频繁，请稍后重试'),
      ),
    );
  });
}
