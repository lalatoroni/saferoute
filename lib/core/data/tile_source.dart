/// Konfiguration des Kartenkachel-Servers.
///
/// Der OSM-Default ist nur für Entwicklung und Experimente gedacht. Die
/// [OSM Tile Usage Policy](https://operations.osmfoundation.org/policies/tiles/)
/// verbietet sowohl produktive App-Nutzung als auch Bulk-Downloads
/// ausdrücklich — deshalb ist das Offline-Sichern gesperrt, solange kein
/// eigener Server über `--dart-define=TILE_URL=…` gesetzt ist.
class TileSource {
  static const osmDefault = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  static const url = String.fromEnvironment(
    'TILE_URL',
    defaultValue: osmDefault,
  );

  /// Läuft die App noch gegen die öffentlichen OSM-Kacheln?
  static bool get isOsmDefault => url == osmDefault;

  /// Massen-Downloads sind nur gegen einen eigenen Server erlaubt.
  static bool get allowsBulkDownload => !isOsmDefault;

  static const bulkDownloadBlockedReason =
      'Offline-Sichern ist mit dem öffentlichen OSM-Kachelserver nicht '
      'erlaubt. Eigenen Server über TILE_URL setzen.';

  /// `{z}/{x}/{y}` in [url] durch konkrete Werte ersetzen.
  static String tileUrl(int z, int x, int y, {String template = url}) =>
      template
          .replaceAll('{z}', '$z')
          .replaceAll('{x}', '$x')
          .replaceAll('{y}', '$y');
}
