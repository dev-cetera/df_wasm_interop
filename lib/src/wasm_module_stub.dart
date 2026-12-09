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

/// Non-web stand-in for the web-only [WasmModule].
///
/// It exists so the library compiles on the Dart VM and Flutter native
/// targets. Use [InteropModule] for code that runs on every platform.
library;

import 'interop_module.dart';

/// The web-only wasm-bindgen module wrapper. Not available on this platform:
/// [initialize] throws an [UnsupportedError].
class WasmModule {
  /// The raw JavaScript module object. Never set on this platform.
  final Object instance;

  /// Throws an [UnsupportedError]: wasm-bindgen modules load only on the web.
  static Future<WasmModule> initialize({required String jsPath}) {
    throw UnsupportedError(
      'WasmModule.initialize only works on the web. Use InteropModule with '
      'your own native implementation on this platform.',
    );
  }

  const WasmModule._({required this.instance});
}

/// Always `false`: the `loader.js` script exists only on the web.
bool isLoaderScriptPresent() => false;
