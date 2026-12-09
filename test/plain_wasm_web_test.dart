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

// Runs the plain-ABI tests through the browser's WebAssembly JS API:
// `dart test -p chrome` (add `--compiler dart2wasm` for WasmGC). Uses the
// committed fixture; rebuild it with `sh tool/build_plain_fixture.sh`.

@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:typed_data';

import 'package:df_wasm_interop/df_wasm_interop.dart';
import 'package:test/test.dart';

import 'plain_abi_cases.dart';

@JS('fetch')
external JSPromise<_Response> _fetch(JSString url);

extension type _Response._(JSObject _) implements JSObject {
  external bool get ok;
  external int get status;
  external JSPromise<JSArrayBuffer> arrayBuffer();
}

Future<Uint8List> _loadFixture() async {
  final response = await _fetch(kPlainFixturePath.toJS).toDart;
  if (!response.ok) {
    throw StateError(
      'Could not fetch $kPlainFixturePath (HTTP ${response.status}).',
    );
  }
  final buffer = await response.arrayBuffer().toDart;
  return buffer.toDart.asUint8List();
}

void main() {
  definePlainAbiTests(
    loadFixture: _loadFixture,
    load: (bytes) => InteropModule.loadWasm(bytes),
  );
}
