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

/// Web implementation of [InteropModule.loadWasm]: runs a plain-ABI module
/// through the browser's WebAssembly JS API, with no wasm-bindgen glue.
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'interop_module.dart';
import 'plain_abi.dart';
import 'wasm_runtime.dart';

// ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░

@JS('WebAssembly.compile')
external JSPromise<JSObject> _compile(JSUint8Array bytes);

/// Given a compiled module, resolves to its instance.
@JS('WebAssembly.instantiate')
external JSPromise<_Instance> _instantiate(JSObject module, JSObject imports);

@JS('WebAssembly.Module.imports')
external JSArray<_ImportDescriptor> _moduleImports(JSObject module);

/// JavaScript's `String(value)`, used to read an `i64` result (a BigInt).
@JS('String')
external JSString _jsString(JSAny value);

extension type _ImportDescriptor._(JSObject _) implements JSObject {
  external String get module;
  external String get name;
}

extension type _Instance._(JSObject _) implements JSObject {
  external JSObject get exports;
}

extension type _Memory._(JSObject _) implements JSObject {
  external _ArrayBuffer get buffer;
}

extension type _ArrayBuffer._(JSArrayBuffer _) implements JSArrayBuffer {
  external int get byteLength;
}

@JS('Uint8Array')
extension type _Uint8Array._(JSUint8Array _) implements JSUint8Array {
  external factory _Uint8Array(_ArrayBuffer buffer, int byteOffset, int length);

  external int get length;

  external void set(JSUint8Array source, int offset);
}

@JS('TextEncoder')
extension type _TextEncoder._(JSObject _) implements JSObject {
  external factory _TextEncoder();

  external _Uint8Array encode(JSString input);
}

@JS('TextDecoder')
extension type _TextDecoder._(JSObject _) implements JSObject {
  external factory _TextDecoder(JSString label, _TextDecoderOptions options);

  external JSString decode(JSUint8Array input);
}

extension type _TextDecoderOptions._(JSObject _) implements JSObject {
  external factory _TextDecoderOptions({bool fatal});
}

@JS('Function')
extension type _FunctionConstructor._(JSFunction _) implements JSFunction {
  external factory _FunctionConstructor(
    JSString fnParameter,
    JSString firstParameter,
    JSString secondParameter,
    JSString body,
  );
}

const _kUtf8Label = 'utf-8';
const _kLengthProperty = 'length';
const _kTrapProperty = 'df_wasm_interop_trap';

/// Calls `fn(first, second)` in JavaScript and returns a trap as
/// `{ df_wasm_interop_trap: message }` instead of throwing.
///
/// A WebAssembly trap is not an exception inside WebAssembly, so a Dart
/// program compiled with dart2wasm cannot catch it: it would unwind through
/// and stop the Dart program. Only JavaScript can catch it, so calls go
/// through this small JavaScript function.
///
/// `null` where a Content Security Policy forbids creating functions from
/// strings (`'unsafe-eval'`). Calls are then direct: traps still become
/// [StateError]s with dart2js, but stop the program with dart2wasm.
final JSFunction? _trapGuard = () {
  try {
    return _FunctionConstructor(
      'fn'.toJS,
      'first'.toJS,
      'second'.toJS,
      'try { return fn(first, second); } '
              'catch (e) { return { $_kTrapProperty: String(e) }; }'
          .toJS,
    );
  } catch (_) {
    return null;
  }
}();

// ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░

/// Web implementation: compiles and instantiates [bytes] in the browser.
/// [runtime] and [wasmerLibraryPath] are ignored here.
Future<InteropModule> loadPlainWasmModule(
  Uint8List bytes, {
  required WasmRuntime runtime,
  String? wasmerLibraryPath,
}) async {
  final module = await _compile(bytes.toJS).toDart;
  final imports = _moduleImports(module).toDart;
  if (imports.isNotEmpty) {
    throw ArgumentError(
      importsNotSupportedMessage([
        for (final import in imports) '${import.module}.${import.name}',
      ]),
    );
  }
  final instance = await _instantiate(module, JSObject()).toDart;
  final exports = instance.exports;

  JSFunction abiFunction(PlainAbiExport export) {
    final value = exports.getProperty<JSAny?>(export.name.toJS);
    if (value == null || !value.isA<JSFunction>()) {
      throw ArgumentError(missingPlainAbiExportMessage(export));
    }
    return value as JSFunction;
  }

  final memory = exports.getProperty<JSAny?>(PlainAbiExport.memory.name.toJS);
  if (memory == null || !memory.isA<JSObject>()) {
    throw ArgumentError(missingPlainAbiExportMessage(PlainAbiExport.memory));
  }
  return _BrowserWasmModule(
    exports: exports,
    memory: memory as _Memory,
    alloc: abiFunction(PlainAbiExport.df_alloc),
    free: abiFunction(PlainAbiExport.df_free),
  );
}

final class _BrowserWasmModule implements InteropModule {
  _BrowserWasmModule({
    required JSObject exports,
    required _Memory memory,
    required JSFunction alloc,
    required JSFunction free,
  }) : _exports = exports,
       _memory = memory,
       _alloc = alloc,
       _free = free;

  final JSObject _exports;
  final _Memory _memory;
  final JSFunction _alloc;
  final JSFunction _free;
  final _encoder = _TextEncoder();
  final _decoder = _TextDecoder(
    _kUtf8Label.toJS,
    _TextDecoderOptions(fatal: true),
  );
  final _functions = <String, JSFunction>{};
  var _disposed = false;

  static final _low32Mask = BigInt.from(kPlainAbiLow32Mask);
  static const _i64Bits = 64;

  @override
  String invoke(String function, String input) {
    if (_disposed) {
      throw StateError('InteropModule was disposed.');
    }
    final fn = _functions[function] ??= _lookUp(function);
    final inputBytes = _encoder.encode(input.toJS);
    final inputLength = inputBytes.length;
    final inputPointer =
        (_call(PlainAbiExport.df_alloc.name, _alloc, inputLength) as JSNumber)
            .toDartInt &
        kPlainAbiLow32Mask;
    _memoryView(inputPointer, inputLength).set(inputBytes, 0);

    // On a trap the module's state is undefined, so the input is not freed.
    final result = _call(function, fn, inputPointer, inputLength);
    _call(PlainAbiExport.df_free.name, _free, inputPointer, inputLength);
    if (result == null || !result.isA<JSBigInt>()) {
      throw StateError(
        'Function "$function" did not return an i64. Callable functions '
        'must have the plain-ABI signature `(i32, i32) -> i64`.',
      );
    }
    final packed = BigInt.parse(_jsString(result).toDart).toUnsigned(_i64Bits);
    final outputPointer = (packed >> kPlainAbiPointerShift).toInt();
    final outputLength = (packed & _low32Mask).toInt();

    // Read only after the call: memory may have grown and replaced its buffer.
    final JSString output;
    try {
      output = _decoder.decode(_memoryView(outputPointer, outputLength));
    } catch (e) {
      throw StateError('Function "$function" did not return valid UTF-8: $e');
    } finally {
      _call(PlainAbiExport.df_free.name, _free, outputPointer, outputLength);
    }
    return output.toDart;
  }

  JSFunction _lookUp(String function) {
    final value = _exports.getProperty<JSAny?>(function.toJS);
    if (value == null ||
        !value.isA<JSFunction>() ||
        (value as JSFunction)
                .getProperty<JSNumber>(_kLengthProperty.toJS)
                .toDartInt !=
            kPlainAbiCallParamCount) {
      throw ArgumentError.value(
        function,
        'function',
        notCallableMessage(function),
      );
    }
    return value;
  }

  /// A view of `length` bytes at `pointer`, made fresh for each use because
  /// a growing memory replaces its buffer.
  _Uint8Array _memoryView(int pointer, int length) {
    final buffer = _memory.buffer;
    if (pointer + length > buffer.byteLength) {
      throw StateError(
        'The module gave a range ($pointer + $length) outside its memory '
        '(${buffer.byteLength} bytes).',
      );
    }
    return _Uint8Array(buffer, pointer, length);
  }

  /// Calls [fn] with one or two `i32` arguments, turning a trap (a
  /// `WebAssembly.RuntimeError`) into a [StateError].
  JSAny? _call(String name, JSFunction fn, int first, [int? second]) {
    final guard = _trapGuard;
    if (guard == null) {
      try {
        return fn.callAsFunction(null, first.toJS, second?.toJS);
      } catch (e) {
        throw StateError('Function "$name" trapped: $e');
      }
    }
    final result = guard.callAsFunction(null, fn, first.toJS, second?.toJS);
    if (result != null && result.isA<JSObject>()) {
      final trap = (result as JSObject).getProperty<JSAny?>(
        _kTrapProperty.toJS,
      );
      if (trap != null) {
        throw StateError(
          'Function "$name" trapped: ${(trap as JSString).toDart}',
        );
      }
    }
    return result;
  }

  @override
  void dispose() {
    _disposed = true;
    _functions.clear();
  }
}
