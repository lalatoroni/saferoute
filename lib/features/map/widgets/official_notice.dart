import 'package:flutter/material.dart';

/// Dauerhafter Hinweis, dass amtliche Anweisungen Vorrang haben
/// (GUARDRAILS A1). Bewusst ohne Schließen-Knopf.
class OfficialNotice extends StatelessWidget {
  static const text =
      'Folge amtlichen Anweisungen. Diese Route ist eine Hilfe, '
      'keine Garantie.';

  const OfficialNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, size: 16, color: Color(0xFF7A8CA0)),
        SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: Color(0xFF7A8CA0), fontSize: 13),
          ),
        ),
      ],
    );
  }
}
