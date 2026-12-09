#!/usr/bin/env bash
# Builds the bundled WebAssembly runtime (native/, the wasmi interpreter's
# wasm-c-api) for the Apple and Android targets and copies each library to
# native/prebuilt/<os>_<arch>[_simulator]/, then rewrites
# native/prebuilt/MANIFEST.json.
#
# Linux and Windows libraries come from .github/workflows/build-native.yml
# (run it on GitHub and copy its artifacts into native/prebuilt/), then run
# `sh tool/build_native.sh --manifest-only` to refresh the manifest.
#
# Needs: macOS with Xcode, rustup targets aarch64-apple-darwin,
# x86_64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim,
# x86_64-apple-ios, aarch64-linux-android, armv7-linux-androideabi,
# x86_64-linux-android, and Android NDK r28+ (ANDROID_NDK_HOME, or the
# default below).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NATIVE="$ROOT/native"
PREBUILT="$NATIVE/prebuilt"
NAME=df_wasm_runtime
IOS_MIN=13.0
MACOS_MIN=10.15
ANDROID_API=21
NDK="${ANDROID_NDK_HOME:-$HOME/Library/Android/sdk/ndk/28.2.13676358}"
NDK_BIN="$NDK/toolchains/llvm/prebuilt/darwin-x86_64/bin"

build() { # <rust target> <prebuilt folder> <file name> [extra RUSTFLAGS]
  local target="$1" folder="$2" file="$3" flags="${4:-}"
  echo "==> $target -> $folder/$file"
  (cd "$NATIVE" && RUSTFLAGS="$flags" cargo build --release --target "$target")
  mkdir -p "$PREBUILT/$folder"
  cp "$NATIVE/target/$target/release/$file" "$PREBUILT/$folder/$file"
}

apple() { # <rust target> <folder>
  # Room in the header so Dart and Flutter can rewrite the install name when
  # they bundle the library.
  build "$1" "$2" "lib$NAME.dylib" \
    "-C link-arg=-Wl,-install_name,@rpath/lib$NAME.dylib -C link-arg=-Wl,-headerpad_max_install_names"
}

android() { # <rust target> <clang prefix> <folder>
  local target="$1" clang="$NDK_BIN/$2$ANDROID_API-clang"
  local upper
  upper="$(echo "$target" | tr '[:lower:]-' '[:upper:]_')"
  export "CARGO_TARGET_${upper}_LINKER=$clang"
  export "CC_${target//-/_}=$clang"
  export "AR_${target//-/_}=$NDK_BIN/llvm-ar"
  # 16 KB pages, as Google Play requires for Android 15+ devices.
  build "$target" "$3" "lib$NAME.so" "-C link-arg=-Wl,-z,max-page-size=16384"
}

manifest() {
  local wasmi
  wasmi="$(sed -n 's/^wasmi_c_api_impl = "=\(.*\)"/\1/p' "$NATIVE/Cargo.toml")"
  {
    echo '{'
    echo "  \"wasmi_c_api_impl\": \"$wasmi\","
    echo '  "files": {'
    local first=1
    while IFS= read -r path; do
      local rel="${path#"$PREBUILT/"}"
      local sum
      sum="$(shasum -a 256 "$path" | cut -d' ' -f1)"
      [ $first -eq 1 ] || echo ','
      first=0
      printf '    "%s": "%s"' "$rel" "$sum"
    done < <(find "$PREBUILT" -type f ! -name MANIFEST.json | LC_ALL=C sort)
    echo
    echo '  }'
    echo '}'
  } > "$PREBUILT/MANIFEST.json"
  echo "==> wrote $PREBUILT/MANIFEST.json"
}

if [ "${1:-}" != "--manifest-only" ]; then
  export MACOSX_DEPLOYMENT_TARGET=$MACOS_MIN
  export IPHONEOS_DEPLOYMENT_TARGET=$IOS_MIN
  apple aarch64-apple-darwin macos_arm64
  apple x86_64-apple-darwin macos_x64
  apple aarch64-apple-ios ios_arm64
  apple aarch64-apple-ios-sim ios_arm64_simulator
  apple x86_64-apple-ios ios_x64_simulator
  android aarch64-linux-android aarch64-linux-android android_arm64
  android armv7-linux-androideabi armv7a-linux-androideabi android_arm
  android x86_64-linux-android x86_64-linux-android android_x64
  rm -rf "$NATIVE/target"
fi
manifest
