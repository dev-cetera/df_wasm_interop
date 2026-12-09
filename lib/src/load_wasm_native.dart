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

/// Native implementation of [InteropModule.loadWasm]: runs a plain-ABI
/// module through the standard wasm-c-api and `dart:ffi`, in the bundled
/// wasmi runtime or, on request, in Wasmer (`libwasmer`).
library;

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'interop_module.dart';
import 'plain_abi.dart';
import 'prebuilt_layout.dart';
import 'wasm_c_api_bindings.dart';
import 'wasm_runtime.dart';

// ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░

const _kWasmerDirEnv = 'WASMER_DIR';
const _kHomeEnv = 'HOME';
const _kWasmerHomeFolder = '.wasmer';
const _kLibFolder = 'lib';
const _kInstallHint =
    'Install Wasmer (https://docs.wasmer.io/install, for example '
    '`curl https://get.wasmer.io -sSfL | sh`), then set WASMER_DIR or pass '
    'wasmerLibraryPath to InteropModule.loadWasm.';

/// Native implementation: loads [bytes] into the bundled runtime, or into
/// Wasmer if [runtime] is [WasmRuntime.wasmer] or [wasmerLibraryPath] is set.
Future<InteropModule> loadPlainWasmModule(
  Uint8List bytes, {
  required WasmRuntime runtime,
  String? wasmerLibraryPath,
}) async {
  final useWasmer = wasmerLibraryPath != null || runtime == WasmRuntime.wasmer;
  final bindings = useWasmer
      ? _wasmerBindings(wasmerLibraryPath)
      : _bundledBindings();
  return _WasmCApiModule.instantiate(bindings, bytes);
}

/// The bundled runtime's bindings once they have resolved.
WasmCApiBindings? _bundled;

WasmCApiBindings _bundledBindings() {
  final cached = _bundled;
  if (cached != null) {
    return cached;
  }
  final bindings = WasmCApiBindings.bundled();
  // `@Native` externals resolve on first call: try one now, so a missing
  // asset gives a clear error here rather than in the middle of loading.
  try {
    bindings.engineDelete(bindings.engineNew());
  } on ArgumentError catch (e) {
    final reason = '${e.message}'.trim();
    throw StateError(
      'The bundled WebAssembly runtime is not available in this build: '
      '${_expectedPrebuilt()} was not bundled ($reason). Build again with '
      'df_wasm_interop as a dependency so its build hook runs, or pass '
      'runtime: WasmRuntime.wasmer (or wasmerLibraryPath) to use Wasmer '
      'instead.',
    );
  }
  return _bundled = bindings;
}

/// The prebuilt this platform needs, for the error message.
String _expectedPrebuilt() {
  final abi = Abi.current();
  final (os, architecture) = switch (abi) {
    Abi.androidArm => ('android', 'arm'),
    Abi.androidArm64 => ('android', 'arm64'),
    Abi.androidX64 => ('android', 'x64'),
    Abi.iosArm64 => ('ios', 'arm64'),
    Abi.iosX64 => ('ios', 'x64'),
    Abi.linuxArm64 => ('linux', 'arm64'),
    Abi.linuxX64 => ('linux', 'x64'),
    Abi.macosArm64 => ('macos', 'arm64'),
    Abi.macosX64 => ('macos', 'x64'),
    Abi.windowsArm64 => ('windows', 'arm64'),
    Abi.windowsX64 => ('windows', 'x64'),
    _ => ('', ''),
  };
  if (os.isEmpty) {
    return 'a library for $abi (no prebuilt exists for this platform)';
  }
  final path = bundledRuntimePath(os, architecture);
  return os == 'ios'
      ? '$path (or ${bundledRuntimePath(os, architecture, simulator: true)})'
      : path;
}

/// Wasmer bindings per library path, so each library is opened and looked up once.
final _bindingsCache = <String, WasmCApiBindings>{};

WasmCApiBindings _wasmerBindings(String? wasmerLibraryPath) {
  final candidates = _libraryCandidates(wasmerLibraryPath);
  final failures = <String>[];
  for (final candidate in candidates) {
    final cached = _bindingsCache[candidate];
    if (cached != null) {
      return cached;
    }
    final DynamicLibrary library;
    try {
      library = DynamicLibrary.open(candidate);
    } on ArgumentError catch (e) {
      failures.add('$candidate (${e.message})');
      continue;
    }
    return _bindingsCache[candidate] = WasmCApiBindings.fromLibrary(library);
  }
  throw StateError(
    'Could not load the Wasmer library (libwasmer). Tried:\n'
    '  ${failures.join('\n  ')}\n$_kInstallHint',
  );
}

/// Where to look for libwasmer, in order: the given path; then
/// `$WASMER_DIR/lib`; then `~/.wasmer/lib` (the installer's default); then
/// the bare file name, for the operating system's own search.
List<String> _libraryCandidates(String? wasmerLibraryPath) {
  if (wasmerLibraryPath != null) {
    return [wasmerLibraryPath];
  }
  final fileName = _libraryFileName();
  final separator = Platform.pathSeparator;
  final environment = Platform.environment;
  final wasmerDir = environment[_kWasmerDirEnv];
  final home = environment[_kHomeEnv];
  return [
    if (wasmerDir != null && wasmerDir.isNotEmpty)
      [wasmerDir, _kLibFolder, fileName].join(separator),
    if (home != null && home.isNotEmpty)
      [home, _kWasmerHomeFolder, _kLibFolder, fileName].join(separator),
    fileName,
  ];
}

String _libraryFileName() {
  if (Platform.isMacOS) {
    return 'libwasmer.dylib';
  }
  if (Platform.isWindows) {
    return 'wasmer.dll';
  }
  return 'libwasmer.so';
}

// ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░

/// Copies the bytes of a `wasm_name_t` (not NUL-terminated) into a string.
String _readName(Pointer<WasmByteVec> name) {
  final vec = name.ref;
  return utf8.decode(vec.data.asTypedList(vec.size));
}

/// One instance of a plain-ABI module in its own engine and store, run by any
/// wasm-c-api library (see [WasmCApiBindings]).
final class _WasmCApiModule implements InteropModule {
  _WasmCApiModule._({
    required WasmCApiBindings bindings,
    required Pointer<WasmEngine> engine,
    required Pointer<WasmStore> store,
    required Pointer<WasmModule> module,
    required Pointer<WasmInstance> instance,
    required Pointer<WasmPointerVec> externs,
    required Map<String, Pointer<WasmExtern>> exports,
    required Pointer<WasmMemory> memory,
    required Pointer<WasmFunc> alloc,
    required Pointer<WasmFunc> free,
  }) : _bindings = bindings,
       _engine = engine,
       _store = store,
       _module = module,
       _instance = instance,
       _externs = externs,
       _exports = exports,
       _memory = memory,
       _alloc = alloc,
       _free = free;

  static _WasmCApiModule instantiate(
    WasmCApiBindings bindings,
    Uint8List bytes,
  ) {
    final engine = bindings.engineNew();
    final store = bindings.storeNew(engine);
    Pointer<WasmModule> module = nullptr;
    Pointer<WasmInstance> instance = nullptr;
    final externs = calloc<WasmPointerVec>();
    try {
      module = _compile(bindings, store, bytes);
      _checkNoImports(bindings, module);
      instance = _instantiate(bindings, store, module);
      bindings.instanceExports(instance, externs);
      final exports = _exportsByName(bindings, module, externs);

      Pointer<WasmFunc> abiFunc(PlainAbiExport export) {
        final ext = exports[export.name];
        if (ext == null || bindings.externKind(ext) != WasmExternKind.func) {
          throw ArgumentError(missingPlainAbiExportMessage(export));
        }
        return bindings.externAsFunc(ext);
      }

      final memoryExtern = exports[PlainAbiExport.memory.name];
      if (memoryExtern == null ||
          bindings.externKind(memoryExtern) != WasmExternKind.memory) {
        throw ArgumentError(
          missingPlainAbiExportMessage(PlainAbiExport.memory),
        );
      }
      return _WasmCApiModule._(
        bindings: bindings,
        engine: engine,
        store: store,
        module: module,
        instance: instance,
        externs: externs,
        exports: exports,
        memory: bindings.externAsMemory(memoryExtern),
        alloc: abiFunc(PlainAbiExport.df_alloc),
        free: abiFunc(PlainAbiExport.df_free),
      );
    } catch (_) {
      if (externs.ref.data != nullptr) {
        bindings.externVecDelete(externs);
      }
      calloc.free(externs);
      if (instance != nullptr) {
        bindings.instanceDelete(instance);
      }
      if (module != nullptr) {
        bindings.moduleDelete(module);
      }
      bindings.storeDelete(store);
      bindings.engineDelete(engine);
      rethrow;
    }
  }

  static Pointer<WasmModule> _compile(
    WasmCApiBindings bindings,
    Pointer<WasmStore> store,
    Uint8List bytes,
  ) {
    final binary = calloc<WasmByteVec>();
    try {
      bindings.byteVecNewUninitialized(binary, bytes.length);
      binary.ref.data.asTypedList(bytes.length).setAll(0, bytes);
      final module = bindings.moduleNew(store, binary);
      if (module == nullptr) {
        throw ArgumentError(
          'The WebAssembly runtime could not compile the module: ${_lastError(bindings)}',
        );
      }
      return module;
    } finally {
      bindings.byteVecDelete(binary);
      calloc.free(binary);
    }
  }

  static void _checkNoImports(
    WasmCApiBindings bindings,
    Pointer<WasmModule> module,
  ) {
    final imports = calloc<WasmPointerVec>();
    try {
      bindings.moduleImports(module, imports);
      final names = <String>[];
      for (var i = 0; i < imports.ref.size; i++) {
        final type = imports.ref.data[i].cast<WasmImportType>();
        final moduleName = _readName(bindings.importTypeModule(type));
        names.add('$moduleName.${_readName(bindings.importTypeName(type))}');
      }
      if (names.isNotEmpty) {
        throw ArgumentError(importsNotSupportedMessage(names));
      }
    } finally {
      bindings.importTypeVecDelete(imports);
      calloc.free(imports);
    }
  }

  static Pointer<WasmInstance> _instantiate(
    WasmCApiBindings bindings,
    Pointer<WasmStore> store,
    Pointer<WasmModule> module,
  ) {
    final noImports = calloc<WasmPointerVec>();
    final trap = calloc<Pointer<WasmTrap>>();
    try {
      final instance = bindings.instanceNew(store, module, noImports, trap);
      if (trap.value != nullptr) {
        throw StateError(
          'The module trapped while starting: '
          '${_takeTrapMessage(bindings, trap.value)}',
        );
      }
      if (instance == nullptr) {
        throw StateError(
          'The WebAssembly runtime could not instantiate the module: ${_lastError(bindings)}',
        );
      }
      return instance;
    } finally {
      calloc.free(noImports);
      calloc.free(trap);
    }
  }

  /// Maps export names to the instance's externs. The module's export types
  /// and the instance's extern vector are in the same order.
  static Map<String, Pointer<WasmExtern>> _exportsByName(
    WasmCApiBindings bindings,
    Pointer<WasmModule> module,
    Pointer<WasmPointerVec> externs,
  ) {
    final types = calloc<WasmPointerVec>();
    try {
      bindings.moduleExports(module, types);
      final count = types.ref.size;
      if (count != externs.ref.size) {
        throw StateError(
          'The runtime reported $count export types but '
          '${externs.ref.size} exports.',
        );
      }
      return {
        for (var i = 0; i < count; i++)
          _readName(
            bindings.exportTypeName(types.ref.data[i].cast<WasmExportType>()),
          ): externs.ref.data[i]
              .cast<WasmExtern>(),
      };
    } finally {
      bindings.exportTypeVecDelete(types);
      calloc.free(types);
    }
  }

  /// Reads a trap's message and deletes the trap.
  static String _takeTrapMessage(
    WasmCApiBindings bindings,
    Pointer<WasmTrap> trap,
  ) {
    final message = calloc<WasmByteVec>();
    try {
      bindings.trapMessage(trap, message);
      final vec = message.ref;
      final bytes = vec.data.asTypedList(vec.size);
      // The message is NUL-terminated and its size counts the NUL.
      final end = bytes.indexOf(0);
      return utf8.decode(
        end < 0 ? bytes : bytes.sublist(0, end),
        allowMalformed: true,
      );
    } finally {
      bindings.byteVecDelete(message);
      calloc.free(message);
      bindings.trapDelete(trap);
    }
  }

  static String _lastError(WasmCApiBindings bindings) {
    final lengthOf = bindings.lastErrorLength;
    final messageOf = bindings.lastErrorMessage;
    if (lengthOf == null || messageOf == null) {
      return 'no details from the runtime.';
    }
    final length = lengthOf();
    if (length <= 0) {
      return 'no details from the runtime.';
    }
    final buffer = calloc<Uint8>(length);
    try {
      final written = messageOf(buffer, length);
      // `written` counts the trailing NUL.
      final end = written > 0 ? written - 1 : 0;
      return utf8.decode(buffer.asTypedList(end), allowMalformed: true);
    } finally {
      calloc.free(buffer);
    }
  }

  // ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░

  final WasmCApiBindings _bindings;
  final Pointer<WasmEngine> _engine;
  final Pointer<WasmStore> _store;
  final Pointer<WasmModule> _module;
  final Pointer<WasmInstance> _instance;
  final Pointer<WasmPointerVec> _externs;
  final Map<String, Pointer<WasmExtern>> _exports;
  final Pointer<WasmMemory> _memory;
  final Pointer<WasmFunc> _alloc;
  final Pointer<WasmFunc> _free;

  /// Reused argument and result storage for every call: at most two
  /// arguments and one result.
  final _args = calloc<WasmVal>(kPlainAbiCallParamCount);
  final _results = calloc<WasmVal>();
  final _argsVec = calloc<WasmValVec>();
  final _resultsVec = calloc<WasmValVec>();

  final _functions = <String, Pointer<WasmFunc>>{};
  var _disposed = false;

  @override
  String invoke(String function, String input) {
    if (_disposed) {
      throw StateError('InteropModule was disposed.');
    }
    final func = _functions[function] ??= _lookUp(function);
    final inputBytes = utf8.encode(input);
    final inputLength = inputBytes.length;
    final inputPointer = _callAlloc(inputLength);
    _memoryView(inputPointer, inputLength).setAll(0, inputBytes);

    // On a trap the module's state is undefined, so the input is not freed.
    final packed = _call(function, func, [inputPointer, inputLength]);
    _callFree(inputPointer, inputLength);

    final outputPointer =
        (packed >> kPlainAbiPointerShift) & kPlainAbiLow32Mask;
    final outputLength = packed & kPlainAbiLow32Mask;
    // Read only after the call: memory may have grown and moved.
    final outputBytes = Uint8List.fromList(
      _memoryView(outputPointer, outputLength),
    );
    _callFree(outputPointer, outputLength);
    try {
      return utf8.decode(outputBytes);
    } on FormatException catch (e) {
      throw StateError(
        'Function "$function" did not return valid UTF-8: ${e.message}',
      );
    }
  }

  Pointer<WasmFunc> _lookUp(String function) {
    final ext = _exports[function];
    if (ext == null ||
        _bindings.externKind(ext) != WasmExternKind.func ||
        !_hasCallableSignature(_bindings.externAsFunc(ext))) {
      throw ArgumentError.value(
        function,
        'function',
        notCallableMessage(function),
      );
    }
    return _bindings.externAsFunc(ext);
  }

  bool _hasCallableSignature(Pointer<WasmFunc> func) {
    final type = _bindings.funcType(func);
    try {
      final params = _bindings.funcTypeParams(type).ref;
      final results = _bindings.funcTypeResults(type).ref;
      int kindOf(WasmPointerVec vec, int i) =>
          _bindings.valTypeKind(vec.data[i].cast<WasmValType>());
      return params.size == kPlainAbiCallParamCount &&
          kindOf(params, 0) == WasmValKind.i32 &&
          kindOf(params, 1) == WasmValKind.i32 &&
          results.size == 1 &&
          kindOf(results, 0) == WasmValKind.i64;
    } finally {
      _bindings.funcTypeDelete(type);
    }
  }

  /// A view of `length` bytes at `pointer` in the module's memory, read fresh
  /// because memory can grow (and move) during any call.
  Uint8List _memoryView(int pointer, int length) {
    final size = _bindings.memoryDataSize(_memory);
    if (pointer + length > size) {
      throw StateError(
        'The module gave a range ($pointer + $length) outside its memory '
        '($size bytes).',
      );
    }
    if (length == 0) {
      return Uint8List(0);
    }
    return (_bindings.memoryData(_memory) + pointer).asTypedList(length);
  }

  int _callAlloc(int length) {
    _setI32Args([length]);
    _callRaw(PlainAbiExport.df_alloc.name, _alloc, resultCount: 1);
    return _results.ref.of.i32 & kPlainAbiLow32Mask;
  }

  void _callFree(int pointer, int length) {
    _setI32Args([pointer, length]);
    _callRaw(PlainAbiExport.df_free.name, _free, resultCount: 0);
  }

  int _call(String name, Pointer<WasmFunc> func, List<int> args) {
    _setI32Args(args);
    _callRaw(name, func, resultCount: 1);
    return _results.ref.of.i64;
  }

  void _setI32Args(List<int> values) {
    for (var i = 0; i < values.length; i++) {
      final arg = (_args + i).ref;
      arg.kind = WasmValKind.i32;
      // Pointers above 2 GiB are passed as negative i32s, as Wasm expects.
      arg.of.i32 = values[i].toSigned(32);
    }
    _argsVec.ref
      ..size = values.length
      ..data = _args;
  }

  void _callRaw(
    String name,
    Pointer<WasmFunc> func, {
    required int resultCount,
  }) {
    _resultsVec.ref
      ..size = resultCount
      ..data = _results;
    final trap = _bindings.funcCall(func, _argsVec, _resultsVec);
    if (trap != nullptr) {
      throw StateError(
        'Function "$name" trapped: ${_takeTrapMessage(_bindings, trap)}',
      );
    }
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _functions.clear();
    _bindings
      ..externVecDelete(_externs)
      ..instanceDelete(_instance)
      ..moduleDelete(_module)
      ..storeDelete(_store)
      ..engineDelete(_engine);
    calloc
      ..free(_externs)
      ..free(_args)
      ..free(_results)
      ..free(_argsVec)
      ..free(_resultsVec);
  }
}
