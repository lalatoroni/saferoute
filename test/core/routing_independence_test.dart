import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// GUARDRAILS B1: Über Straßen entscheidet kein Sprachmodell.
///
/// Routing, Grenzwahl, Warnlogik und Lagebewertung bleiben deterministischer
/// Code. Der Test schlägt fehl, sobald eine dieser Dateien ein LLM- oder
/// ML-Paket importiert — auch indirekt über ein eigenes KI-Modul unter
/// `lib/core/ai/` oder `lib/features/assistant/`.
void main() {
  const decisionFiles = [
    'lib/core/services/routing_service.dart',
    'lib/core/services/route_engine.dart',
    'lib/core/services/route_planner.dart',
    'lib/core/services/on_device_route_engine.dart',
    'lib/core/services/valhalla_protocol.dart',
    'lib/core/services/first_mile.dart',
    'lib/core/data/geo.dart',
    'lib/core/routing/routing_packages.dart',
    'lib/core/services/border_service.dart',
    'lib/core/services/warning_service.dart',
    'lib/core/services/sync_service.dart',
    'lib/core/models/warning_source.dart',
    'lib/core/models/situation_status.dart',
    'lib/core/data/dach_borders.dart',
  ];

  final forbidden = RegExp(
    r"""import\s+['"](package:(flutter_gemma|flutter_edge_ai|litert|tflite|"""
    r"""mediapipe|llama|fllama|onnxruntime|google_generative_ai|"""
    r"""firebase_vertexai|langchain)[^'"]*|[^'"]*/(ai|assistant|llm)/[^'"]*)['"]""",
  );

  test('alle geprüften Dateien existieren', () {
    for (final path in decisionFiles) {
      expect(File(path).existsSync(), isTrue, reason: path);
    }
  });

  test('Routen- und Lageentscheidungen importieren kein LLM-/ML-Paket', () {
    final offenders = <String>[];
    for (final path in decisionFiles) {
      final source = File(path).readAsStringSync();
      for (final match in forbidden.allMatches(source)) {
        offenders.add('$path: ${match.group(0)}');
      }
    }
    expect(offenders, isEmpty,
        reason: 'GUARDRAILS B1: Routenwahl bleibt deterministischer Code');
  });

  test('das Muster erkennt verbotene Importe', () {
    expect(forbidden.hasMatch("import 'package:flutter_gemma/flutter_gemma.dart';"),
        isTrue);
    expect(forbidden.hasMatch("import '../ai/route_advisor.dart';"), isTrue);
    expect(forbidden.hasMatch("import 'package:dio/dio.dart';"), isFalse);
  });
}
