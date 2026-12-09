#!/usr/bin/env sh
# Builds the wasm-bindgen test fixture used by `dart test -p chrome`.
# Run from the package root. Output (test/fixtures/echo/pkg) is gitignored.
set -eu
cd "$(dirname "$0")/../test/fixtures/echo"
wasm-pack build --target web --out-dir pkg --no-typescript
rm -rf target
