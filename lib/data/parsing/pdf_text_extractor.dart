import 'package:flutter/services.dart';

enum PdfExtractionFailure {
  passwordRequired,
  imageOnly,
  unreadable,
  fileTooLarge,
  unavailable,
}

class PdfExtractionException implements Exception {
  const PdfExtractionException(this.failure, this.message);

  final PdfExtractionFailure failure;
  final String message;

  @override
  String toString() => message;
}

abstract interface class PdfTextExtractor {
  Future<String> extract(Uint8List bytes, {String? password});
}

class NativePdfTextExtractor implements PdfTextExtractor {
  const NativePdfTextExtractor();

  static const _channel = MethodChannel('com.naveenneog.spendlens/pdf_text');
  static const maxFileBytes = 25 * 1024 * 1024;

  @override
  Future<String> extract(Uint8List bytes, {String? password}) async {
    if (bytes.length > maxFileBytes) {
      throw const PdfExtractionException(
        PdfExtractionFailure.fileTooLarge,
        'This PDF is larger than 25 MB. Export a smaller statement period.',
      );
    }

    try {
      final text = await _channel.invokeMethod<String>('extractText', {
        'bytes': bytes,
        'password': password,
      });
      if (text == null || text.trim().length < 40) {
        throw const PdfExtractionException(
          PdfExtractionFailure.imageOnly,
          'No selectable text was found. This may be a scanned statement.',
        );
      }
      return text;
    } on MissingPluginException {
      throw const PdfExtractionException(
        PdfExtractionFailure.unavailable,
        'PDF extraction is not available on this platform.',
      );
    } on PlatformException catch (error) {
      final failure = switch (error.code) {
        'PASSWORD_REQUIRED' => PdfExtractionFailure.passwordRequired,
        'IMAGE_ONLY' => PdfExtractionFailure.imageOnly,
        _ => PdfExtractionFailure.unreadable,
      };
      throw PdfExtractionException(
        failure,
        error.message ?? 'The PDF could not be read.',
      );
    }
  }
}
