[![pub](https://img.shields.io/pub/v/df_wasm_interop.svg)](https://pub.dev/packages/df_wasm_interop)
[![tag](https://img.shields.io/badge/Tag-v0.4.0-purple?logo=github)](https://github.com/dev-cetera/df_wasm_interop/tree/v0.4.0)
[![instagram](https://img.shields.io/badge/Instagram-E4405F?logo=instagram&logoColor=white)](https://www.instagram.com/dev_cetera/)
[![license](https://img.shields.io/badge/License-MIT-blue.svg)](https://raw.githubusercontent.com/dev-cetera/df_wasm_interop/main/LICENSE)

---

<!-- BEGIN _README_CONTENT -->

## Summary

One string-in, string-out interface (`InteropModule`) for calling Rust functions from Dart and Flutter. On the web it loads a wasm-bindgen module and works with the WasmGC (`--wasm`) compiler. The library compiles on every platform, so on native (macOS, Linux, Windows, iOS, Android) you plug in your own implementation of the same interface and the rest of your app does not change.

See this [Live Example](https://dev-cetera.github.io/df_wasm_interop/). It runs some Rust functions and was compiled with the `--wasm` flag. Here is the[ Source Code](https://github.com/dev-cetera/df_wasm_interop/tree/main/hosted_example).

## Features

- **WasmGC Compatible:** Built from the ground up for `flutter build web --wasm`.
- **Minimal Boilerplate:** A single line in your `index.html` and one function call in Dart is all you need to get started.
- **Type-Safe: Encourages using dart:** js_interop's static types for robust function calls.
- **No Manual JS:** A generic, reusable loader script handles the complexities of WASM instantiation.
- **Multi-Language Support:** Works with any language that compiles to WASM and uses wasm-bindgen (e.g., Rust, C/C++ with Emscripten).

## One Interface on Every Platform

`InteropModule` is a small interface:

```dart
abstract interface class InteropModule {
  String invoke(String function, String input);
  void dispose();
  static Future<InteropModule> load({required String jsPath}); // web only
}
```

Strings go in and out; encode JSON yourself when you need structured data.

### Web: built in

Export each function from Rust with a string in and a string out:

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

### Native: bring your own implementation

This package ships no native backend. On the Dart VM and Flutter native targets, `InteropModule.load` throws an `UnsupportedError`; implement the interface yourself, for example over your own `dart:ffi` bindings, a child process or a platform channel, and choose it with a conditional import:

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

## Quick Start Guide

Follow these steps to get your WASM module running in your Flutter app.

### Step 1: Create Your WASM Module (Rust Example)

First, build your code to a WASM module. Here is a Rust example that matches the Dart API below.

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
