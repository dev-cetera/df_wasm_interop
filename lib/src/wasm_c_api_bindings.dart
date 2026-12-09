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

/// Hand-written `dart:ffi` bindings to the parts of the standard wasm-c-api
/// (`wasm.h`) that the plain-ABI loader uses. Nothing here is specific to one
/// runtime: [WasmCApiBindings.bundled] binds the bundled wasmi library (a code
/// asset, see `hook/build.dart`), and [WasmCApiBindings.fromLibrary] binds any
/// other library that implements the API, such as Wasmer's `libwasmer`.
///
/// Layouts follow the standard header, checked against Wasmer 7's
/// `include/wasm.h`: a vector is
/// `{ size_t size; T* data; }` and `wasm_val_t` is
/// `{ uint8_t kind; union { int32_t; int64_t; float; double; void*; } of; }`
/// (16 bytes: the union is 8-byte aligned, so 7 bytes of padding follow
/// `kind`).
library;

import 'dart:ffi';

import 'wasm_c_api_bundled.dart' as bundled;

// ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░

final class WasmEngine extends Opaque {}

final class WasmStore extends Opaque {}

final class WasmModule extends Opaque {}

final class WasmInstance extends Opaque {}

final class WasmExtern extends Opaque {}

final class WasmFunc extends Opaque {}

final class WasmMemory extends Opaque {}

final class WasmTrap extends Opaque {}

final class WasmExportType extends Opaque {}

final class WasmImportType extends Opaque {}

final class WasmExternType extends Opaque {}

final class WasmFuncType extends Opaque {}

final class WasmValType extends Opaque {}

/// `wasm_byte_vec_t` (also `wasm_name_t` and `wasm_message_t`).
final class WasmByteVec extends Struct {
  @Size()
  external int size;

  external Pointer<Uint8> data;
}

/// A vector of pointers: `wasm_extern_vec_t`, `wasm_exporttype_vec_t`,
/// `wasm_importtype_vec_t`, `wasm_valtype_vec_t`.
final class WasmPointerVec extends Struct {
  @Size()
  external int size;

  external Pointer<Pointer<Void>> data;
}

/// The `of` union of `wasm_val_t`.
final class WasmValUnion extends Union {
  @Int32()
  external int i32;

  @Int64()
  external int i64;

  @Float()
  external double f32;

  @Double()
  external double f64;

  external Pointer<Void> ref;
}

/// `wasm_val_t`.
final class WasmVal extends Struct {
  @Uint8()
  external int kind;

  external WasmValUnion of;
}

/// `wasm_val_vec_t`.
final class WasmValVec extends Struct {
  @Size()
  external int size;

  external Pointer<WasmVal> data;
}

/// `wasm_valkind_t` values.
abstract final class WasmValKind {
  static const i32 = 0;
  static const i64 = 1;
}

/// `wasm_externkind_t` values.
abstract final class WasmExternKind {
  static const func = 0;
  static const memory = 3;
}

// ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░

const _kLastErrorLength = 'wasmer_last_error_length';
const _kLastErrorMessage = 'wasmer_last_error_message';

/// The wasm-c-api functions the loader calls, bound once per library.
final class WasmCApiBindings {
  WasmCApiBindings._({
    required this.engineNew,
    required this.engineDelete,
    required this.storeNew,
    required this.storeDelete,
    required this.byteVecNewUninitialized,
    required this.byteVecDelete,
    required this.moduleNew,
    required this.moduleDelete,
    required this.moduleImports,
    required this.moduleExports,
    required this.importTypeVecDelete,
    required this.importTypeModule,
    required this.importTypeName,
    required this.exportTypeVecDelete,
    required this.exportTypeName,
    required this.instanceNew,
    required this.instanceDelete,
    required this.instanceExports,
    required this.externVecDelete,
    required this.externKind,
    required this.externAsFunc,
    required this.externAsMemory,
    required this.funcType,
    required this.funcTypeDelete,
    required this.funcTypeParams,
    required this.funcTypeResults,
    required this.valTypeKind,
    required this.funcCall,
    required this.trapMessage,
    required this.trapDelete,
    required this.memoryData,
    required this.memoryDataSize,
    required this.lastErrorLength,
    required this.lastErrorMessage,
  });

  /// Binds the runtime bundled with this package (wasmi), resolved through
  /// `@Native` externals and the code asset that `hook/build.dart` adds, so
  /// it works however the app bundles it. The first call fails with an
  /// [ArgumentError] if the asset is missing.
  factory WasmCApiBindings.bundled() => WasmCApiBindings._(
    engineNew: bundled.wasm_engine_new,
    engineDelete: bundled.wasm_engine_delete,
    storeNew: bundled.wasm_store_new,
    storeDelete: bundled.wasm_store_delete,
    byteVecNewUninitialized: bundled.wasm_byte_vec_new_uninitialized,
    byteVecDelete: bundled.wasm_byte_vec_delete,
    moduleNew: bundled.wasm_module_new,
    moduleDelete: bundled.wasm_module_delete,
    moduleImports: bundled.wasm_module_imports,
    moduleExports: bundled.wasm_module_exports,
    importTypeVecDelete: bundled.wasm_importtype_vec_delete,
    importTypeModule: bundled.wasm_importtype_module,
    importTypeName: bundled.wasm_importtype_name,
    exportTypeVecDelete: bundled.wasm_exporttype_vec_delete,
    exportTypeName: bundled.wasm_exporttype_name,
    instanceNew: bundled.wasm_instance_new,
    instanceDelete: bundled.wasm_instance_delete,
    instanceExports: bundled.wasm_instance_exports,
    externVecDelete: bundled.wasm_extern_vec_delete,
    externKind: bundled.wasm_extern_kind,
    externAsFunc: bundled.wasm_extern_as_func,
    externAsMemory: bundled.wasm_extern_as_memory,
    funcType: bundled.wasm_func_type,
    funcTypeDelete: bundled.wasm_functype_delete,
    funcTypeParams: bundled.wasm_functype_params,
    funcTypeResults: bundled.wasm_functype_results,
    valTypeKind: bundled.wasm_valtype_kind,
    funcCall: bundled.wasm_func_call,
    trapMessage: bundled.wasm_trap_message,
    trapDelete: bundled.wasm_trap_delete,
    memoryData: bundled.wasm_memory_data,
    memoryDataSize: bundled.wasm_memory_data_size,
    lastErrorLength: null,
    lastErrorMessage: null,
  );

  /// Binds [library], which must implement the wasm-c-api (for example
  /// Wasmer's `libwasmer`).
  factory WasmCApiBindings.fromLibrary(DynamicLibrary library) =>
      WasmCApiBindings._(
        engineNew: library
            .lookupFunction<
              Pointer<WasmEngine> Function(),
              Pointer<WasmEngine> Function()
            >(
              'wasm_engine_new',
            ),
        engineDelete: library
            .lookupFunction<
              Void Function(Pointer<WasmEngine>),
              void Function(Pointer<WasmEngine>)
            >(
              'wasm_engine_delete',
            ),
        storeNew: library
            .lookupFunction<
              Pointer<WasmStore> Function(Pointer<WasmEngine>),
              Pointer<WasmStore> Function(Pointer<WasmEngine>)
            >(
              'wasm_store_new',
            ),
        storeDelete: library
            .lookupFunction<
              Void Function(Pointer<WasmStore>),
              void Function(Pointer<WasmStore>)
            >(
              'wasm_store_delete',
            ),
        byteVecNewUninitialized: library
            .lookupFunction<
              Void Function(Pointer<WasmByteVec>, Size),
              void Function(Pointer<WasmByteVec>, int)
            >(
              'wasm_byte_vec_new_uninitialized',
            ),
        byteVecDelete: library
            .lookupFunction<
              Void Function(Pointer<WasmByteVec>),
              void Function(Pointer<WasmByteVec>)
            >(
              'wasm_byte_vec_delete',
            ),
        moduleNew: library
            .lookupFunction<
              Pointer<WasmModule> Function(
                Pointer<WasmStore>,
                Pointer<WasmByteVec>,
              ),
              Pointer<WasmModule> Function(
                Pointer<WasmStore>,
                Pointer<WasmByteVec>,
              )
            >(
              'wasm_module_new',
            ),
        moduleDelete: library
            .lookupFunction<
              Void Function(Pointer<WasmModule>),
              void Function(Pointer<WasmModule>)
            >(
              'wasm_module_delete',
            ),
        moduleImports: library
            .lookupFunction<
              Void Function(Pointer<WasmModule>, Pointer<WasmPointerVec>),
              void Function(Pointer<WasmModule>, Pointer<WasmPointerVec>)
            >(
              'wasm_module_imports',
            ),
        moduleExports: library
            .lookupFunction<
              Void Function(Pointer<WasmModule>, Pointer<WasmPointerVec>),
              void Function(Pointer<WasmModule>, Pointer<WasmPointerVec>)
            >(
              'wasm_module_exports',
            ),
        importTypeVecDelete: library
            .lookupFunction<
              Void Function(Pointer<WasmPointerVec>),
              void Function(Pointer<WasmPointerVec>)
            >(
              'wasm_importtype_vec_delete',
            ),
        importTypeModule: library
            .lookupFunction<
              Pointer<WasmByteVec> Function(Pointer<WasmImportType>),
              Pointer<WasmByteVec> Function(Pointer<WasmImportType>)
            >(
              'wasm_importtype_module',
            ),
        importTypeName: library
            .lookupFunction<
              Pointer<WasmByteVec> Function(Pointer<WasmImportType>),
              Pointer<WasmByteVec> Function(Pointer<WasmImportType>)
            >(
              'wasm_importtype_name',
            ),
        exportTypeVecDelete: library
            .lookupFunction<
              Void Function(Pointer<WasmPointerVec>),
              void Function(Pointer<WasmPointerVec>)
            >(
              'wasm_exporttype_vec_delete',
            ),
        exportTypeName: library
            .lookupFunction<
              Pointer<WasmByteVec> Function(Pointer<WasmExportType>),
              Pointer<WasmByteVec> Function(Pointer<WasmExportType>)
            >(
              'wasm_exporttype_name',
            ),
        instanceNew: library
            .lookupFunction<
              Pointer<WasmInstance> Function(
                Pointer<WasmStore>,
                Pointer<WasmModule>,
                Pointer<WasmPointerVec>,
                Pointer<Pointer<WasmTrap>>,
              ),
              Pointer<WasmInstance> Function(
                Pointer<WasmStore>,
                Pointer<WasmModule>,
                Pointer<WasmPointerVec>,
                Pointer<Pointer<WasmTrap>>,
              )
            >(
              'wasm_instance_new',
            ),
        instanceDelete: library
            .lookupFunction<
              Void Function(Pointer<WasmInstance>),
              void Function(Pointer<WasmInstance>)
            >(
              'wasm_instance_delete',
            ),
        instanceExports: library
            .lookupFunction<
              Void Function(Pointer<WasmInstance>, Pointer<WasmPointerVec>),
              void Function(Pointer<WasmInstance>, Pointer<WasmPointerVec>)
            >(
              'wasm_instance_exports',
            ),
        externVecDelete: library
            .lookupFunction<
              Void Function(Pointer<WasmPointerVec>),
              void Function(Pointer<WasmPointerVec>)
            >(
              'wasm_extern_vec_delete',
            ),
        externKind: library
            .lookupFunction<
              Uint8 Function(Pointer<WasmExtern>),
              int Function(Pointer<WasmExtern>)
            >(
              'wasm_extern_kind',
            ),
        externAsFunc: library
            .lookupFunction<
              Pointer<WasmFunc> Function(Pointer<WasmExtern>),
              Pointer<WasmFunc> Function(Pointer<WasmExtern>)
            >(
              'wasm_extern_as_func',
            ),
        externAsMemory: library
            .lookupFunction<
              Pointer<WasmMemory> Function(Pointer<WasmExtern>),
              Pointer<WasmMemory> Function(Pointer<WasmExtern>)
            >(
              'wasm_extern_as_memory',
            ),
        funcType: library
            .lookupFunction<
              Pointer<WasmFuncType> Function(Pointer<WasmFunc>),
              Pointer<WasmFuncType> Function(Pointer<WasmFunc>)
            >(
              'wasm_func_type',
            ),
        funcTypeDelete: library
            .lookupFunction<
              Void Function(Pointer<WasmFuncType>),
              void Function(Pointer<WasmFuncType>)
            >(
              'wasm_functype_delete',
            ),
        funcTypeParams: library
            .lookupFunction<
              Pointer<WasmPointerVec> Function(Pointer<WasmFuncType>),
              Pointer<WasmPointerVec> Function(Pointer<WasmFuncType>)
            >(
              'wasm_functype_params',
            ),
        funcTypeResults: library
            .lookupFunction<
              Pointer<WasmPointerVec> Function(Pointer<WasmFuncType>),
              Pointer<WasmPointerVec> Function(Pointer<WasmFuncType>)
            >(
              'wasm_functype_results',
            ),
        valTypeKind: library
            .lookupFunction<
              Uint8 Function(Pointer<WasmValType>),
              int Function(Pointer<WasmValType>)
            >(
              'wasm_valtype_kind',
            ),
        funcCall: library
            .lookupFunction<
              Pointer<WasmTrap> Function(
                Pointer<WasmFunc>,
                Pointer<WasmValVec>,
                Pointer<WasmValVec>,
              ),
              Pointer<WasmTrap> Function(
                Pointer<WasmFunc>,
                Pointer<WasmValVec>,
                Pointer<WasmValVec>,
              )
            >(
              'wasm_func_call',
            ),
        trapMessage: library
            .lookupFunction<
              Void Function(Pointer<WasmTrap>, Pointer<WasmByteVec>),
              void Function(Pointer<WasmTrap>, Pointer<WasmByteVec>)
            >(
              'wasm_trap_message',
            ),
        trapDelete: library
            .lookupFunction<
              Void Function(Pointer<WasmTrap>),
              void Function(Pointer<WasmTrap>)
            >(
              'wasm_trap_delete',
            ),
        memoryData: library
            .lookupFunction<
              Pointer<Uint8> Function(Pointer<WasmMemory>),
              Pointer<Uint8> Function(Pointer<WasmMemory>)
            >(
              'wasm_memory_data',
            ),
        memoryDataSize: library
            .lookupFunction<
              Size Function(Pointer<WasmMemory>),
              int Function(Pointer<WasmMemory>)
            >(
              'wasm_memory_data_size',
            ),
        lastErrorLength: library.providesSymbol(_kLastErrorLength)
            ? library.lookupFunction<Int32 Function(), int Function()>(
                _kLastErrorLength,
              )
            : null,
        lastErrorMessage: library.providesSymbol(_kLastErrorMessage)
            ? library.lookupFunction<
                Int32 Function(Pointer<Uint8>, Int32),
                int Function(Pointer<Uint8>, int)
              >(_kLastErrorMessage)
            : null,
      );

  final Pointer<WasmEngine> Function() engineNew;
  final void Function(Pointer<WasmEngine>) engineDelete;
  final Pointer<WasmStore> Function(Pointer<WasmEngine>) storeNew;
  final void Function(Pointer<WasmStore>) storeDelete;
  final void Function(Pointer<WasmByteVec>, int) byteVecNewUninitialized;
  final void Function(Pointer<WasmByteVec>) byteVecDelete;
  final Pointer<WasmModule> Function(Pointer<WasmStore>, Pointer<WasmByteVec>)
  moduleNew;
  final void Function(Pointer<WasmModule>) moduleDelete;
  final void Function(Pointer<WasmModule>, Pointer<WasmPointerVec>)
  moduleImports;
  final void Function(Pointer<WasmModule>, Pointer<WasmPointerVec>)
  moduleExports;
  final void Function(Pointer<WasmPointerVec>) importTypeVecDelete;
  final Pointer<WasmByteVec> Function(Pointer<WasmImportType>) importTypeModule;
  final Pointer<WasmByteVec> Function(Pointer<WasmImportType>) importTypeName;
  final void Function(Pointer<WasmPointerVec>) exportTypeVecDelete;
  final Pointer<WasmByteVec> Function(Pointer<WasmExportType>) exportTypeName;
  final Pointer<WasmInstance> Function(
    Pointer<WasmStore>,
    Pointer<WasmModule>,
    Pointer<WasmPointerVec>,
    Pointer<Pointer<WasmTrap>>,
  )
  instanceNew;
  final void Function(Pointer<WasmInstance>) instanceDelete;
  final void Function(Pointer<WasmInstance>, Pointer<WasmPointerVec>)
  instanceExports;
  final void Function(Pointer<WasmPointerVec>) externVecDelete;
  final int Function(Pointer<WasmExtern>) externKind;
  final Pointer<WasmFunc> Function(Pointer<WasmExtern>) externAsFunc;
  final Pointer<WasmMemory> Function(Pointer<WasmExtern>) externAsMemory;
  final Pointer<WasmFuncType> Function(Pointer<WasmFunc>) funcType;
  final void Function(Pointer<WasmFuncType>) funcTypeDelete;
  final Pointer<WasmPointerVec> Function(Pointer<WasmFuncType>) funcTypeParams;
  final Pointer<WasmPointerVec> Function(Pointer<WasmFuncType>) funcTypeResults;
  final int Function(Pointer<WasmValType>) valTypeKind;
  final Pointer<WasmTrap> Function(
    Pointer<WasmFunc>,
    Pointer<WasmValVec>,
    Pointer<WasmValVec>,
  )
  funcCall;
  final void Function(Pointer<WasmTrap>, Pointer<WasmByteVec>) trapMessage;
  final void Function(Pointer<WasmTrap>) trapDelete;
  final Pointer<Uint8> Function(Pointer<WasmMemory>) memoryData;
  final int Function(Pointer<WasmMemory>) memoryDataSize;

  /// Wasmer's own error reporting (`wasmer.h`, not part of `wasm.h`), used
  /// for messages when compiling fails. `null` if the library does not
  /// export it.
  final int Function()? lastErrorLength;
  final int Function(Pointer<Uint8>, int)? lastErrorMessage;
}
