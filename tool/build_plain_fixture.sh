#!/usr/bin/env sh
# Builds the plain-ABI test fixture (test/fixtures/plain_echo/plain_echo.wasm)
# used by the Wasmer VM tests and the `loadWasm` browser tests. Needs Rust with
# the wasm32-unknown-unknown target. The built .wasm is committed so the tests
# run without Rust; rebuild it after changing the fixture or rust/.
set -eu
cd "$(dirname "$0")/../test/fixtures/plain_echo"
cargo build --target wasm32-unknown-unknown --release
cp target/wasm32-unknown-unknown/release/plain_echo.wasm plain_echo.wasm
rm -rf target
