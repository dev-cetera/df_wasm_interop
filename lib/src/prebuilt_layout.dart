//.title
// ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓
//
// Copyright © dev-cetera.com & contributors.
//
// The use of this source code is governed by an MIT-style license described in
// the LICENSE file located in this project's root directory.
//
// See: https://opensource.org/license/mit
//
// ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓
//.title~

/// Where the prebuilt bundled runtime libraries live in this package, shared
/// by `hook/build.dart` (which adds them as code assets) and the native
/// loader (which names a missing one in its error). Plain strings only, so
/// both sides can import it.
library;

/// The code asset's name; its id is `package:df_wasm_interop/<this>`.
const kBundledRuntimeAssetName = 'df_wasm_runtime';

/// The prebuilt libraries' folder, relative to the package root.
const kPrebuiltFolder = 'native/prebuilt';

/// The library file name for an operating system named as in
/// `package:code_assets` (`android`, `ios`, `linux`, `macos`, `windows`).
String bundledRuntimeFileName(String os) => switch (os) {
  'macos' || 'ios' => 'lib$kBundledRuntimeAssetName.dylib',
  'windows' => '$kBundledRuntimeAssetName.dll',
  _ => 'lib$kBundledRuntimeAssetName.so',
};

/// The prebuilt's path relative to the package root, for an operating system
/// and architecture named as in `package:code_assets` (`arm`, `arm64`,
/// `x64`, ...). [simulator] picks the iOS simulator build.
String bundledRuntimePath(
  String os,
  String architecture, {
  bool simulator = false,
}) =>
    '$kPrebuiltFolder/${os}_$architecture${simulator ? '_simulator' : ''}/'
    '${bundledRuntimeFileName(os)}';
