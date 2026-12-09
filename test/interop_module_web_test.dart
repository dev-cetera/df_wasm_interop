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

// Needs the fixture built first: `sh tool/build_web_fixture.sh`.
// Runs with `dart test -p chrome` and uses `interop_module_web_test.html`,
// which loads `web/loader.js`.

@TestOn('browser')
library;

import 'dart:convert';

import 'package:df_wasm_interop/df_wasm_interop.dart';
import 'package:test/test.dart';

void main() {
  group('InteropModule on the web', () {
    late InteropModule module;

    setUpAll(() async {
      expect(isLoaderScriptPresent(), isTrue);
      module = await InteropModule.load(jsPath: 'fixtures/echo/pkg/echo.js');
    });

    test('round-trips plain strings', () {
      expect(module.invoke('echo', 'héllo 🌍'), 'héllo 🌍');
      expect(module.invoke('upper', 'abc'), 'ABC');
    });

    test('round-trips JSON', () {
      final out = module.invoke('sum', jsonEncode({'a': 2, 'b': 40}));
      expect(jsonDecode(out), {'sum': 42});
    });

    test('a missing function throws ArgumentError', () {
      expect(() => module.invoke('missing', ''), throwsArgumentError);
    });

    test('a non-string result throws StateError', () {
      expect(() => module.invoke('not_a_string', ''), throwsStateError);
    });

    test('the old WasmModule API still loads the same module', () async {
      final legacy = await WasmModule.initialize(
        jsPath: 'fixtures/echo/pkg/echo.js',
      );
      expect(legacy.instance, isNotNull);
    });

    test('invoke after dispose throws StateError', () async {
      final other = await InteropModule.load(
        jsPath: 'fixtures/echo/pkg/echo.js',
      );
      other.dispose();
      expect(() => other.invoke('echo', ''), throwsStateError);
    });
  });
}
