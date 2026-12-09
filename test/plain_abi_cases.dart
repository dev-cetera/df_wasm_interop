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

/// Plain-ABI tests shared by the Wasmer (VM) and browser test files. Each
/// runs them against `test/fixtures/plain_echo/plain_echo.wasm` (built by
/// `sh tool/build_plain_fixture.sh`).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:df_wasm_interop/df_wasm_interop.dart';
import 'package:test/test.dart';

/// The fixture, relative to the package root (VM) or the test page (web).
const kPlainFixturePath = 'fixtures/plain_echo/plain_echo.wasm';

const _kOneMebibyte = 1024 * 1024;
const _kLargeInputMebibytes = 8;
const _kRepeatedCalls = 500;

/// The 8-byte header of an empty WebAssembly module (magic and version 1).
const _kEmptyModule = [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00];

/// A module that imports the function `env.f` and exports nothing.
const _kModuleWithImport = [
  ..._kEmptyModule,
  // Type section: one type, `() -> ()`.
  0x01, 0x04, 0x01, 0x60, 0x00, 0x00,
  // Import section: `env.f`, a function of type 0.
  0x02, 0x09, 0x01, 0x03, 0x65, 0x6e, 0x76, 0x01, 0x66, 0x00, 0x00,
];

/// Defines the shared tests. [loadFixture] returns the fixture's bytes, and
/// [load] loads bytes through `InteropModule.loadWasm`. [runtimeLabel] is
/// added to the group name, e.g. `', Wasmer'`.
void definePlainAbiTests({
  String runtimeLabel = '',
  required Future<Uint8List> Function() loadFixture,
  required Future<InteropModule> Function(Uint8List bytes) load,
  Object? skip,
}) {
  group('InteropModule.loadWasm (plain ABI$runtimeLabel)', skip: skip, () {
    InteropModule? shared;
    Future<InteropModule> module() async =>
        shared ??= await load(await loadFixture());

    tearDownAll(() => shared?.dispose());

    test('round-trips plain strings', () async {
      final m = await module();
      expect(m.invoke('echo', 'hello'), 'hello');
      expect(m.invoke('upper', 'abc'), 'ABC');
      expect(m.invoke('echo', ''), '');
    });

    test('round-trips unicode', () async {
      final m = await module();
      const text = 'héllo 🌍 مرحبا 日本語 ß';
      expect(m.invoke('echo', text), text);
      expect(m.invoke('upper', 'straße é'), 'STRASSE É');
    });

    test('round-trips JSON', () async {
      final m = await module();
      final out = m.invoke('sum', jsonEncode({'a': 2, 'b': 40}));
      expect(jsonDecode(out), {'sum': 42});
    });

    test('handles large inputs while memory grows', () async {
      final m = await module();
      for (
        var mebibytes = 1;
        mebibytes <= _kLargeInputMebibytes;
        mebibytes *= 2
      ) {
        final input = 'x' * (mebibytes * _kOneMebibyte);
        final output = m.invoke('echo', input);
        expect(output.length, input.length);
        expect(output, input);
      }
    });

    test('frees what it allocates over many calls', () async {
      final m = await module();
      final input = 'y' * _kOneMebibyte;
      for (var i = 0; i < _kRepeatedCalls; i++) {
        expect(m.invoke('echo', input).length, input.length);
      }
    });

    test('an unknown function throws ArgumentError', () async {
      final m = await module();
      expect(() => m.invoke('missing', ''), throwsArgumentError);
    });

    test(
      'exports that are not callable functions throw ArgumentError',
      () async {
        final m = await module();
        expect(() => m.invoke('memory', ''), throwsArgumentError);
        expect(() => m.invoke('wrong_signature', ''), throwsArgumentError);
        expect(() => m.invoke('df_alloc', ''), throwsArgumentError);
      },
    );

    test('a trap (Rust panic) throws StateError', () async {
      final m = await load(await loadFixture());
      expect(
        () => m.invoke('panics', ''),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('"panics" trapped'),
          ),
        ),
      );
      m.dispose();
    });

    test('invalid UTF-8 output throws StateError', () async {
      final m = await module();
      expect(() => m.invoke('bad_utf8', ''), throwsStateError);
      expect(m.invoke('echo', 'still works'), 'still works');
    });

    test('invoke after dispose throws StateError', () async {
      final m = await load(await loadFixture());
      expect(m.invoke('echo', 'x'), 'x');
      m.dispose();
      m.dispose();
      expect(() => m.invoke('echo', 'x'), throwsStateError);
    });

    test('a module with imports is rejected, naming them', () {
      expect(
        load(Uint8List.fromList(_kModuleWithImport)),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('env.f'),
          ),
        ),
      );
    });

    test('a module without the plain-ABI exports is rejected', () {
      expect(
        load(Uint8List.fromList(_kEmptyModule)),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('"memory"'),
          ),
        ),
      );
    });

    test('bytes that are not WebAssembly are rejected', () {
      expect(
        load(Uint8List.fromList(utf8.encode('not wasm'))),
        throwsA(anything),
      );
    });
  });
}
