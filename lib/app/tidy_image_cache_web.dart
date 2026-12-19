import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'tidy_image_validation.dart';

class TidyImageCache {
  TidyImageCache(Future<String?> Function()? directory);

  static const _maxBytes = 5 * 1024 * 1024;
  static const _timeout = Duration(seconds: 10);
  final _flights = <Uri, Future<Uint8List?>>{};

  Future<Uint8List?> load(Uri uri, bool Function() isCurrent) {
    final existing = _flights[uri];
    if (existing != null) return existing;
    final result = _fetch(uri, isCurrent).whenComplete(() {
      _flights.remove(uri);
    });
    _flights[uri] = result;
    return result;
  }

  Future<Uint8List?> _fetch(Uri uri, bool Function() isCurrent) async {
    if (!isCurrent()) return null;
    try {
      final headers = web.Headers()..append('Accept', 'image/png, image/webp');
      final response = await web.window
          .fetch(
            uri.toString().toJS,
            web.RequestInit(
              method: 'GET',
              headers: headers,
              credentials: 'omit',
              redirect: 'error',
              signal: web.AbortSignal.timeout(_timeout.inMilliseconds),
            ),
          )
          .toDart;
      if (!isCurrent() || response.status != 200) return null;
      final rawMime = response.headers.get('content-type');
      final mime = rawMime?.split(';').first.trim().toLowerCase();
      if (mime != 'image/png' && mime != 'image/webp') return null;
      final declaredLength = int.tryParse(
        response.headers.get('content-length')?.trim() ?? '',
      );
      if (declaredLength != null &&
          (declaredLength <= 0 || declaredLength > _maxBytes)) {
        return null;
      }
      final bytes = (await response.arrayBuffer().toDart).toDart.asUint8List();
      if (!isCurrent() ||
          bytes.isEmpty ||
          bytes.length > _maxBytes ||
          !await validateTidyImage(bytes, mime: mime)) {
        return null;
      }
      return bytes;
    } catch (_) {
      // CORS 拒绝、超时、重定向拦截或解码失败都按图片不可用处理。
      return null;
    }
  }
}
