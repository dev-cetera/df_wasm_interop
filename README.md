[![pub](https://img.shields.io/pub/v/df_wasm_interop.svg)](https://pub.dev/packages/df_wasm_interop)
[![tag](https://img.shields.io/badge/Tag-v0.4.0-purple?logo=github)](https://github.com/dev-cetera/df_wasm_interop/tree/v0.4.0)
[![instagram](https://img.shields.io/badge/Instagram-E4405F?logo=instagram&logoColor=white)](https://www.instagram.com/dev_cetera/)
[![license](https://img.shields.io/badge/License-MIT-blue.svg)](https://raw.githubusercontent.com/dev-cetera/df_wasm_interop/main/LICENSE)

---

<!-- BEGIN _README_CONTENT -->

## Summary

**Add `df_wasm_interop` to your `pubspec.yaml` and WebAssembly works on every platform:** web, macOS, iOS, Android, Linux and Windows, with nothing to install and no download at build time.

```yaml
dependencies:
  df_wasm_interop: ^0.5.0
```

```dart
final module = await InteropModule.loadWasm(wasmBytes);
print(module.invoke('greet', 'Dart')); // Hello, Dart!
```

One string-in, string-out interface (`InteropModule`) calls a WebAssembly module from Dart and Flutter. The module can be written in any language that compiles to a plain `.wasm` file (Rust, C, C++, Zig and others); the package only sees the `.wasm`. The same file runs in the browser's own engine and, natively, in the [wasmi](https://github.com/wasmi-labs/wasmi) interpreter that ships inside this package as a prebuilt library; see [Plain ABI: one .wasm everywhere](#plain-abi-one-wasm-everywhere). For heavy work on desktop you can opt into [Wasmer](https://wasmer.io) instead. The original wasm-bindgen loader still works on the web, including with the WasmGC (`--wasm`) compiler, and you can plug in your own implementation of the same interface.

See this [Live Example](https://dev-cetera.github.io/df_wasm_interop/). It calls a WebAssembly module (written in Rust) from a Flutter app compiled with the `--wasm` flag. Here is the[ Source Code](https://github.com/dev-cetera/df_wasm_interop/tree/main/hosted_example).

## Features

- **Zero Setup Everywhere:** `InteropModule.loadWasm` runs one plain `.wasm` file on the web and natively on macOS, iOS, Android, Linux and Windows through a bundled interpreter. Nothing to install.
- **WasmGC Compatible:** Built from the ground up for `flutter build web --wasm`.
- **Minimal Boilerplate:** A single line in your `index.html` and one function call in Dart is all you need to get started.
- **Type-Safe: Encourages using dart:** js_interop's static types for robust function calls.
- **No Manual JS:** A generic, reusable loader script handles the complexities of WASM instantiation.
- **Any Source Language:** `loadWasm` takes any `.wasm` module that follows the [plain ABI](#the-abi), whatever language it was written in. The older web-only loader takes wasm-bindgen output, which comes from Rust.

## One Interface on Every Platform

`InteropModule` is a small interface:

```dart
abstract interface class InteropModule {
  String invoke(String function, String input);
  void dispose();
  static Future<InteropModule> load({required String jsPath}); // web only
  static Future<InteropModule> loadWasm(
    Uint8List bytes, {
    WasmRuntime runtime = WasmRuntime.bundled,
    String? wasmerLibraryPath,
  }); // web, macOS, iOS, Android, Linux, Windows
}
```

Strings go in and out; encode JSON yourself when you need structured data.

### Web: wasm-bindgen modules

`InteropModule.load` takes a module built with wasm-bindgen, Rust's tool for JavaScript bindings. Export each function with a string in and a string out:

```rust
use wasm_bindgen::prelude::*;

#[wasm_bindgen]
pub fn greet(input: &str) -> String {
    format!("Hello, {input}!")
}
```

Build it with `wasm-pack build --target web`, add `loader.js` to your `index.html` (Step 3 below), then:

```dart
final module = await InteropModule.load(jsPath: 'assets/my_module/my_module.js');
print(module.invoke('greet', 'Dart')); // Hello, Dart!
```

`invoke` throws an `ArgumentError` when the module has no function with that name and a `StateError` when the function does not return a string or the module was disposed.

### Native: plain ABI or your own implementation

On the Dart VM and Flutter native targets, `InteropModule.load` (wasm-bindgen) throws an `UnsupportedError`. Use `InteropModule.loadWasm` with a plain-ABI module (see [Plain ABI: one .wasm everywhere](#plain-abi-one-wasm-everywhere)), or implement the interface yourself, for example over your own `dart:ffi` bindings, a child process or a platform channel, and choose it with a conditional import:

```dart
// my_module.dart
import 'package:df_wasm_interop/df_wasm_interop.dart';

import 'my_module_native.dart' if (dart.library.js_interop) 'my_module_web.dart';

Future<InteropModule> loadMyModule() => loadPlatformModule();
```

```dart
// my_module_web.dart
import 'package:df_wasm_interop/df_wasm_interop.dart';

Future<InteropModule> loadPlatformModule() =>
    InteropModule.load(jsPath: 'assets/my_module/my_module.js');
```

```dart
// my_module_native.dart (illustration: a command-line tool that takes the
// function name and input as arguments and prints the result)
import 'dart:io';

import 'package:df_wasm_interop/df_wasm_interop.dart';

Future<InteropModule> loadPlatformModule() async => ProcessModule('my_tool');

final class ProcessModule implements InteropModule {
  ProcessModule(this.executable);

  final String executable;

  @override
  String invoke(String function, String input) {
    final result = Process.runSync(executable, [function, input]);
    if (result.exitCode != 0) {
      throw ArgumentError.value(function, 'function', '${result.stderr}');
    }
    return (result.stdout as String).trimRight();
  }

  @override
  void dispose() {}
}
```

Your app then calls `loadMyModule()` and `invoke` the same way everywhere.

The older `WasmModule.initialize` API below still works on the web. On other platforms it throws an `UnsupportedError`, and `isLoaderScriptPresent()` returns `false`.

## Plain ABI: one .wasm everywhere

`InteropModule.loadWasm` runs one `.wasm` file on every platform: in the browser through the WebAssembly JS API (no wasm-bindgen glue, no `loader.js`), and natively through the standard WebAssembly C API (`wasm.h`) over `dart:ffi`, served by the bundled wasmi interpreter or, if you ask for it, by Wasmer. The module must follow the plain ABI below. (Native runtimes cannot run wasm-bindgen output, which needs JavaScript glue, so this is a separate format.)

### The ABI

A `wasm32-unknown-unknown` module with **no imports** that exports:

| Export | Signature | Meaning |
| --- | --- | --- |
| `memory` | memory | The module's linear memory. |
| `df_alloc` | `(len: i32) -> i32` | Allocates `len` bytes and returns the pointer. |
| `df_free` | `(ptr: i32, len: i32)` | Frees `len` bytes at `ptr`, given by `df_alloc` or returned by a call. |
| each callable `name` | `(ptr: i32, len: i32) -> i64` | Reads UTF-8 input at `ptr`/`len`; returns `(out_ptr << 32) \| out_len` for a UTF-8 result allocated in the module. |

One call to `invoke(name, input)`:

1. The host encodes `input` as UTF-8, calls `df_alloc(len)` and writes the bytes at the returned pointer.
2. The host calls `name(ptr, len)`.
3. The host frees the input with `df_free(ptr, len)`.
4. The host splits the `i64` result into `out_ptr` (high 32 bits) and `out_len` (low 32 bits), copies the bytes (reading memory afresh, since it may have grown), then frees them with `df_free(out_ptr, out_len)` and decodes them as UTF-8.

Pointers and lengths are unsigned 32-bit values carried in `i32`s. A zero length may come with any pointer: its bytes are never read, and `df_free` must treat it as a no-op (the host still calls it). If a call traps, the host does not free its input, since the module's state is then undefined; dispose of the module and load it again.

### Writing a module

Any language works if it can build a `wasm32` module with no imports and the exports above. The package ships a helper for Rust; in another language, write `df_alloc`, `df_free` and each export by hand following the table.

#### In Rust

Copy [`rust/df_wasm_interop_abi.rs`](https://github.com/dev-cetera/df_wasm_interop/blob/main/rust/df_wasm_interop_abi.rs) into your crate's `src/` folder, keeping its file name. It provides `df_alloc`, `df_free` and a `df_export!` macro that wraps any `fn(&str) -> String`:

```rust
// src/lib.rs
mod df_wasm_interop_abi;

fn greet(input: &str) -> String {
    format!("Hello, {input}!")
}

df_export!(greet);
```

```toml
# Cargo.toml
[package]
name = "my_module"
version = "0.1.0"
edition = "2024"

[lib]
crate-type = ["cdylib"]

[profile.release]
opt-level = "s"
lto = true
panic = "abort" # a panic becomes a trap, which Dart sees as a StateError
strip = true
```

```sh
rustup target add wasm32-unknown-unknown
cargo build --target wasm32-unknown-unknown --release
# -> target/wasm32-unknown-unknown/release/my_module.wasm
```

The helper uses `unsafe` (raw allocation and reading the host's bytes) and `#[unsafe(no_mangle)]` / `#[unsafe(export_name = ...)]`, the Rust 2024 edition spelling. On edition 2021, change those to `#[no_mangle]` and `#[export_name = ...]`. Do not use wasm-bindgen or WASI in this crate: the module must have no imports.

### Calling it from Dart

```dart
final bytes = ...; // the .wasm file's bytes: an asset, a fetch or a file
final module = await InteropModule.loadWasm(bytes);
print(module.invoke('greet', 'Dart')); // Hello, Dart!
module.dispose();
```

For example, on the web: `(await http.get(Uri.parse('assets/my_module.wasm'))).bodyBytes`; in Flutter: `(await rootBundle.load('assets/my_module.wasm')).buffer.asUint8List()`; in a Dart CLI: `File('my_module.wasm').readAsBytesSync()`.

`invoke` throws an `ArgumentError` for a function the module does not export with the `(i32, i32) -> i64` signature, and a `StateError` after `dispose`, when the function traps (for example a panic or an `unreachable` instruction) or when it returns invalid UTF-8. `loadWasm` throws an `ArgumentError` for bytes that are not a WebAssembly module, a module that needs imports (naming them) or one without the plain-ABI exports.

On the web, a trap is caught in a one-line JavaScript wrapper made with `new Function`, because WebAssembly code (including Dart compiled with dart2wasm) cannot catch a trap itself. If your page's Content Security Policy forbids `'unsafe-eval'`, calls go direct instead: traps still become `StateError`s with dart2js, but stop the program with dart2wasm.

### Platforms

| Platform | Runs in | Setup |
| --- | --- | --- |
| Web (dart2js and dart2wasm) | The browser's WebAssembly engine | None |
| macOS (arm64, x64) | Bundled wasmi interpreter | None |
| iOS (device arm64; simulator arm64, x64) | Bundled wasmi interpreter (no JIT needed, so App Store safe) | None |
| Android (arm64-v8a, armeabi-v7a, x86_64) | Bundled wasmi interpreter (16 KB page aligned) | None |
| Linux (x64, arm64) | Bundled wasmi interpreter | None |
| Windows (x64, arm64) | Bundled wasmi interpreter | None |
| macOS, Linux, Windows, opt-in | Wasmer (compiles to machine code: faster for heavy work) | Install Wasmer |

Tested: web, macOS, the iOS simulator and an Android APK build. Linux and Windows use the same code and their prebuilts come from a CI workflow.

The bundled runtime is a code asset: the package's build hook (`hook/build.dart`) picks the prebuilt library for the platform and architecture being built, and Dart and Flutter bundle it like any native library (a framework on Apple platforms, a `.so` in the APK). It adds about **1.2 MB per architecture** to an app (0.9 MB for Android armeabi-v7a), for example about 3.5 MB to an APK with all three Android ABIs (Android stores native libraries uncompressed so it can load them in place), while from an app bundle each device downloads only its own ABI.

If a build has no bundled runtime for its platform, `loadWasm` throws a `StateError` naming the missing file; you can still use Wasmer there.

### Optional: Wasmer for speed (desktop)

wasmi is an interpreter. For heavy work on desktop you can run the same module in Wasmer, which compiles WebAssembly to machine code:

```dart
final module = await InteropModule.loadWasm(bytes, runtime: WasmRuntime.wasmer);
// or, with a library you ship yourself:
final module = await InteropModule.loadWasm(bytes, wasmerLibraryPath: '/path/to/libwasmer.dylib');
```

Install Wasmer (see [docs.wasmer.io/install](https://docs.wasmer.io/install)) with `curl https://get.wasmer.io -sSfL | sh`. `loadWasm` looks for its library in this order: `wasmerLibraryPath` if you pass it (which also selects Wasmer); `$WASMER_DIR/lib/libwasmer.dylib` (macOS), `libwasmer.so` (Linux) or `wasmer.dll` (Windows); the same file in `~/.wasmer/lib`; then the bare file name, for the operating system's search. If none loads, it throws a `StateError` that lists what it tried.

### Rebuilding the bundled runtime

The prebuilt libraries live in `native/prebuilt/<os>_<arch>[_simulator]/`, built from the small `native/` crate, which re-exports `wasmi_c_api_impl` (pinned in `native/Cargo.toml`). `native/prebuilt/MANIFEST.json` records the wasmi version and each file's SHA-256.

- Apple and Android, on a Mac with the Rust targets and Android NDK r28 or later: `bash tool/build_native.sh`.
- Linux and Windows: run the **Build native runtime** workflow (`.github/workflows/build-native.yml`) on GitHub, put each artifact's file in `native/prebuilt/<artifact name>/`, then `bash tool/build_native.sh --manifest-only`.

## Quick Start Guide (wasm-bindgen, web only)

Follow these steps to get your WASM module running in your Flutter app.

### Step 1: Create Your WASM Module with wasm-bindgen

wasm-bindgen is a Rust tool, so this loader takes modules written in Rust. Here is an example that matches the Dart API below.

`Cargo.toml`

Make sure you have `wasm-bindgen` as a dependency and the `cdylib` crate-type.

```toml
[package]
name = "my_module"
version = "0.1.0"
edition = "2021"

[lib]
crate-type = ["cdylib"]

[dependencies]
wasm-bindgen = "0.2"
```

`src/lib.rs`

Annotate any function you want to call from Dart with `#[wasm_bindgen]`.

```rust
use wasm_bindgen::prelude::*;

#[wasm_bindgen]
pub fn add(a: i32, b: i32) -> i32 {
    a + b
}

#[wasm_bindgen]
pub fn is_answer_forty_two(x: i32) -> bool {
    x == 42
}
```

### Build the Module

Run `wasm-pack` to compile the code. This will create a pkg directory.

```sh
wasm-pack build --target web
```

### Step 2: Add Assets to Your Flutter Project

Copy the generated pkg directory into your Flutter project's `web/assets/` folder.

Your final file structure should look like this:

```
flutter_project/
└── web/
    ├── assets/
    │   └── my_module/
    │       ├── my_module.js
    │       └── my_module_bg.wasm
    ├── index.html
    └── loader.js <------ OPTIONAL
```

Or in Flutter, define the assets path in your `pubspec.yaml`:

```yaml
flutter:
  assets:
    - my_module/
```

### Step 3: Setup `index.html`

You must include the `loader.js` script to handle the WASM initialization.

### Option A

Add the following `<script>` tag to your `web/index.html` file:

```html
<head>
  <!-- ... -->
  <script src="https://cdn.jsdelivr.net/gh/dev-cetera/df_wasm_interop@v0.1.2/web/loader.js"></script>
</head>
```

### Option B

1. Create a new file in your Flutter project at `web/loader.js` and paste the contents of the loader script into it. You can find the official loader script here: [loader.js on GitHub](https://github.com/dev-cetera/df_wasm_interop/blob/v0.1.2/web/loader.js)

2. Add the following `<script>` tag to your `web/index.html` file:

```html
<head>
  <!-- ... -->
  <script src="loader.js"></script>
</head>
```

### Step 4: Use it in Dart

#### A. Craete a Type-Safe Wrapper

This file translates your WASM functions into a clean Dart API.

```dart
// ignore_for_file: non_constant_identifier_names

import 'dart:js_interop';

@JS()
@staticInterop
class MyModule {} // leave it blank

extension MyModuleExtension on MyWasmApi {
  external int add(int a, int b);

  @protected // hide "is_answer_forty_two" from the developer
  external bool is_answer_forty_two(int x); // make sure the function signatures match exactly!

  bool isAnswerFortyTwo(int x) => is_answer_forty_two(x); // rename is_answer_forty_two
}
```

#### B. Initialize and Call from your App

```dart
MyWasmApi createMyWasmApi() {
  final module = await WasmModule.initialize(jsPath: 'assets/my_module/my_module.js');
  return module.instance as MyWasmApi;
}

void main() async {
  final api = await createMyWasmApi();
  print(api.add(1, 2));
  print(api.isAnswerFortyTwo(42));

  runApp(MyApp());
}
```

<!-- END _README_CONTENT -->

---

🔍 For more information, refer to the [API reference](https://pub.dev/documentation/df_wasm_interop/).

---

## 💬 Contributing and Discussions

This is an open-source project, and we warmly welcome contributions from everyone, regardless of experience level. Whether you're a seasoned developer or just starting out, contributing to this project is a fantastic way to learn, share your knowledge, and make a meaningful impact on the community.

### ☝️ Ways you can contribute

- **Raise a ticket:** Open an issue on the [GitHub repository](https://github.com/dev-cetera/df_wasm_interop/issues) for questions, bugs and feature requests.
- **Get in touch:** Email [hello@robertsolves.com.au](mailto:hello@robertsolves.com.au) if you would like to contribute or collaborate.
- **Share your ideas:** Every perspective matters, and your ideas can spark innovation.
- **Help others:** Engage with other users by offering advice, solutions, or troubleshooting assistance.
- **Report bugs:** Help us identify and fix issues to make the project more robust.
- **Suggest improvements or new features:** Your ideas can help shape the future of the project.
- **Help clarify documentation:** Good documentation is key to accessibility. You can make it easier for others to get started by improving or expanding our documentation.
- **Write articles:** Share your knowledge by writing tutorials, guides, or blog posts about your experiences with the project. It's a great way to contribute and help others learn.

No matter how you choose to contribute, your involvement is greatly appreciated and valued!

## 👤 Author & Contact

- Website: [robertsolves.com.au](https://robertsolves.com.au)
- Organization: [dev-cetera.com](https://dev-cetera.com)
- Email: [robert@dev-cetera.com](mailto:robert@dev-cetera.com) or [hello@robertsolves.com.au](mailto:hello@robertsolves.com.au)

## LICENSE

This project is released under the [MIT License](https://raw.githubusercontent.com/dev-cetera/df_wasm_interop/main/LICENSE). See [LICENSE](https://raw.githubusercontent.com/dev-cetera/df_wasm_interop/main/LICENSE) for more information.
