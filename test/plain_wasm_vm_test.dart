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

// Runs the plain-ABI tests on the VM twice: in the bundled wasmi runtime
// (added by hook/build.dart; skipped with a reason if this platform's
// prebuilt is not in native/prebuilt/ yet) and in Wasmer (skipped unless
// libwasmer is in `$WASMER_DIR/lib` or `~/.wasmer/lib`).

@TestOn('vm')
library;

import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:df_wasm_interop/df_wasm_interop.dart';
import 'package:df_wasm_interop/src/prebuilt_layout.dart';
import 'package:test/test.dart';

import 'plain_abi_cases.dart';

final _fixture = File('test/$kPlainFixturePath');

/// This platform's prebuilt, as `hook/build.dart` looks for it.
File? _bundledPrebuilt() {
  final architecture = switch (Abi.current()) {
    Abi.macosArm64 || Abi.linuxArm64 || Abi.windowsArm64 => 'arm64',
    Abi.macosX64 || Abi.linuxX64 || Abi.windowsX64 => 'x64',
    _ => null,
  };
  if (architecture == null) {
    return null;
  }
  return File(bundledRuntimePath(Platform.operatingSystem, architecture));
}

String? _bundledSkipReason() {
  if (!_fixture.existsSync()) {
    return 'Fixture ${_fixture.path} is missing: run '
        '`sh tool/build_plain_fixture.sh`.';
  }
  final prebuilt = _bundledPrebuilt();
  if (prebuilt == null || !prebuilt.existsSync()) {
    return 'No bundled runtime for ${Abi.current()} yet '
        '(${prebuilt?.path ?? 'no prebuilt for this platform'}); see '
        '.github/workflows/build-native.yml.';
  }
  return null;
}

String _libraryFileName() {
  if (Platform.isMacOS) {
    return 'libwasmer.dylib';
  }
  if (Platform.isWindows) {
    return 'wasmer.dll';
  }
  return 'libwasmer.so';
}

/// The same places `loadWasm` searches when given no path.
List<String> _libraryCandidates() {
  final environment = Platform.environment;
  final fileName = _libraryFileName();
  final separator = Platform.pathSeparator;
  return [
    if (environment['WASMER_DIR'] case final dir?)
      [dir, 'lib', fileName].join(separator),
    if (environment['HOME'] case final home?)
      [home, '.wasmer', 'lib', fileName].join(separator),
    fileName,
  ];
}

/// Why the Wasmer tests cannot run here, or `null` if they can.
String? _wasmerSkipReason() {
  if (!_fixture.existsSync()) {
    return 'Fixture ${_fixture.path} is missing: run '
        '`sh tool/build_plain_fixture.sh`.';
  }
  for (final candidate in _libraryCandidates()) {
    try {
      DynamicLibrary.open(candidate);
      return null;
    } on ArgumentError {
      continue;
    }
  }
  return 'libwasmer not found (tried ${_libraryCandidates().join(', ')}). '
      'Install Wasmer to run these tests.';
}

void main() {
  final bundledSkip = _bundledSkipReason();
  final skip = _wasmerSkipReason();

  definePlainAbiTests(
    runtimeLabel: ', bundled wasmi',
    loadFixture: () => _fixture.readAsBytes(),
    load: (bytes) => InteropModule.loadWasm(bytes),
    skip: bundledSkip,
  );

  definePlainAbiTests(
    runtimeLabel: ', Wasmer',
    loadFixture: () => _fixture.readAsBytes(),
    load: (bytes) => InteropModule.loadWasm(bytes, runtime: WasmRuntime.wasmer),
    skip: skip,
  );

  group('InteropModule.loadWasm on the VM', () {
    test(
      'an explicit wasmerLibraryPath that does not load throws StateError',
      () {
        expect(
          InteropModule.loadWasm(
            _fixture.existsSync() ? _fixture.readAsBytesSync() : Uint8List(0),
            wasmerLibraryPath: 'no/such/libwasmer',
          ),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              allOf(contains('no/such/libwasmer'), contains('Install Wasmer')),
            ),
          ),
        );
      },
    );

    test(
      'an explicit wasmerLibraryPath loads the module',
      skip: skip,
      () async {
        final path = _libraryCandidates().firstWhere(
          (candidate) => File(candidate).existsSync(),
        );
        final module = await InteropModule.loadWasm(
          _fixture.readAsBytesSync(),
          wasmerLibraryPath: path,
        );
        expect(module.invoke('upper', 'native'), 'NATIVE');
        module.dispose();
      },
    );
  });
}
