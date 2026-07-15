import 'package:flutter/foundation.dart';

void reportSanitizedError({
  required Object error,
  required StackTrace stackTrace,
  required String library,
  required String operation,
}) {
  FlutterError.reportError(
    FlutterErrorDetails(
      exception: _SanitizedFailure(operation, error.runtimeType.toString()),
      stack: stackTrace,
      library: library,
      context: ErrorDescription(operation),
    ),
  );
}

class _SanitizedFailure implements Exception {
  const _SanitizedFailure(this.operation, this.errorType);

  final String operation;
  final String errorType;

  @override
  String toString() => '$operation failed ($errorType)';
}
