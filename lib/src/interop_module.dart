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

import 'dart:typed_data';

import 'load_stub.dart' if (dart.library.js_interop) 'load_web.dart' as impl;
import 'load_wasm_stub.dart'
    if (dart.library.js_interop) 'load_wasm_web.dart'
    if (dart.library.ffi) 'load_wasm_native.dart'
    as plain;
import 'wasm_runtime.dart';

/// A loaded module whose functions take one string and return one string.
///
/// The format of the strings (plain text, JSON, ...) is up to the caller and
/// the module.
///
/// There are two built-in ways to get one:
///
/// - [InteropModule.loadWasm] runs a plain-ABI `.wasm` file (no wasm-bindgen)
///   everywhere: in the browser through the WebAssembly JS API, and on
///   macOS, iOS, Android, Linux and Windows through a bundled interpreter
///   (or Wasmer, on request).
/// - [InteropModule.load] runs a wasm-bindgen module, on the web only.
///
/// You can also implement this interface yourself (for example over
/// `dart:ffi` or a child process) and pick it with a conditional import, so
/// the rest of your app uses one API everywhere.
abstract interface class InteropModule {
  /// Calls the exported [function] with [input] and returns its result.
  ///
  /// Throws an [ArgumentError] if the module has no function named
  /// [function], and a [StateError] if the module was disposed, the function
  /// failed (a trap) or did not return a string.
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

  /// Loads a plain-ABI WebAssembly module from its [bytes].
  ///
  /// The module must have no imports and must export `memory`,
  /// `df_alloc(len: i32) -> i32`, `df_free(ptr: i32, len: i32)` and, for each
  /// callable function, `name(ptr: i32, len: i32) -> i64` (see the README;
  /// `rust/df_wasm_interop_abi.rs` writes them for a Rust crate).
  ///
  /// - Web: runs in the browser's own WebAssembly engine. [runtime] and
  ///   [wasmerLibraryPath] are ignored.
  /// - macOS, iOS, Android, Linux, Windows: by default runs in the wasmi
  ///   interpreter bundled with this package, with nothing to install. Throws
  ///   a [StateError] naming the missing file if this build has no bundled
  ///   runtime for the platform.
  /// - Desktop, opt-in: [WasmRuntime.wasmer] or a [wasmerLibraryPath] runs it
  ///   in Wasmer, which compiles to machine code and is faster for heavy
  ///   work. The library is [wasmerLibraryPath] if given; otherwise
  ///   `libwasmer` (`wasmer.dll` on Windows) in `$WASMER_DIR/lib`, then in
  ///   `~/.wasmer/lib`, then wherever the operating system finds it. Throws a
  ///   [StateError] if none loads.
  ///
  /// Throws an [ArgumentError] if the module does not compile, needs
  /// imports, or lacks a plain-ABI export. [invoke] then throws an
  /// [ArgumentError] for a missing function or one with another signature,
  /// and a [StateError] if the module was disposed, the function trapped
  /// (for example a panic or `unreachable`) or returned invalid UTF-8.
  static Future<InteropModule> loadWasm(
    Uint8List bytes, {
    WasmRuntime runtime = WasmRuntime.bundled,
    String? wasmerLibraryPath,
  }) {
    return plain.loadPlainWasmModule(
      bytes,
      runtime: runtime,
      wasmerLibraryPath: wasmerLibraryPath,
    );
  }
}
