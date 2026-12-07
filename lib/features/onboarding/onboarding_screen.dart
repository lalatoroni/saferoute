import 'package:flutter/material.dart';
import '../map/map_screen.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  static const _teal = Color(0xFF00CFA8);
  static const _textMain = Color(0xFFE4EAF6);
  static const _bg = Color(0xFF0C0F18);
  static const _amber = Color(0xFFFFC233);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        // Scrollbar, damit drei Abschnitte auch auf kleinen Geräten und mit
        // großer Systemschrift passen.
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Spacer(),
                      const _Section(
                        title: 'Was SafeRoute über dich weiß:',
                        items: [
                          'Deinen Standort — gespeichert nur auf dem Gerät',
                          'Die Warnlage — gespeichert nur auf dem Gerät',
                        ],
                        color: _textMain,
                      ),
                      const SizedBox(height: 28),
                      // Ehrlich statt „kein Upload": Ohne On-Device-Routing
                      // muss der Start den Routing-Server erreichen
                      // (GUARDRAILS D3, D4; docs/privacy.md).
                      const _Section(
                        title: 'Was dein Gerät verlässt — ohne Namen, '
                            'ohne Konto:',
                        items: [
                          'Start und Ziel → an den Routing-Server, '
                              'solange kein Offline-Paket geladen ist',
                          'Kartenausschnitt → an den Kachelserver',
                          'Offline-Paket laden (nur auf deinen Wunsch) '
                              '→ GitHub (ohne Standort)',
                          'Abruf der Warnungen → warnung.bund.de '
                              '(ohne Standort)',
                        ],
                        color: _amber,
                      ),
                      const SizedBox(height: 28),
                      const _Section(
                        title: 'Was SafeRoute nie wissen wird:',
                        items: [
                          'Deinen Namen',
                          'Ein Konto — es gibt keins',
                          'Deine Nutzung — keine Telemetrie, keine Werbung',
                        ],
                        color: _teal,
                      ),
                      const Spacer(),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 60,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _teal,
                            foregroundColor: _bg,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                          onPressed: () => Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const MapScreen()),
                          ),
                          child: const Text('Ich bin dabei'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<String> items;
  final Color color;

  const _Section({
    required this.title,
    required this.items,
    required this.color,
  });

  static const _textMid = Color(0xFF7A8CA0);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: const TextStyle(
                color: _textMid, fontSize: 14, letterSpacing: 0.5)),
        const SizedBox(height: 12),
        ...items.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Icon(Icons.radio_button_checked,
                        color: color, size: 14),
                  ),
                  const SizedBox(width: 12),
                  // Expanded: lange Einträge umbrechen statt überzulaufen.
                  Expanded(
                    child: Text(item,
                        style: TextStyle(
                            color: color,
                            fontSize: 17,
                            fontWeight: FontWeight.w500)),
                  ),
                ],
              ),
            )),
      ],
    );
  }
}
