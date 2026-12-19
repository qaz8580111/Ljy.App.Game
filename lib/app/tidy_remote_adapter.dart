import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:game_core/game_core.dart';
import 'package:http/http.dart' as http;

import 'tidy_image_cache_stub.dart'
    if (dart.library.io) 'tidy_image_cache_io.dart'
    if (dart.library.js_interop) 'tidy_image_cache_web.dart';

abstract interface class TidyHostTransport {
  /// Stable, opaque identity for the current real backend session; null when
  /// signed out or when login has not established a compatible session.
  Object? get sessionIdentity;

  /// 指定会话的凭据；会话为 null 时不得发送凭据。禁止重定向，
  /// 并遵守超时和响应流取消。
  Future<TidyHostResponse> send(TidyHostRequest request);

  /// Invalidate only the supplied session and let the host handle re-login.
  void onUnauthorized(Object sessionIdentity);
}

class TidyHostRequest {
  const TidyHostRequest({
    required this.sessionIdentity,
    required this.method,
    required this.uri,
    required this.headers,
    required this.timeout,
    this.body,
  });

  final Object? sessionIdentity;
  final String method;
  final Uri uri;
  final Map<String, String> headers;
  final Duration timeout;
  final String? body;
}

class TidyHostResponse {
  const TidyHostResponse({
    required this.status,
    required this.body,
    this.headers = const {},
  });

  final int status;
  final Stream<List<int>> body;
  final Map<String, String> headers;
}

/// 宿主的匿名联调传输，不读取账号或登录状态。
final class TidyAnonymousTransport implements TidyHostTransport {
  TidyAnonymousTransport({http.Client Function()? clientFactory})
    : _clientFactory = clientFactory ?? http.Client.new;

  final http.Client Function() _clientFactory;

  @override
  Object? get sessionIdentity => null;

  @override
  void onUnauthorized(Object sessionIdentity) {}

  @override
  Future<TidyHostResponse> send(TidyHostRequest request) async {
    if (request.sessionIdentity != null) {
      throw ArgumentError('匿名传输不能使用登录会话');
    }
    final client = _clientFactory();
    final timeout = Timer(request.timeout, client.close);
    try {
      final outbound = http.Request(request.method, request.uri)
        ..followRedirects = false;
      for (final name in const ['Accept', 'Content-Type']) {
        final value = request.headers[name];
        if (value != null) outbound.headers[name] = value;
      }
      if (request.body case final body?) outbound.body = body;
      final response = await client.send(outbound);
      return TidyHostResponse(
        status: response.statusCode,
        headers: response.headers,
        body: Stream.multi((output) {
          final subscription = response.stream.listen(
            output.addSync,
            onError: output.addErrorSync,
            onDone: output.closeSync,
          );
          output.onCancel = () {
            timeout.cancel();
            client.close();
            return subscription.cancel();
          };
        }),
      );
    } catch (_) {
      timeout.cancel();
      client.close();
      rethrow;
    }
  }
}

class TidyRemoteAdapter implements TidyRemote {
  TidyRemoteAdapter({
    required Uri baseUrl,
    required TidyHostTransport transport,
    required Set<String> cdnHosts,
    Future<String?> Function()? cacheDirectory,
    Duration timeout = const Duration(seconds: 10),
  }) : _baseUrl = _validateBase(baseUrl),
       _transport = transport,
       _anonymous = transport is TidyAnonymousTransport,
       _expectedSession = transport.sessionIdentity,
       _timeout = timeout,
       _cdnHosts = Set.unmodifiable(cdnHosts.map((host) => host.toLowerCase())),
       _images = TidyImageCache(cacheDirectory);

  static const _maxBody = 256 * 1024;
  final Uri _baseUrl;
  final TidyHostTransport _transport;
  final bool _anonymous;
  final Object? _expectedSession;
  final Duration _timeout;
  final Set<String> _cdnHosts;
  final TidyImageCache _images;
  Object? _notifiedSession;

  static Uri _validateBase(Uri uri) {
    if (uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.authority.contains('@') ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw ArgumentError('Tidy API 基址必须为不含凭据、查询及片段的 HTTPS 地址');
    }
    return uri;
  }

  @override
  Future<TidyRemoteProgress> progress() =>
      _request(const ['progress'], _progress, legacy: true);

  @override
  Future<List<TidyRemoteGood>> shop() => _request(const ['shop'], (data) {
    if (data is! List<Object?>) throw const FormatException();
    return List.unmodifiable(
      data.map((item) {
        final row = _object(item);
        return TidyRemoteGood(
          sku: _string(row['sku']),
          displayName: _string(row['displayName']),
          imageUrl: _string(row['imageUrl']),
          starPrice: _uint32(row['starPrice']),
          sortOrder: _uint32(row['sortOrder']),
          updatedAt: _string(row['updatedAt']),
        );
      }),
    );
  }, legacy: true);

  @override
  Future<TidyRemoteProgress> redeem(String sku) => _request(
    const ['redeem'],
    _progress,
    payload: {'sku': sku},
    legacy: true,
  );

  @override
  Future<TidyRemoteProgress> unlockRoom(String roomId) => _request(
    const ['unlock-room'],
    _progress,
    payload: {'roomId': roomId},
    legacy: true,
  );

  @override
  Future<List<TidyRemoteRoom>> rooms() => _request(const ['rooms'], (data) {
    if (data is! List<Object?>) throw const FormatException();
    return List.unmodifiable(data.map(_roomEntry));
  });

  @override
  Future<TidyRemoteSettleResult> settle({
    required String roomId,
    String? characterId,
    required List<TidyRemoteItem> items,
    required TidyRemoteTask task,
    required List<TidyRemoteAction> actions,
  }) => _request(
    const ['settle'],
    (data) {
      final row = _object(data);
      return TidyRemoteSettleResult(
        settlement: _settlement(row['settlement']),
        progress: _progress(row['progress']),
      );
    },
    payload: {
      'roomId': roomId,
      if (characterId != null) 'characterId': characterId,
      'items': [for (final item in items) item.toJson()],
      'task': task.toJson(),
      'actions': [for (final action in actions) action.toJson()],
    },
  );

  @override
  Future<TidyRemoteTransactionPage> starTransactions({
    int limit = 20,
    String? cursor,
  }) {
    if (limit < 1 || limit > 100) {
      throw ArgumentError.value(limit, 'limit', '必须在 1～100 之间');
    }
    return _request(
      const ['star-transactions'],
      _transactionPage,
      query: {'limit': '$limit', if (cursor != null) 'cursor': cursor},
    );
  }

  @override
  Future<Uint8List?> image(String imageUrl) async {
    final session = _expectedSession;
    if ((!_anonymous && session == null) ||
        _transport.sessionIdentity != session ||
        imageUrl.length > 4096) {
      return null;
    }
    final uri = Uri.tryParse(imageUrl);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.port != 443 ||
        uri.host.isEmpty ||
        !_cdnHosts.contains(uri.host) ||
        uri.authority.contains('@') ||
        uri.hasFragment) {
      return null;
    }
    final bytes = await _images.load(
      uri,
      () => _transport.sessionIdentity == session,
    );
    return _transport.sessionIdentity == session && bytes != null
        ? Uint8List.fromList(bytes)
        : null;
  }

  Future<T> _request<T>(
    List<String> endpoint,
    T Function(Object?) parse, {
    Map<String, Object?>? payload,
    Map<String, String>? query,
    bool legacy = false,
  }) async {
    final session = _expectedSession;
    if (!_anonymous && _transport.sessionIdentity == null) {
      throw const TidyRemoteException(status: 401, message: '请先登录');
    }
    if (_transport.sessionIdentity != session) {
      throw const TidyRemoteException(status: 401, message: '登录状态已变更');
    }
    final segments = _baseUrl.pathSegments.toList();
    if (segments.isNotEmpty && segments.last.isEmpty) segments.removeLast();
    var uri = _baseUrl.replace(
      pathSegments: [...segments, 'api', 'tidy', ...endpoint],
    );
    if (query != null) uri = uri.replace(queryParameters: query);
    final clock = Stopwatch()..start();
    Duration remaining() {
      final duration = _timeout - clock.elapsed;
      if (duration <= Duration.zero) throw TimeoutException('Tidy');
      return duration;
    }

    int? status;
    StreamIterator<List<int>>? reader;
    void checkSession() {
      if (_transport.sessionIdentity != session) {
        throw const TidyRemoteException(status: 401, message: '登录状态已变更');
      }
    }

    try {
      final headerTimeout = remaining();
      var waitingForHeaders = true;
      final pending = _transport
          .send(
            TidyHostRequest(
              sessionIdentity: session,
              method: payload == null ? 'GET' : 'POST',
              uri: uri,
              headers: payload == null
                  ? const {'Accept': 'application/json'}
                  : const {
                      'Accept': 'application/json',
                      'Content-Type': 'application/json',
                    },
              body: payload == null ? null : jsonEncode(payload),
              timeout: _timeout,
            ),
          )
          .then((response) {
            if (!waitingForHeaders) _discard(response.body);
            return response;
          });
      final response = await pending.timeout(
        headerTimeout,
        onTimeout: () {
          waitingForHeaders = false;
          throw TimeoutException('Tidy');
        },
      );
      status = response.status;
      if (status == 401 || _transport.sessionIdentity != session) {
        _discard(response.body);
        checkSession();
        if (_anonymous) {
          throw const TidyRemoteException(
            status: 401,
            message: '游戏接口拒绝了匿名访问，请检查接口地址、部署版本和网关配置',
          );
        }
        if (session != null && _notifiedSession != session) {
          _notifiedSession = session;
          try {
            _transport.onUnauthorized(session);
          } catch (_) {
            // Host UI failures must not hide the authentication error.
          }
        }
        throw const TidyRemoteException(status: 401, message: '请重新登录');
      }
      reader = StreamIterator(response.body);
      final bytes = BytesBuilder(copy: false);
      while (await reader.moveNext().timeout(remaining())) {
        if (bytes.length + reader.current.length > _maxBody) {
          throw const FormatException();
        }
        bytes.add(reader.current);
      }
      checkSession();
      if (status != 200) {
        final error = _httpError(bytes.takeBytes());
        throw TidyRemoteException(
          status: status,
          message:
              error?.message ??
              _statusMessage(
                status,
                legacy: legacy,
                errorCode: error?.errorCode,
              ),
          errorCode: error?.errorCode,
          retryAfter: _retryAfter(response.headers),
        );
      }
      final envelope = _object(jsonDecode(utf8.decode(bytes.takeBytes())));
      if (envelope['Code'] is! int ||
          envelope['Message'] is! String ||
          !envelope.containsKey('Data')) {
        throw const FormatException();
      }
      if (envelope['Code'] != 1) {
        final message = (envelope['Message'] as String).trim();
        final errorCode = _errorCodeFrom(envelope['Data']);
        throw TidyRemoteException(
          status: status,
          message: message.isNotEmpty
              ? message
              : errorCode != null
              ? _errorCodeMessage(errorCode)
              : '游戏服务未完成请求',
          errorCode: errorCode,
        );
      }
      return parse(envelope['Data']);
    } on TidyRemoteException {
      rethrow;
    } on TimeoutException {
      throw TidyRemoteException(status: status, message: '请求超时，请稍后刷新确认结果');
    } on FormatException {
      throw TidyRemoteException(
        status: status,
        message: status != null && status != 200
            ? _statusMessage(status, legacy: legacy)
            : '游戏服务返回了无效数据',
      );
    } on Exception {
      throw TidyRemoteException(
        status: status,
        message: status != null && status != 200
            ? _statusMessage(status, legacy: legacy)
            : '网络请求失败，请稍后重试',
      );
    } finally {
      final stream = reader;
      if (stream != null) unawaited(stream.cancel().catchError((Object _) {}));
    }
  }

  static void _discard(Stream<List<int>> body) {
    unawaited(
      body
          .listen(null, onError: (Object _) {})
          .cancel()
          .catchError((Object _) {}),
    );
  }

  static ({String? message, String? errorCode})? _httpError(Uint8List bytes) {
    try {
      final envelope = _object(jsonDecode(utf8.decode(bytes)));
      if (envelope['Code'] is! int) return null;
      final rawMessage = envelope['Message'];
      final message = rawMessage is String && rawMessage.trim().isNotEmpty
          ? rawMessage
          : null;
      final errorCode = _errorCodeFrom(envelope['Data']);
      if (message == null && errorCode == null) return null;
      return (message: message, errorCode: errorCode);
    } on FormatException {
      // Framework errors are not necessarily JSON business envelopes.
    }
    return null;
  }

  static String? _errorCodeFrom(Object? data) {
    if (data is! Map<String, Object?>) return null;
    final code = data['errorCode'];
    return code is String && code.isNotEmpty ? code : null;
  }

  static Duration? _retryAfter(Map<String, String> headers) {
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() != 'retry-after') continue;
      final seconds = int.tryParse(entry.value.trim());
      if (seconds != null && seconds >= 0) return Duration(seconds: seconds);
    }
    return null;
  }

  static String _statusMessage(
    int status, {
    bool legacy = false,
    String? errorCode,
  }) {
    if (!legacy && errorCode != null) return _errorCodeMessage(errorCode);
    if (legacy) {
      return switch (status) {
        400 => '请求参数无效',
        404 => '商品不存在或已下架',
        409 => '星星余额不足',
        415 => '请求格式不受支持',
        429 => '请求过于频繁，请稍后重试',
        _ => '游戏服务暂时不可用',
      };
    }
    return switch (status) {
      400 => '请求参数无效',
      403 => '没有操作权限',
      404 => '记录不存在',
      409 => '请求状态冲突',
      413 => '提交内容过大',
      415 => '请求格式不受支持',
      429 => '请求过于频繁，请稍后重试',
      _ => '游戏服务暂时不可用',
    };
  }

  static String _errorCodeMessage(String code) => switch (code) {
    'INVALID_REQUEST' => '请求参数无效',
    'INVALID_ROUND_ACTION' => '动作无效，请调整后重试',
    'CHARACTER_NOT_OWNED' => '尚未拥有该伙伴',
    'ROOM_LOCKED' => '房间尚未解锁',
    'PAYLOAD_TOO_LARGE' => '提交内容过大',
    'RATE_LIMITED' => '请求过于频繁，请稍后重试',
    'SERVICE_UNAVAILABLE' => '游戏服务暂时不可用',
    _ => '游戏服务暂时不可用',
  };

  static Map<String, Object?> _object(Object? data) {
    if (data is Map<String, Object?>) return data;
    throw const FormatException();
  }

  static String _string(Object? data) {
    if (data is String) return data;
    throw const FormatException();
  }

  static String? _nullableString(Object? data) {
    if (data == null || data is String) return data as String?;
    throw const FormatException();
  }

  static int _uint32(Object? data) {
    if (data is int && data >= 0 && data <= 0xffffffff) return data;
    throw const FormatException();
  }

  static int _int(Object? data) {
    if (data is int) return data;
    throw const FormatException();
  }

  static bool _bool(Object? data) {
    if (data is bool) return data;
    throw const FormatException();
  }

  static DateTime _dateTime(Object? data) {
    final parsed = DateTime.tryParse(_string(data));
    if (parsed == null) throw const FormatException();
    return parsed.toUtc();
  }

  static Set<String> _strings(Object? data) {
    if (data is! List<Object?>) throw const FormatException();
    return Set.unmodifiable(data.map(_string));
  }

  static TidyRemoteProgress _progress(Object? data) {
    final row = _object(data);
    final rooms = _strings(row['unlockedRoomIds']);
    if (!rooms.contains('bedroom') ||
        !const {'bedroom', 'kitchen', 'study'}.containsAll(rooms)) {
      throw const FormatException();
    }
    return TidyRemoteProgress(
      starBalance: _uint32(row['starBalance']),
      ownedSkus: _strings(row['ownedSkus']),
      unlockedRoomIds: rooms,
    );
  }

  static TidyRemoteRoom _roomEntry(Object? data) {
    final row = _object(data);
    final roomId = _string(row['roomId']);
    if (!const {'bedroom', 'kitchen', 'study'}.contains(roomId)) {
      throw const FormatException();
    }
    return TidyRemoteRoom(
      roomId: roomId,
      displayName: _string(row['displayName']),
      unlockStarPrice: _uint32(row['unlockStarPrice']),
      unlocked: _bool(row['unlocked']),
    );
  }

  static TidyRemoteSettlement _settlement(Object? data) {
    final row = _object(data);
    final correctCount = _int(row['correctCount']);
    final itemCount = _int(row['itemCount']);
    final score = _int(row['score']);
    final scoreStars = _int(row['scoreStars']);
    final taskStars = _int(row['taskStars']);
    final earnedStars = _int(row['earnedStars']);
    if (itemCount < 10 ||
        itemCount > 12 ||
        correctCount < 0 ||
        correctCount > itemCount ||
        score < 0 ||
        score > 100 ||
        scoreStars < 0 ||
        scoreStars > 2 ||
        taskStars < 0 ||
        taskStars > 1 ||
        earnedStars != scoreStars + taskStars) {
      throw const FormatException();
    }
    return TidyRemoteSettlement(
      correctCount: correctCount,
      itemCount: itemCount,
      score: score,
      taskCompleted: _bool(row['taskCompleted']),
      scoreStars: scoreStars,
      taskStars: taskStars,
      earnedStars: earnedStars,
      settledAt: _dateTime(row['settledAt']),
    );
  }

  static TidyRemoteTransactionPage _transactionPage(Object? data) {
    final row = _object(data);
    final rawItems = row['items'];
    if (rawItems is! List<Object?>) throw const FormatException();
    final items = rawItems.map((raw) {
      final item = _object(raw);
      final delta = _int(item['delta']);
      if (delta == 0) throw const FormatException();
      return TidyRemoteTransaction(
        transactionId: _string(item['transactionId']),
        type: _string(item['type']),
        delta: delta,
        balanceAfter: _uint32(item['balanceAfter']),
        itemRef: _nullableString(item['itemRef']),
        createdAt: _dateTime(item['createdAt']),
      );
    }).toList();
    return TidyRemoteTransactionPage(
      items: List.unmodifiable(items),
      nextCursor: _nullableString(row['nextCursor']),
    );
  }
}
