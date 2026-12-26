import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Real fonts in tests: the default test font is far wider than ours, so
/// overflow checks would complain about layouts that are fine.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (family, files) in [
    ('Newsreader', ['Newsreader.ttf', 'Newsreader-Italic.ttf']),
    ('PlexMono', ['IBMPlexMono-Regular.ttf', 'IBMPlexMono-SemiBold.ttf']),
    ('VT323', ['VT323-Regular.ttf']),
  ]) {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File('assets/fonts/$f').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
  await testMain();
}
