import 'warning_source.dart';

class DangerZone {
  final String id;

  /// Anzeigename der Quelle, z. B. 'MoWaS', 'KATWARN', 'DWD'.
  final String source;
  final List<List<double>> polygon; // [[lon, lat], ...]
  final String label;
  final WarningSeverity severity;
  final DateTime fetchedAt;

  const DangerZone({
    required this.id,
    required this.source,
    required this.polygon,
    required this.label,
    required this.fetchedAt,
    this.severity = WarningSeverity.unknown,
  });

  /// Sperrt diese Zone die Route, oder ist sie nur Anzeige?
  bool get blocksRouting => severity.blocksRouting;

  factory DangerZone.fromJson(Map<String, dynamic> json) => DangerZone(
        id: json['id'] as String,
        source: json['source'] as String,
        polygon: (json['polygon'] as List)
            .map((p) => (p as List).map((v) => (v as num).toDouble()).toList())
            .toList(),
        label: json['label'] as String,
        severity: WarningSeverity.parse(json['severity'] as String?),
        fetchedAt: DateTime.parse(json['fetchedAt'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'source': source,
        'polygon': polygon,
        'label': label,
        'severity': severity.name,
        'fetchedAt': fetchedAt.toIso8601String(),
      };
}
