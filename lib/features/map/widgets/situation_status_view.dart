import 'package:flutter/material.dart';

import '../../../core/models/situation_status.dart';

/// Ampelfarben der Lageanzeige, kontrastreich auf dunklem Grund.
Color statusColor(StatusLevel level) => switch (level) {
      StatusLevel.ok => const Color(0xFF00CFA8),
      StatusLevel.caution => const Color(0xFFFFC233),
      StatusLevel.critical => const Color(0xFFFF4D4D),
    };

/// Ampelpunkt plus Alter der Warndaten (GUARDRAILS A2).
class SyncIndicator extends StatelessWidget {
  final SituationStatus status;

  const SyncIndicator({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          key: const Key('sync-dot'),
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: statusColor(status.level),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          status.syncLabel,
          style: const TextStyle(
            color: Color(0xFF7A8CA0),
            fontSize: 14,
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }
}

/// Warnzeilen zu Datenalter und Quellenausfall (GUARDRAILS A2, A4).
/// Zeigt nichts, solange die Lage frisch und vollständig ist.
class SituationMessages extends StatelessWidget {
  final SituationStatus status;

  const SituationMessages({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final messages = status.messages;
    if (messages.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final message in messages)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              message.text,
              style: TextStyle(
                color: statusColor(message.level),
                fontSize: 13,
                fontWeight: message.level == StatusLevel.critical
                    ? FontWeight.w700
                    : FontWeight.w400,
              ),
            ),
          ),
      ],
    );
  }
}
