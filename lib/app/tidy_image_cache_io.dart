import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'tidy_image_validation.dart';

class TidyImageCache {
  TidyImageCache(this._directory);

  static const _maxBytes = 5 * 1024 * 1024;
  static const _budget = 32 * 1024 * 1024;
  static const _maxFiles = 128;
  static const _parallelism = 2;
  static const _maxPending = 32;
  static const _timeout = Duration(seconds: 10);
  static const _maxAge = Duration(days: 7);
  static final _cacheName = RegExp(r'^[a-f0-9]{64}\.img(\.part)?$');
  static Future<void> _diskTail = Future.value();
  static final _jobs = Queue<Future<void> Function()>();
  static int _running = 0;

  final Future<String?> Function()? _directory;
  final _flights = <Uri, Future<Uint8List?>>{};

  Future<Uint8List?> load(Uri uri, bool Function() isCurrent) {
    final existing = _flights[uri];
    if (existing != null) return existing;
    if (_jobs.length >= _maxPending) return Future.value();
    final result = Completer<Uint8List?>();
    _flights[uri] = result.future;
    _jobs.add(() async {
      try {
        result.complete(isCurrent() ? await _load(uri, isCurrent) : null);
      } catch (_) {
        result.complete(null);
      } finally {
        _flights.remove(uri);
      }
    });
    _pump();
    return result.future;
  }

  static void _pump() {
    while (_running < _parallelism && _jobs.isNotEmpty) {
      _running++;
      unawaited(
        _jobs.removeFirst()().whenComplete(() {
          _running--;
          _pump();
        }),
      );
    }
  }

  Future<Uint8List?> _load(Uri uri, bool Function() isCurrent) async {
    final directory = await _cacheDirectory();
    final key = sha256.convert(utf8.encode(uri.toString())).toString();
    final cached = directory == null
        ? null
        : await _withDisk(() async {
            final file = File.fromUri(directory.uri.resolve('$key.img'));
            if (await FileSystemEntity.type(file.path, followLinks: false) !=
                FileSystemEntityType.file) {
              return null;
            }
            final stat = await file.stat();
            if (stat.size <= 0 ||
                stat.size > _maxBytes ||
                DateTime.now().difference(stat.modified) > _maxAge)
              return null;
            return _collect(file.openRead());
          });
    if (cached != null && await validateTidyImage(cached)) return cached;

    if (!isCurrent()) return null;
    final download = await _download(uri);
    if (download == null ||
        !await validateTidyImage(download.$1, mime: download.$2))
      return null;
    if (directory != null) {
      await _withDisk(() => _commit(directory, key, download.$1));
    }
    // Cache IO is best-effort; verified bytes can still be displayed.
    return download.$1;
  }

  Future<Directory?> _cacheDirectory() async {
    try {
      final provider = _directory;
      final root = provider == null
          ? Directory.systemTemp.path
          : await provider().timeout(_timeout);
      if (root == null || root.isEmpty) return null;
      final path = '$root${Platform.pathSeparator}ljy_tidy_images_v1';
      final type = await FileSystemEntity.type(path, followLinks: false);
      if (type != FileSystemEntityType.notFound &&
          type != FileSystemEntityType.directory) {
        return null;
      }
      return await Directory(path).create(recursive: true);
    } on Exception {
      return null;
    }
  }

  static Future<T?> _withDisk<T>(Future<T> Function() action) {
    final work = _diskTail.then<T?>((_) async {
      try {
        return await action();
      } on Exception {
        return null;
      }
    });
    _diskTail = work.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return work;
  }

  static Future<void> _commit(
    Directory directory,
    String key,
    Uint8List bytes,
  ) async {
    final name = '$key.img';
    final target = File.fromUri(directory.uri.resolve(name));
    final targetType = await FileSystemEntity.type(
      target.path,
      followLinks: false,
    );
    if (targetType != FileSystemEntityType.notFound &&
        targetType != FileSystemEntityType.file)
      return;

    var total = 0;
    final entries = <(File, FileStat)>[];
    await for (final entry in directory.list(followLinks: false)) {
      if (entry is! File || !_cacheName.hasMatch(entry.uri.pathSegments.last))
        continue;
      if (entry.path.endsWith('.part')) {
        await entry.delete();
        continue;
      }
      final stat = await entry.stat();
      entries.add((entry, stat));
      total += stat.size;
    }
    // Count the old destination too until rename has completed.
    entries.sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
    var count = entries.length;
    for (final (file, stat) in entries) {
      if (total + bytes.length <= _budget && count < _maxFiles) break;
      if (file.path == target.path) continue;
      await file.delete();
      total -= stat.size;
      count--;
    }
    if (total + bytes.length > _budget || count >= _maxFiles) return;
    final partial = File.fromUri(directory.uri.resolve('$name.part'));
    if (await FileSystemEntity.type(partial.path, followLinks: false) !=
        FileSystemEntityType.notFound)
      return;
    try {
      await partial.writeAsBytes(bytes, flush: true);
      await partial.rename(target.path);
    } finally {
      if (await partial.exists()) await partial.delete();
    }
  }

  static Future<(Uint8List, String)?> _download(Uri uri) async {
    final client = HttpClient()
      ..connectionTimeout = _timeout
      ..autoUncompress = false;
    Future<(Uint8List, String)?> fetch() async {
      final request = await client.getUrl(uri);
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptHeader, 'image/png, image/webp');
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      final response = await request.close();
      final mime = response.headers.contentType?.mimeType.toLowerCase();
      final encoding = response.headers.value(
        HttpHeaders.contentEncodingHeader,
      );
      if (response.statusCode != HttpStatus.ok ||
          response.contentLength > _maxBytes ||
          response.contentLength == 0 ||
          (mime != 'image/png' && mime != 'image/webp') ||
          (encoding != null && encoding.toLowerCase() != 'identity'))
        return null;
      final bytes = await _collect(response);
      return (bytes, mime!);
    }

    try {
      return await fetch().timeout(_timeout);
    } on Exception {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Future<Uint8List> _collect(Stream<List<int>> stream) async {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in stream) {
      if (bytes.length + chunk.length > _maxBytes)
        throw const FormatException();
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }

}
