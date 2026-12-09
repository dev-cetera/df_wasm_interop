//.title
// ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓
//
// Copyright © dev-cetera.com & contributors.
//
// The use of this source code is governed by an MIT-style license described in
// the LICENSE file located in this project's root directory.
//
// See: https://opensource.org/license/mit
//
// ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓
//.title~

@TestOn('vm')
library;

import 'dart:convert';

import 'package:df_wasm_interop/df_wasm_interop.dart';
import 'package:test/test.dart';

/// A user-written implementation, as an app would write for native.
final class FakeModule implements InteropModule {
  final _functions = <String, String Function(String)>{
    'upper': (s) => s.toUpperCase(),
    'sum': (s) {
      final m = jsonDecode(s) as Map<String, dynamic>;
      return jsonEncode({'sum': (m['a'] as int) + (m['b'] as int)});
    },
  };
  var _disposed = false;

  @override
  String invoke(String function, String input) {
    if (_disposed) throw StateError('disposed');
    final fn = _functions[function];
    if (fn == null) throw ArgumentError.value(function, 'function');
    return fn(input);
  }

  @override
  void dispose() => _disposed = true;
}

void main() {
  group('InteropModule on the VM', () {
    test('a custom implementation round-trips strings and JSON', () {
      final InteropModule module = FakeModule();
      expect(module.invoke('upper', 'héllo'), 'HÉLLO');
      expect(
        jsonDecode(module.invoke('sum', jsonEncode({'a': 2, 'b': 40}))),
        {'sum': 42},
      );
      expect(() => module.invoke('missing', ''), throwsArgumentError);
      module.dispose();
      expect(() => module.invoke('upper', 'x'), throwsStateError);
    });

    test('InteropModule.load throws UnsupportedError', () {
      expect(
        () => InteropModule.load(jsPath: 'x.js'),
        throwsA(
          isA<UnsupportedError>().having(
            (e) => e.message,
            'message',
            contains('implement InteropModule yourself'),
          ),
        ),
      );
    });

    test('the web-only WasmModule API is a clear stub', () {
      expect(isLoaderScriptPresent(), isFalse);
      expect(
        () => WasmModule.initialize(jsPath: 'x.js'),
        throwsUnsupportedError,
      );
    });
  });
}
