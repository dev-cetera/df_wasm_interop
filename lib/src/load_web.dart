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

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'interop_module.dart';
import 'wasm_module_web.dart';

/// Web implementation: loads a wasm-bindgen module through [WasmModule].
Future<InteropModule> loadInteropModule({required String jsPath}) async {
  final module = await WasmModule.initialize(jsPath: jsPath);
  return _WasmBindgenModule(module.instance);
}

final class _WasmBindgenModule implements InteropModule {
  _WasmBindgenModule(this._instance);

  final JSObject _instance;
  final _functions = <String, JSFunction>{};
  var _disposed = false;

  @override
  String invoke(String function, String input) {
    if (_disposed) {
      throw StateError('InteropModule was disposed.');
    }
    final fn = _functions[function] ??= _lookUp(function);
    final result = fn.callAsFunction(_instance, input.toJS);
    if (result == null || !result.isA<JSString>()) {
      throw StateError(
        'Function "$function" did not return a string. Exported functions '
        'must have the signature `fn(input: &str) -> String`.',
      );
    }
    return (result as JSString).toDart;
  }

  JSFunction _lookUp(String function) {
    final value = _instance.getProperty<JSAny?>(function.toJS);
    if (value == null || !value.isA<JSFunction>()) {
      throw ArgumentError.value(
        function,
        'function',
        'The module exports no function with this name',
      );
    }
    return value as JSFunction;
  }

  @override
  void dispose() {
    _disposed = true;
    _functions.clear();
  }
}
