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

import 'load_stub.dart' if (dart.library.js_interop) 'load_web.dart' as impl;

/// A loaded module whose functions take one string and return one string.
///
/// The format of the strings (plain text, JSON, ...) is up to the caller and
/// the module.
///
/// On the web, [InteropModule.load] returns an implementation backed by a
/// wasm-bindgen module. On other platforms there is no built-in
/// implementation: implement this interface yourself (for example over
/// `dart:ffi` or a child process) and pick it with a conditional import, so
/// the rest of your app uses one API everywhere.
abstract interface class InteropModule {
  /// Calls the exported [function] with [input] and returns its result.
  ///
  /// Throws an [ArgumentError] if the module has no function named
  /// [function], and a [StateError] if the module was disposed or the
  /// function did not return a string.
  String invoke(String function, String input);

  /// Releases the module. [invoke] must not be called afterwards.
  void dispose();

  /// Loads the wasm-bindgen module whose generated JavaScript glue file is at
  /// [jsPath] (relative to the page, e.g. `'assets/my_module/my_module.js'`).
  ///
  /// Each function the module exports must have the Rust signature
  /// `#[wasm_bindgen] pub fn name(input: &str) -> String`.
  ///
  /// Requires the `loader.js` script from this package in the page, as for
  /// [WasmModule.initialize].
  ///
  /// Throws an [UnsupportedError] on platforms other than the web.
  static Future<InteropModule> load({required String jsPath}) {
    return impl.loadInteropModule(jsPath: jsPath);
  }
}
