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

// A Flutter app that loads a plain-ABI WebAssembly module from its assets and
// calls it. It runs on the web, macOS, iOS, Android, Linux and Windows with
// nothing installed: natively through the runtime bundled with
// df_wasm_interop.
//
// The module is the package's test fixture (test/fixtures/plain_echo); see
// tool/prepare.sh. Rust source: ../test/fixtures/plain_echo/src/lib.rs.

import 'dart:convert';

import 'package:df_wasm_interop/df_wasm_interop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const kModuleAsset = 'assets/plain_echo.wasm';

/// Loads the example module from the app's assets.
Future<InteropModule> loadExampleModule() async {
  final data = await rootBundle.load(kModuleAsset);
  return InteropModule.loadWasm(data.buffer.asUint8List());
}

/// Calls each example function and returns one line per call.
List<String> runExampleCalls(InteropModule module) => [
  'echo: ${module.invoke('echo', 'héllo 🌍')}',
  'upper: ${module.invoke('upper', 'straße')}',
  'sum: ${module.invoke('sum', jsonEncode({'a': 2, 'b': 40}))}',
];

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'df_wasm_interop',
      home: Scaffold(
        appBar: AppBar(title: const Text('df_wasm_interop')),
        body: const Padding(
          padding: EdgeInsets.all(16.0),
          child: ExampleResults(),
        ),
      ),
    );
  }
}

class ExampleResults extends StatelessWidget {
  const ExampleResults({super.key});

  Future<List<String>> _run() async {
    final module = await loadExampleModule();
    try {
      return runExampleCalls(module);
    } finally {
      module.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<String>>(
      future: _run(),
      builder: (context, snapshot) {
        final error = snapshot.error;
        if (error != null) {
          return Text('Error: $error');
        }
        final lines = snapshot.data;
        if (lines == null) {
          return const CircularProgressIndicator();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final line in lines) Text(line)],
        );
      },
    );
  }
}
