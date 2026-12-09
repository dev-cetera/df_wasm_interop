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

/// `@Native` externals for the wasm-c-api functions of the bundled runtime
/// (the `native/` crate over wasmi), resolved from the code asset that
/// `hook/build.dart` adds. Use them through [WasmCApiBindings.bundled].
@DefaultAsset(kBundledRuntimeAssetId)
library;

import 'dart:ffi';

import 'wasm_c_api_bindings.dart';

/// The asset id of the bundled runtime: `package:<package>/<asset name>`, as
/// `hook/build.dart` names it.
const kBundledRuntimeAssetId = 'package:df_wasm_interop/df_wasm_runtime';

@Native<Pointer<WasmEngine> Function()>()
external Pointer<WasmEngine> wasm_engine_new();

@Native<Void Function(Pointer<WasmEngine>)>()
external void wasm_engine_delete(Pointer<WasmEngine> arg0);

@Native<Pointer<WasmStore> Function(Pointer<WasmEngine>)>()
external Pointer<WasmStore> wasm_store_new(Pointer<WasmEngine> arg0);

@Native<Void Function(Pointer<WasmStore>)>()
external void wasm_store_delete(Pointer<WasmStore> arg0);

@Native<Void Function(Pointer<WasmByteVec>, Size)>()
external void wasm_byte_vec_new_uninitialized(
  Pointer<WasmByteVec> arg0,
  int arg1,
);

@Native<Void Function(Pointer<WasmByteVec>)>()
external void wasm_byte_vec_delete(Pointer<WasmByteVec> arg0);

@Native<
  Pointer<WasmModule> Function(Pointer<WasmStore>, Pointer<WasmByteVec>)
>()
external Pointer<WasmModule> wasm_module_new(
  Pointer<WasmStore> arg0,
  Pointer<WasmByteVec> arg1,
);

@Native<Void Function(Pointer<WasmModule>)>()
external void wasm_module_delete(Pointer<WasmModule> arg0);

@Native<Void Function(Pointer<WasmModule>, Pointer<WasmPointerVec>)>()
external void wasm_module_imports(
  Pointer<WasmModule> arg0,
  Pointer<WasmPointerVec> arg1,
);

@Native<Void Function(Pointer<WasmModule>, Pointer<WasmPointerVec>)>()
external void wasm_module_exports(
  Pointer<WasmModule> arg0,
  Pointer<WasmPointerVec> arg1,
);

@Native<Void Function(Pointer<WasmPointerVec>)>()
external void wasm_importtype_vec_delete(Pointer<WasmPointerVec> arg0);

@Native<Pointer<WasmByteVec> Function(Pointer<WasmImportType>)>()
external Pointer<WasmByteVec> wasm_importtype_module(
  Pointer<WasmImportType> arg0,
);

@Native<Pointer<WasmByteVec> Function(Pointer<WasmImportType>)>()
external Pointer<WasmByteVec> wasm_importtype_name(
  Pointer<WasmImportType> arg0,
);

@Native<Void Function(Pointer<WasmPointerVec>)>()
external void wasm_exporttype_vec_delete(Pointer<WasmPointerVec> arg0);

@Native<Pointer<WasmByteVec> Function(Pointer<WasmExportType>)>()
external Pointer<WasmByteVec> wasm_exporttype_name(
  Pointer<WasmExportType> arg0,
);

@Native<
  Pointer<WasmInstance> Function(
    Pointer<WasmStore>,
    Pointer<WasmModule>,
    Pointer<WasmPointerVec>,
    Pointer<Pointer<WasmTrap>>,
  )
>()
external Pointer<WasmInstance> wasm_instance_new(
  Pointer<WasmStore> arg0,
  Pointer<WasmModule> arg1,
  Pointer<WasmPointerVec> arg2,
  Pointer<Pointer<WasmTrap>> arg3,
);

@Native<Void Function(Pointer<WasmInstance>)>()
external void wasm_instance_delete(Pointer<WasmInstance> arg0);

@Native<Void Function(Pointer<WasmInstance>, Pointer<WasmPointerVec>)>()
external void wasm_instance_exports(
  Pointer<WasmInstance> arg0,
  Pointer<WasmPointerVec> arg1,
);

@Native<Void Function(Pointer<WasmPointerVec>)>()
external void wasm_extern_vec_delete(Pointer<WasmPointerVec> arg0);

@Native<Uint8 Function(Pointer<WasmExtern>)>()
external int wasm_extern_kind(Pointer<WasmExtern> arg0);

@Native<Pointer<WasmFunc> Function(Pointer<WasmExtern>)>()
external Pointer<WasmFunc> wasm_extern_as_func(Pointer<WasmExtern> arg0);

@Native<Pointer<WasmMemory> Function(Pointer<WasmExtern>)>()
external Pointer<WasmMemory> wasm_extern_as_memory(Pointer<WasmExtern> arg0);

@Native<Pointer<WasmFuncType> Function(Pointer<WasmFunc>)>()
external Pointer<WasmFuncType> wasm_func_type(Pointer<WasmFunc> arg0);

@Native<Void Function(Pointer<WasmFuncType>)>()
external void wasm_functype_delete(Pointer<WasmFuncType> arg0);

@Native<Pointer<WasmPointerVec> Function(Pointer<WasmFuncType>)>()
external Pointer<WasmPointerVec> wasm_functype_params(
  Pointer<WasmFuncType> arg0,
);

@Native<Pointer<WasmPointerVec> Function(Pointer<WasmFuncType>)>()
external Pointer<WasmPointerVec> wasm_functype_results(
  Pointer<WasmFuncType> arg0,
);

@Native<Uint8 Function(Pointer<WasmValType>)>()
external int wasm_valtype_kind(Pointer<WasmValType> arg0);

@Native<
  Pointer<WasmTrap> Function(
    Pointer<WasmFunc>,
    Pointer<WasmValVec>,
    Pointer<WasmValVec>,
  )
>()
external Pointer<WasmTrap> wasm_func_call(
  Pointer<WasmFunc> arg0,
  Pointer<WasmValVec> arg1,
  Pointer<WasmValVec> arg2,
);

@Native<Void Function(Pointer<WasmTrap>, Pointer<WasmByteVec>)>()
external void wasm_trap_message(
  Pointer<WasmTrap> arg0,
  Pointer<WasmByteVec> arg1,
);

@Native<Void Function(Pointer<WasmTrap>)>()
external void wasm_trap_delete(Pointer<WasmTrap> arg0);

@Native<Pointer<Uint8> Function(Pointer<WasmMemory>)>()
external Pointer<Uint8> wasm_memory_data(Pointer<WasmMemory> arg0);

@Native<Size Function(Pointer<WasmMemory>)>()
external int wasm_memory_data_size(Pointer<WasmMemory> arg0);
