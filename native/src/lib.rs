//! The WebAssembly runtime bundled with df_wasm_interop: re-exports the
//! wasmi interpreter's implementation of the standard wasm-c-api (`wasm.h`),
//! so `InteropModule.loadWasm` works natively with nothing installed.
//! Build with `sh tool/build_native.sh`.

pub use wasmi_c_api::*;
