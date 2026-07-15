import 'dart:math';

import '../../domain/models/bank.dart';
import 'indian_bank_registry.dart';

class BankDetector {
  const BankDetector();

  BankDetection detect(String statementText) {
    final sample = statementText.substring(0, min(statementText.length, 16000));
    final normalized = _normalize(sample);
    IndianBank? bestBank;
    var bestScore = 0.0;
    final bestEvidence = <String>[];

    for (final bank in IndianBankRegistry.banks) {
      var score = 0.0;
      final evidence = <String>[];

      for (final term in bank.detectionTerms) {
        final normalizedTerm = _normalize(term);
        final isShortExactTerm =
            normalizedTerm.length == 3 &&
            RegExp(
              '\\b${RegExp.escape(normalizedTerm)}\\b',
            ).hasMatch(normalized);
        if (normalizedTerm.length < 4 && !isShortExactTerm) continue;
        if (normalized.contains(normalizedTerm)) {
          final weight = normalizedTerm.length >= 16 ? 0.72 : 0.5;
          if (weight > score) score = weight;
          evidence.add('Name: $term');
        }
      }

      for (final prefix in bank.ifscPrefixes) {
        final match = RegExp(
          '\\b${RegExp.escape(prefix)}0[A-Z0-9]{6}\\b',
          caseSensitive: false,
        ).hasMatch(sample);
        if (match) {
          score = max(score, 0.96);
          evidence.add('IFSC prefix: $prefix');
        }
      }

      if (score > bestScore) {
        bestScore = score;
        bestBank = bank;
        bestEvidence
          ..clear()
          ..addAll(evidence);
      }
    }

    if (bestScore < 0.45) {
      return const BankDetection(bank: null, confidence: 0, evidence: []);
    }

    return BankDetection(
      bank: bestBank,
      confidence: bestScore,
      evidence: List.unmodifiable(bestEvidence),
    );
  }

  String _normalize(String value) {
    return value
        .toUpperCase()
        .replaceAll('&', ' AND ')
        .replaceAll(RegExp(r'[^A-Z0-9]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
