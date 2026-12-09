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

// Adds the bundled WebAssembly runtime (wasmi's wasm-c-api, prebuilt in
// native/prebuilt/) as a code asset for the target being built, so
// `InteropModule.loadWasm` works natively with nothing installed. Nothing is
// downloaded or compiled: the libraries ship inside the package.

import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

import 'package:df_wasm_interop/src/prebuilt_layout.dart';

void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) {
      return;
    }
    final code = input.config.code;
    final os = code.targetOS;
    final simulator =
        os == OS.iOS && code.iOS.targetSdk == IOSSdk.iPhoneSimulator;
    final relativePath = bundledRuntimePath(
      os.name,
      code.targetArchitecture.name,
      simulator: simulator,
    );
    final file = input.packageRoot.resolve(relativePath);
    if (!File.fromUri(file).existsSync()) {
      // Not fatal, so builds for platforms without a prebuilt (and CI before
      // the Linux and Windows libraries are added) still work: loadWasm then
      // throws a StateError naming this file, and Wasmer remains available.
      stderr.writeln(
        'df_wasm_interop: no bundled WebAssembly runtime for '
        '${os.name}/${code.targetArchitecture.name}: $relativePath is '
        'missing. InteropModule.loadWasm will need Wasmer on this target.',
      );
      return;
    }
    output.assets.code.add(
      CodeAsset(
        package: input.packageName,
        name: kBundledRuntimeAssetName,
        linkMode: DynamicLoadingBundled(),
        file: file,
      ),
    );
  });
}
