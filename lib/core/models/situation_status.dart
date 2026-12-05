import 'warning_source.dart';

/// Ampelstufe der Lageanzeige (GUARDRAILS A2, A4).
enum StatusLevel {
  ok,
  caution,
  critical;

  /// Die schlechtere von zwei Stufen.
  StatusLevel worst(StatusLevel other) =>
      index >= other.index ? this : other;
}

/// Wie alt die lokal vorliegenden Warndaten sind (GUARDRAILS A2).
enum DataFreshness {
  /// Jünger als [SituationStatus.freshLimit].
  fresh,

  /// Zwischen [SituationStatus.freshLimit] und [SituationStatus.staleLimit].
  aging,

  /// Älter als [SituationStatus.staleLimit].
  stale,

  /// Es gibt überhaupt keinen Datenstand.
  none,
}

/// Eine Zeile der Lageanzeige mit ihrer Ampelstufe.
class StatusMessage {
  final String text;
  final StatusLevel level;

  const StatusMessage(this.text, this.level);
}

/// Bewertet, wie verlässlich die angezeigte Lage ist.
///
/// Reine Logik ohne Uhr- oder UI-Zugriff: [now] wird hereingereicht, damit
/// sich die Schwellen ohne echtes Warten testen lassen.
class SituationStatus {
  /// Bis hierhin gelten Daten als frisch (zwei verpasste 15-Min.-Syncs).
  static const freshLimit = Duration(minutes: 30);

  /// Ab hier gilt die Lage als möglicherweise nicht aktuell.
  /// Vorschlag aus GUARDRAILS A2 — im Verhaltenstest zu bestätigen.
  static const staleLimit = Duration(hours: 6);

  /// Ab so vielen ausgefallenen Quellen ist die Route nur noch
  /// eingeschränkt verlässlich. Vorschlag aus GUARDRAILS A4.
  static const unreliableFailedSources = 3;

  final DateTime? lastSync;
  final List<WarningSource> failedSources;
  final int totalSources;
  final DateTime now;

  SituationStatus({
    required this.lastSync,
    required this.failedSources,
    required this.now,
    int? totalSources,
  }) : totalSources = totalSources ?? WarningSource.values.length;

  Duration? get age {
    final sync = lastSync;
    return sync == null ? null : now.difference(sync);
  }

  DataFreshness get freshness {
    final a = age;
    if (a == null) return DataFreshness.none;
    if (a < freshLimit) return DataFreshness.fresh;
    if (a <= staleLimit) return DataFreshness.aging;
    return DataFreshness.stale;
  }

  bool get hasLimitedReliability =>
      failedSources.length >= unreliableFailedSources;

  StatusLevel get freshnessLevel => switch (freshness) {
        DataFreshness.fresh => StatusLevel.ok,
        DataFreshness.aging => StatusLevel.caution,
        DataFreshness.stale || DataFreshness.none => StatusLevel.critical,
      };

  StatusLevel get sourcesLevel {
    if (failedSources.isEmpty) return StatusLevel.ok;
    return hasLimitedReliability ? StatusLevel.critical : StatusLevel.caution;
  }

  /// Gesamtstufe: die schlechtere aus Datenalter und Quellenlage.
  StatusLevel get level => freshnessLevel.worst(sourcesLevel);

  /// Kurzlabel neben dem Ampelpunkt.
  String get syncLabel {
    final a = age;
    if (a == null) return 'kein Sync';
    if (a.inMinutes < 1) return 'gerade eben';
    if (a.inMinutes < 60) return 'vor ${a.inMinutes} Min.';
    if (a.inHours < 24) return 'vor ${a.inHours} Std.';
    final days = a.inDays;
    return days == 1 ? 'vor 1 Tag' : 'vor $days Tagen';
  }

  /// Warnzeilen für die Kopfzeile; leer, wenn alles in Ordnung ist.
  List<StatusMessage> get messages {
    final result = <StatusMessage>[];
    final sync = lastSync;

    switch (freshness) {
      case DataFreshness.none:
        result.add(const StatusMessage(
          'Keine Warndaten vorhanden — Lage unbekannt.',
          StatusLevel.critical,
        ));
      case DataFreshness.stale:
        result.add(StatusMessage(
          'Warndaten von ${_stamp(sync!)} — Lage evtl. nicht aktuell.',
          StatusLevel.critical,
        ));
      case DataFreshness.aging:
        result.add(StatusMessage(
          'Stand ${_stamp(sync!)} — kein frischer Abgleich.',
          StatusLevel.caution,
        ));
      case DataFreshness.fresh:
        break;
    }

    if (failedSources.isNotEmpty) {
      final names = failedSources.map((s) => s.label).join(', ');
      if (failedSources.length >= totalSources) {
        result.add(const StatusMessage(
          'Keine Warnquelle erreichbar — gespeicherte Lage, '
          'Route eingeschränkt verlässlich.',
          StatusLevel.critical,
        ));
      } else if (hasLimitedReliability) {
        result.add(StatusMessage(
          '${failedSources.length} von $totalSources Quellen nicht '
          'erreichbar ($names) — Route eingeschränkt verlässlich.',
          StatusLevel.critical,
        ));
      } else {
        result.add(StatusMessage(
          '$names nicht erreichbar — Lage unvollständig.',
          StatusLevel.caution,
        ));
      }
    }
    return result;
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  /// Uhrzeit; bei einem anderen Tag zusätzlich das Datum.
  String _stamp(DateTime t) {
    final time = '${_two(t.hour)}:${_two(t.minute)}';
    final sameDay =
        t.year == now.year && t.month == now.month && t.day == now.day;
    return sameDay ? time : '${_two(t.day)}.${_two(t.month)}. $time';
  }
}
