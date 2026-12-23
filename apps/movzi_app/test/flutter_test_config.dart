import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// On a fresh checkout the diagnostics runner captures candidates outside the
// source tree. Ordinary flutter test retains strict reference comparisons.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final directory = Platform.environment['MOVZI_GOLDEN_CANDIDATES'];
  if (directory != null && directory.isNotEmpty) {
    if (!autoUpdateGoldenFiles) {
      throw StateError('Candidate capture requires --update-goldens');
    }
    goldenFileComparator = LocalFileComparator(
      Directory(directory).absolute.uri.resolve('candidate_test.dart'),
    );
  }
  await testMain();
}
