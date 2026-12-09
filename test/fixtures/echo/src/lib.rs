//! Test fixture for df_wasm_interop: string-in/string-out functions.
//! Build with `wasm-pack build --target web --out-dir pkg` (see
//! tool/build_web_fixture.sh).

use wasm_bindgen::prelude::*;

#[wasm_bindgen]
pub fn echo(input: &str) -> String {
    input.to_owned()
}

#[wasm_bindgen]
pub fn upper(input: &str) -> String {
    input.to_uppercase()
}

/// Takes `{"a": n, "b": m}` and returns `{"sum": n + m}`.
#[wasm_bindgen]
pub fn sum(input: &str) -> String {
    let v: serde_json::Value = serde_json::from_str(input).unwrap_or_default();
    let a = v["a"].as_i64().unwrap_or(0);
    let b = v["b"].as_i64().unwrap_or(0);
    serde_json::json!({ "sum": a + b }).to_string()
}

/// Returns a number, not a string, to test the error path.
#[wasm_bindgen]
pub fn not_a_string(_input: &str) -> u32 {
    42
}
