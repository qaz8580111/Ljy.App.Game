import 'dart:typed_data';

class TidyImageCache {
  TidyImageCache(Future<String?> Function()? directory);

  // Browser transports may follow a redirect before Dart sees the response.
  Future<Uint8List?> load(Uri uri, bool Function() isCurrent) async => null;
}
