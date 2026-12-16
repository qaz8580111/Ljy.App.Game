import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

void main() {
  test('游戏依赖遵循三层边界，跨包只使用公开入口', () {
    final packages = Directory('packages')
        .listSync()
        .whereType<Directory>()
        .where(
          (directory) => File('${directory.path}/pubspec.yaml').existsSync(),
        );
    final roots = <String, Directory>{'ljy_app_game': Directory('.')};
    for (final root in packages) {
      final spec = loadYaml(
        File('${root.path}/pubspec.yaml').readAsStringSync(),
      ) as YamlMap;
      roots[spec['name'] as String] = root;
    }
    final violations = <String>[];
    for (final MapEntry(key: owner, value: root) in roots.entries) {
      bool allows(String name) =>
          name == owner ||
          switch (owner) {
            'ljy_app_game' => true,
            'game_core' || 'game_ui' => name == 'flutter',
            _ => name == 'flutter' || name == 'game_core' || name == 'game_ui',
          };
      final spec = loadYaml(
        File('${root.path}/pubspec.yaml').readAsStringSync(),
      ) as YamlMap;
      for (final name
          in (spec['dependencies'] as YamlMap?)?.keys.whereType<String>() ??
              const <String>[]) {
        if (!allows(name)) violations.add('$owner: 非法依赖 $name');
      }
      final lib = Directory('${root.path}/lib').absolute;
      for (final file
          in lib
              .listSync(recursive: true)
              .whereType<File>()
              .where((file) => file.path.endsWith('.dart'))) {
        final parsed = parseString(
          content: file.readAsStringSync(),
          path: file.path,
        ).unit;
        for (final directive
            in parsed.directives.whereType<UriBasedDirective>()) {
          final uris = [
            directive.uri,
            if (directive is NamespaceDirective)
              ...directive.configurations.map(
                (configuration) => configuration.uri,
              ),
          ];
          for (final literal in uris) {
            final value = literal.stringValue;
            if (value == null) continue;
            final uri = Uri.parse(value);
            if (uri.scheme == 'package') {
              final segments = uri.pathSegments;
              final target = segments.first;
              if (!allows(target) ||
                  (owner != target &&
                      roots.containsKey(target) &&
                      segments.skip(1).join('/') != '$target.dart')) {
                violations.add('${file.path}: $value');
              }
            } else if (uri.scheme != 'dart' &&
                !file.uri
                    .resolveUri(uri)
                    .normalizePath()
                    .toString()
                    .startsWith(lib.uri.toString())) {
              violations.add('${file.path}: 跨出当前 lib 目录：$value');
            }
          }
        }
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });
}
