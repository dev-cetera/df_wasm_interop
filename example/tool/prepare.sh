#!/usr/bin/env sh
# Prepares the example app: copies the package's plain-ABI test module into
# assets/ and generates the platform folders (not committed, to keep the
# published package small). Run from anywhere.
set -eu
cd "$(dirname "$0")/.."
mkdir -p assets
cp ../test/fixtures/plain_echo/plain_echo.wasm assets/plain_echo.wasm
flutter create --no-pub --project-name df_wasm_interop_example \
  --org com.devcetera --platforms=android,ios,linux,macos,web,windows .
# flutter create adds a widget test for its counter template; this app has
# its own integration test instead.
rm -f test/widget_test.dart
flutter pub get
