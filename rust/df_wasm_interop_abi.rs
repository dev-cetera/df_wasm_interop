//! The df_wasm_interop plain ABI, for Rust modules loaded with
//! `InteropModule.loadWasm` (browser and Wasmer).
//!
//! Copy this file into your crate's `src/` folder, declare it in `lib.rs`
//! before any use of the macro, and export your functions:
//!
//! ```ignore
//! mod df_wasm_interop_abi;
//!
//! fn greet(input: &str) -> String {
//!     format!("Hello, {input}!")
//! }
//!
//! df_export!(greet);
//! ```
//!
//! Build with `cargo build --target wasm32-unknown-unknown --release`.
//!
//! What the module exports:
//!
//! - `memory`: the module's linear memory.
//! - `df_alloc(len: i32) -> i32`: allocates `len` bytes and returns the
//!   pointer.
//! - `df_free(ptr: i32, len: i32)`: frees `len` bytes at `ptr`, given by
//!   `df_alloc` or returned by a call.
//! - `name(ptr: i32, len: i32) -> i64` for each `df_export!(name)`: reads the
//!   UTF-8 input at `ptr`/`len` (allocated and later freed by the host) and
//!   returns `(out_ptr << 32) | out_len` for a UTF-8 result allocated in the
//!   module, which the host copies and frees with `df_free`.
//!
//! This file uses `unsafe` and `#[unsafe(no_mangle)]` (Rust edition 2024). For
//! edition 2021, write `#[no_mangle]` and `#[export_name = ...]` instead of
//! `#[unsafe(no_mangle)]` and `#[unsafe(export_name = ...)]`.
//!
//! Copyright © dev-cetera.com & contributors. MIT license.

use std::alloc::{Layout, alloc, dealloc};

/// Allocates `len` bytes for the host and returns the pointer. A zero-length
/// request returns a dangling, non-null pointer that must not be read.
#[unsafe(no_mangle)]
pub extern "C" fn df_alloc(len: i32) -> i32 {
    let len = len as u32 as usize;
    if len == 0 {
        return std::ptr::NonNull::<u8>::dangling().as_ptr() as i32;
    }
    let layout = Layout::array::<u8>(len).expect("df_alloc: length too large");
    // SAFETY: `layout` has a non-zero size.
    let ptr = unsafe { alloc(layout) };
    if ptr.is_null() {
        std::alloc::handle_alloc_error(layout);
    }
    ptr as i32
}

/// Frees `len` bytes at `ptr` that `df_alloc` or an exported call gave out.
/// A zero length is a no-op.
///
/// # Safety
///
/// `ptr` and `len` must describe exactly one live allocation from this
/// module, freed once.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn df_free(ptr: i32, len: i32) {
    let len = len as u32 as usize;
    if len == 0 {
        return;
    }
    let layout = Layout::array::<u8>(len).expect("df_free: length too large");
    // SAFETY: the caller guarantees `ptr`/`len` came from this allocator.
    unsafe { dealloc(ptr as u32 as usize as *mut u8, layout) };
}

/// Reads the host's UTF-8 input. Used by [`df_export!`].
///
/// # Safety
///
/// `ptr`/`len` must point at `len` readable bytes in this module's memory.
#[doc(hidden)]
pub unsafe fn df_read_input<'a>(ptr: i32, len: i32) -> &'a str {
    let len = len as u32 as usize;
    if len == 0 {
        return "";
    }
    // SAFETY: the caller guarantees the bytes are readable.
    let bytes = unsafe { std::slice::from_raw_parts(ptr as u32 as usize as *const u8, len) };
    std::str::from_utf8(bytes).expect("df_wasm_interop: input is not valid UTF-8")
}

/// Hands a result to the host as `(out_ptr << 32) | out_len`. The host frees
/// it with `df_free(out_ptr, out_len)`. Used by [`df_export!`].
#[doc(hidden)]
pub fn df_return_output(output: String) -> i64 {
    // A boxed slice is allocated with exactly `len` bytes, matching the
    // layout `df_free` uses.
    let boxed = output.into_bytes().into_boxed_slice();
    let len = boxed.len() as u64;
    let ptr = Box::into_raw(boxed) as *mut u8 as usize as u64;
    ((ptr << 32) | len) as i64
}

/// Exports `fn $name(&str) -> String` under the plain ABI as
/// `$name(ptr: i32, len: i32) -> i64`.
#[macro_export]
macro_rules! df_export {
    ($name:ident) => {
        const _: () = {
            #[unsafe(export_name = stringify!($name))]
            pub unsafe extern "C" fn __df_export(ptr: i32, len: i32) -> i64 {
                // SAFETY: the host wrote `len` bytes of UTF-8 at `ptr`.
                let input = unsafe { $crate::df_wasm_interop_abi::df_read_input(ptr, len) };
                $crate::df_wasm_interop_abi::df_return_output($name(input))
            }
        };
    };
}
