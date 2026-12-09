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

/// Names and numbers of the plain ABI, shared by the browser and Wasmer
/// loaders. The ABI itself is described in the package README and in
/// `rust/df_wasm_interop_abi.rs`.
library;

/// The exports every plain-ABI module must have.
enum PlainAbiExport {
  memory,
  df_alloc,
  df_free,
}

/// The parameter count of a callable function: `(ptr: i32, len: i32)`.
const kPlainAbiCallParamCount = 2;

/// A callable function's `i64` result is `(out_ptr << 32) | out_len`.
const kPlainAbiPointerShift = 32;

/// Masks the low 32 bits of the packed result (the length), and turns a
/// signed `i32` pointer into an unsigned one.
const kPlainAbiLow32Mask = 0xFFFFFFFF;

/// The message for a module that lacks one of [PlainAbiExport].
String missingPlainAbiExportMessage(PlainAbiExport export) =>
    'The module does not export "${export.name}", so it does not follow the '
    'df_wasm_interop plain ABI (memory, df_alloc, df_free and functions '
    '`name(ptr: i32, len: i32) -> i64`).';

/// The message for an export that is not a plain-ABI callable function.
String notCallableMessage(String function) =>
    'The module exports no function "$function" with the plain-ABI signature '
    '`(i32, i32) -> i64`';

/// The message for a module that needs imports.
String importsNotSupportedMessage(Iterable<String> imports) =>
    'The module needs imports, which plain-ABI modules must not have: '
    '${imports.join(', ')}. Build it with `cargo build --target '
    'wasm32-unknown-unknown --release` and without wasm-bindgen or WASI.';
