import 'package:dio/dio.dart';

import '../data/tile_source.dart';
import '../routing/routing_manifest.dart';
import '../services/routing_service.dart';

/// Host-Allowlist für alle Netzwerkzugriffe der App (GUARDRAILS D2).
///
/// SafeRoute spricht nur mit wenigen, bekannten Servern: dem
/// Warn-Aggregator des Bundes, dem konfigurierten Routing-Server, dem
/// konfigurierten Kachelserver und GitHub-Releases für die Routing-Pakete. Alles andere wird blockiert, bevor eine
/// Verbindung entsteht — so kann kein späteres Paket oder kein Tippfehler
/// unbemerkt Standortdaten an einen fremden Host schicken.
class NetworkPolicy {
  /// Warn-Aggregator des BBK (`warnung.bund.de/api31`).
  static const warningHost = 'warnung.bund.de';

  /// GitHub leitet Release-Downloads auf diese Hosts weiter (Routing-Pakete,
  /// Issue #17). Sie sehen die IP-Adresse, aber keinen Standort.
  static const releaseAssetHosts = {
    'release-assets.githubusercontent.com',
    'objects.githubusercontent.com',
  };

  /// Nur für Entwicklung: lokale Server dürfen ohne HTTPS laufen.
  /// `10.0.2.2` ist der Host-Rechner aus Sicht des Android-Emulators.
  static const loopbackHosts = {'localhost', '127.0.0.1', '::1', '10.0.2.2'};

  final Set<String> allowedHosts;

  NetworkPolicy(Set<String> hosts)
      : allowedHosts = hosts.map((h) => h.toLowerCase()).toSet();

  /// Allowlist aus der Build-Konfiguration (`VALHALLA_BASE_URL`, `TILE_URL`,
  /// `ROUTING_MANIFEST_URL`).
  factory NetworkPolicy.app() => NetworkPolicy({
        warningHost,
        hostOf(RoutingService.baseUrl),
        hostOf(TileSource.url),
        hostOf(defaultManifestUrl),
        ...releaseAssetHosts,
      }..remove(''));

  /// Host einer URL oder einer Kachel-Vorlage mit `{z}/{x}/{y}`.
  static String hostOf(String urlOrTemplate) {
    final concrete = urlOrTemplate.replaceAll(RegExp(r'\{[a-z]+\}'), '0');
    return (Uri.tryParse(concrete)?.host ?? '').toLowerCase();
  }

  /// Erlaubt, wenn der Host gelistet ist und die Verbindung verschlüsselt —
  /// Klartext-HTTP nur zu lokalen Entwicklungsservern.
  bool allows(Uri uri) {
    final host = uri.host.toLowerCase();
    if (!allowedHosts.contains(host)) return false;
    if (uri.scheme == 'https') return true;
    return uri.scheme == 'http' && loopbackHosts.contains(host);
  }
}

/// Wird geworfen, wenn eine Anfrage gegen die [NetworkPolicy] verstößt.
class BlockedHostException implements Exception {
  final Uri uri;

  const BlockedHostException(this.uri);

  @override
  String toString() =>
      'BlockedHostException: ${uri.scheme}://${uri.host} ist nicht erlaubt '
      '(GUARDRAILS D2)';
}

/// Prüft jede Anfrage gegen die [NetworkPolicy], bevor sie rausgeht.
class AllowlistInterceptor extends Interceptor {
  final NetworkPolicy policy;

  AllowlistInterceptor(this.policy);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (policy.allows(options.uri)) {
      handler.next(options);
      return;
    }
    handler.reject(DioException(
      requestOptions: options,
      type: DioExceptionType.cancel,
      error: BlockedHostException(options.uri),
    ));
  }
}

/// Der einzige Weg, in der App einen HTTP-Client zu erzeugen.
///
/// Weiterleitungen sind abgeschaltet: Ein Redirect würde sonst zu einem
/// Host führen, den der Interceptor nie gesehen hat. Schlägt ein Feed
/// deshalb fehl, erscheint das als sichtbarer Quellenausfall (GUARDRAILS A4).
Dio createSafeDio({NetworkPolicy? policy}) {
  final dio = Dio(BaseOptions(followRedirects: false));
  dio.interceptors.add(AllowlistInterceptor(policy ?? NetworkPolicy.app()));
  return dio;
}
