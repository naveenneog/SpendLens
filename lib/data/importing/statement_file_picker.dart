import 'package:flutter/services.dart';

class PickedStatementFile {
  const PickedStatementFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

abstract interface class StatementFilePicker {
  Future<PickedStatementFile?> pickPdf();
}

class NativeStatementFilePicker implements StatementFilePicker {
  const NativeStatementFilePicker();

  static const _channel = MethodChannel(
    'com.naveenneog.spendlens/document_picker',
  );

  @override
  Future<PickedStatementFile?> pickPdf() async {
    try {
      final result = await _channel.invokeMapMethod<String, Object?>('pickPdf');
      if (result == null) return null;
      final name = result['name'];
      final bytes = result['bytes'];
      if (name is! String || bytes is! Uint8List) {
        throw StateError('The selected PDF could not be read.');
      }
      return PickedStatementFile(name: name, bytes: bytes);
    } on MissingPluginException {
      throw StateError('PDF selection is unavailable on this platform.');
    } on PlatformException catch (error) {
      throw StateError(error.message ?? 'The selected PDF could not be read.');
    }
  }
}
