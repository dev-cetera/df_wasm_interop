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

// Runs the example's calls in a real app build, through the bundled runtime:
//   sh tool/prepare.sh
//   flutter test integration_test -d macos   (or an iOS simulator id)

import 'dart:convert';

import 'package:df_wasm_interop_example/main.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('loadWasm runs the bundled runtime in an app', (tester) async {
    final module = await loadExampleModule();
    expect(module.invoke('echo', 'héllo 🌍'), 'héllo 🌍');
    expect(module.invoke('upper', 'straße'), 'STRASSE');
    expect(
      jsonDecode(module.invoke('sum', jsonEncode({'a': 2, 'b': 40}))),
      {'sum': 42},
    );
    expect(runExampleCalls(module), hasLength(3));
    expect(() => module.invoke('missing', ''), throwsArgumentError);
    expect(() => module.invoke('panics', ''), throwsStateError);
    module.dispose();
    expect(() => module.invoke('echo', ''), throwsStateError);
    // Printed so a log shows which platform ran it.
    debugPrint(
      'df_wasm_interop integration test passed on $defaultTargetPlatform',
    );
  });

  testWidgets('the app shows the results', (tester) async {
    await tester.pumpWidget(const ExampleApp());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('upper: STRASSE'), findsOneWidget);
  });
}
