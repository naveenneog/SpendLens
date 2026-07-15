import 'dart:io';

import 'package:flutter/services.dart';

abstract final class NativeBackupExcluder {
  static const _channel = MethodChannel(
    'com.naveenneog.spendlens/storage_privacy',
  );

  static Future<void> excludeDatabasePath(String databasePath) async {
    if (!Platform.isIOS) return;
    try {
      await _channel.invokeMethod<void>('excludeDatabaseFromBackup', {
        'path': databasePath,
      });
    } on PlatformException catch (error) {
      throw StateError(
        error.message ??
            'The local database could not be excluded from backup.',
      );
    }
  }
}
