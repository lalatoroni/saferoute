import 'package:flutter/material.dart';

import '../../../core/data/dach_borders.dart';
import '../../../core/services/border_service.dart';

/// Auswahl des Grenzübergangs (GUARDRAILS A9).
///
/// Der automatisch ermittelte Übergang ist nur ein Vorschlag. Die Liste
/// zeigt die nächsten Übergänge nach Luftlinie, und der Hinweis sagt offen,
/// dass Übergänge geschlossen sein können.
class DestinationPicker extends StatelessWidget {
  static const closedHint =
      'Grenzübergänge können kurzfristig geschlossen oder überlastet sein. '
      'Amtliche Hinweise und Anweisungen vor Ort haben Vorrang.';

  /// So viele Übergänge zeigt die Liste höchstens.
  static const maxOptions = 8;

  final List<BorderCrossing> options;
  final BorderCrossing? selected;
  final ValueChanged<BorderCrossing> onSelected;

  const DestinationPicker({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final shown = options.take(maxOptions).toList();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'ZIEL WÄHLEN',
              style: TextStyle(
                color: Color(0xFFE4EAF6),
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              closedHint,
              style: TextStyle(color: Color(0xFFFFC233), fontSize: 13),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final crossing in shown)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        crossing.name,
                        style: const TextStyle(color: Color(0xFFE4EAF6)),
                      ),
                      subtitle: Text(
                        '${countryNames[crossing.country] ?? crossing.country}'
                        ' · ${crossing.distanceKm.round()} km Luftlinie',
                        style: const TextStyle(color: Color(0xFF7A8CA0)),
                      ),
                      trailing: crossing.name == selected?.name
                          ? const Icon(Icons.check, color: Color(0xFF00CFA8))
                          : null,
                      onTap: () => onSelected(crossing),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
