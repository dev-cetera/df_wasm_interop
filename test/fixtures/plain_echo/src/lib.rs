//! Plain-ABI test fixture for df_wasm_interop (`InteropModule.loadWasm`).
//! Build with `sh tool/build_plain_fixture.sh`; it uses the helper shipped in
//! the package's `rust/` folder, so the tests cover that file too.

#[path = "../../../../rust/df_wasm_interop_abi.rs"]
mod df_wasm_interop_abi;

fn echo(input: &str) -> String {
    input.to_owned()
}

fn upper(input: &str) -> String {
    input.to_uppercase()
}

/// Takes `{"a": n, "b": m}` and returns `{"sum": n + m}`.
fn sum(input: &str) -> String {
    let v: serde_json::Value = serde_json::from_str(input).unwrap_or_default();
    let a = v["a"].as_i64().unwrap_or(0);
    let b = v["b"].as_i64().unwrap_or(0);
    serde_json::json!({ "sum": a + b }).to_string()
}

/// Panics, which traps (`unreachable`) with `panic = "abort"`.
fn panics(_input: &str) -> String {
    panic!("this function always panics")
}

df_export!(echo);
df_export!(upper);
df_export!(sum);
df_export!(panics);

/// Returns bytes that are not UTF-8, to test the host's error path.
#[unsafe(no_mangle)]
pub extern "C" fn bad_utf8(_ptr: i32, _len: i32) -> i64 {
    let bytes: Box<[u8]> = Box::new([0xff, 0xfe]);
    let len = bytes.len() as u64;
    let ptr = Box::into_raw(bytes) as *mut u8 as usize as u64;
    ((ptr << 32) | len) as i64
}

/// Has the wrong signature for a callable function.
#[unsafe(no_mangle)]
pub extern "C" fn wrong_signature(x: i32) -> i32 {
    x
}
