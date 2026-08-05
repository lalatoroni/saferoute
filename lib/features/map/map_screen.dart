import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/data/tile_source.dart';
import '../../core/database/tile_cache_store.dart';
import '../../core/services/border_service.dart';
import '../../core/services/offline_map_service.dart';
import '../../core/services/routing_service.dart';
import '../../core/services/warning_service.dart';
import '../../core/database/db_helper.dart';
import '../../core/models/danger_zone.dart';
import '../../core/models/route_result.dart';
import '../../core/models/warning_source.dart';
import 'widgets/compass_widget.dart';
import 'widgets/offline_map_sheet.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const _teal = Color(0xFF00CFA8);
  static const _orange = Color(0xFFFF6B35);
  static const _bg = Color(0xFF0C0F18);
  static const _bg2 = Color(0xFF0F1320);
  static const _textMain = Color(0xFFE4EAF6);
  static const _textMid = Color(0xFF7A8CA0);
  static const _textDim = Color(0xFF3E4E60);

  final _tileStore = TileCacheStore();
  // Einmal erzeugt statt bei jedem build() — sonst bekäme jede Neuzeichnung
  // einen neuen HTTP-Client und flutter_map einen neuen Provider.
  CachedTileProvider? _tileProvider;
  bool get _tileStoreReady => _tileProvider != null;

  Position? _position;
  RouteResult? _route;
  BorderCrossing? _destination;
  List<DangerZone> _dangerZones = [];
  DateTime? _lastSync;
  List<WarningSource> _failedSources = const [];
  bool _loading = true;
  String _statusText = 'Berechne Route …';
  bool _statusIsWarning = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _tileStore.close();
    super.dispose();
  }

  Future<void> _init() async {
    await _openTileStore();
    final zones = await _loadDangerZones();
    await _locateAndRoute(zones);
  }

  Future<void> _openTileStore() async {
    try {
      await _tileStore.init();
      if (mounted) {
        setState(() => _tileProvider = CachedTileProvider(store: _tileStore));
      }
    } catch (_) {
      // Ohne Kachelspeicher läuft die Karte weiter — nur eben online.
    }
  }

  /// Holt beim Öffnen frische Warndaten; nur wenn keine einzige Quelle
  /// erreichbar ist, wird der lokale Cache angezeigt.
  Future<List<DangerZone>> _loadDangerZones() async {
    var zones = <DangerZone>[];
    DateTime? lastSync;
    var failed = <WarningSource>[];
    try {
      final db = DbHelper();
      await db.init();
      final fresh = await WarningService().fetchDangerZones();
      if (fresh != null) {
        await db.replaceAllDangerZones(fresh.zones);
        zones = fresh.zones;
        failed = fresh.failedSources;
        lastSync = DateTime.now();
      } else {
        zones = await db.loadAllDangerZones();
        lastSync = zones.isEmpty
            ? null
            : zones
                .map((z) => z.fetchedAt)
                .reduce((a, b) => a.isAfter(b) ? a : b);
      }
      await db.close();
    } catch (_) {}
    setState(() {
      _dangerZones = zones;
      _lastSync = lastSync;
      _failedSources = failed;
    });
    return zones;
  }

  Future<void> _locateAndRoute(List<DangerZone> zones) async {
    try {
      final permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(() {
          _loading = false;
          _statusText = 'Standortfreigabe erforderlich — keine Route möglich.';
          _statusIsWarning = true;
        });
        return;
      }

      final pos = await Geolocator.getCurrentPosition();
      final border = BorderService().nearestCrossing(
        lon: pos.longitude,
        lat: pos.latitude,
      );
      // Nur schwere Lagen sperren Straßen — sonst blockiert eine
      // bundesweite Sturmwarnung jede Route (siehe WarningSeverity).
      final polygons = zones
          .where((z) => z.blocksRouting)
          .map((z) => z.polygon)
          .toList();
      final routing = RoutingService();

      var route = await routing.route(
        fromLon: pos.longitude,
        fromLat: pos.latitude,
        toLon: border.lon,
        toLat: border.lat,
        excludePolygons: polygons,
      );
      var avoidsZones = route != null;
      if (route == null && polygons.isNotEmpty) {
        // Fallback ohne Umfahrung — wird unten ehrlich gekennzeichnet.
        route = await routing.route(
          fromLon: pos.longitude,
          fromLat: pos.latitude,
          toLon: border.lon,
          toLat: border.lat,
        );
        avoidsZones = false;
      }

      setState(() {
        _position = pos;
        _destination = border;
        _route = route;
        _loading = false;
        if (route == null) {
          _statusText = 'Routing-Dienst nicht erreichbar — keine Route.';
          _statusIsWarning = true;
        } else if (polygons.isEmpty) {
          _statusText = 'Keine sperrenden Gefahrenzonen. Nur Behördendaten.';
          _statusIsWarning = false;
        } else if (avoidsZones) {
          _statusText = 'Route umfährt ${polygons.length} '
              'Gefahrenzone${polygons.length == 1 ? '' : 'n'}.';
          _statusIsWarning = false;
        } else {
          _statusText = 'Achtung: Gefahrenzonen konnten nicht '
              'umfahren werden.';
          _statusIsWarning = true;
        }
      });
    } catch (_) {
      setState(() {
        _loading = false;
        _statusText = 'Routenberechnung fehlgeschlagen.';
        _statusIsWarning = true;
      });
    }
  }

  bool get _syncIsFresh =>
      _lastSync != null &&
      _failedSources.isEmpty &&
      DateTime.now().difference(_lastSync!) < const Duration(minutes: 30);

  String _syncLabel() {
    if (_lastSync == null) return 'kein Sync';
    final diff = DateTime.now().difference(_lastSync!);
    if (diff.inMinutes < 1) return 'gerade eben';
    if (diff.inMinutes == 1) return 'vor 1 Min.';
    return 'vor ${diff.inMinutes} Min.';
  }

  /// Ein Teilausfall bleibt sichtbar — eine halbe Lage sieht sonst aus
  /// wie eine vollständige.
  String? _sourceWarning() {
    if (_failedSources.isEmpty) return null;
    final names = _failedSources.map((s) => s.label).join(', ');
    return '$names nicht erreichbar — Lage unvollständig.';
  }

  Future<void> _openOfflineSheet() async {
    final route = _route;
    if (route == null || !_tileStoreReady) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _bg2,
      isScrollControlled: true,
      builder: (_) => OfflineMapSheet(
        store: _tileStore,
        waypoints: route.waypoints,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final center = _position != null
        ? LatLng(_position!.latitude, _position!.longitude)
        : const LatLng(48.13, 11.58);

    return Scaffold(
      backgroundColor: _bg,
      body: Column(
        children: [
          _buildHeader(),
          Expanded(child: _buildMap(center)),
          _buildPanel(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final sourceWarning = _sourceWarning();
    return Container(
      color: _bg,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  RichText(
                    text: const TextSpan(
                      children: [
                        TextSpan(
                          text: 'SAFE',
                          style: TextStyle(
                            color: _textMain,
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                          ),
                        ),
                        TextSpan(
                          text: 'ROUTE',
                          style: TextStyle(
                            color: _teal,
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      // Grün nur bei frischen, vollständigen Daten.
                      color: _syncIsFresh ? _teal : _orange,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(_syncLabel(),
                      style: const TextStyle(
                          color: _textMid,
                          fontSize: 14,
                          fontFamily: 'monospace')),
                ],
              ),
              if (sourceWarning != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(sourceWarning,
                      style: const TextStyle(color: _orange, fontSize: 12)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMap(LatLng center) {
    final routePoints = _route?.waypoints
            .map((p) => LatLng(p[1], p[0]))
            .toList() ??
        [];

    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(initialCenter: center, initialZoom: 8),
          children: [
            TileLayer(
              urlTemplate: TileSource.url,
              userAgentPackageName: 'dev.saferoute.app',
              // Solange der Speicher nicht offen ist, normal über das Netz.
              tileProvider: _tileProvider,
            ),
            if (_dangerZones.isNotEmpty)
              PolygonLayer(
                polygons: _dangerZones.map((z) => Polygon(
                  points: z.polygon
                      .map((p) => LatLng(p[1], p[0]))
                      .toList(),
                  // Sperrende Zonen kräftiger als reine Anzeige-Warnungen.
                  color: _orange.withValues(alpha: z.blocksRouting ? 0.2 : 0.08),
                  borderColor:
                      _orange.withValues(alpha: z.blocksRouting ? 0.7 : 0.3),
                  borderStrokeWidth: z.blocksRouting ? 2 : 1,
                )).toList(),
              ),
            if (routePoints.isNotEmpty)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: routePoints,
                    color: _teal,
                    strokeWidth: 4,
                  ),
                ],
              ),
            if (_position != null)
              MarkerLayer(
                markers: [
                  Marker(
                    point: LatLng(_position!.latitude, _position!.longitude),
                    width: 24,
                    height: 24,
                    child: Container(
                      decoration: BoxDecoration(
                        color: _teal,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
            // ODbL-Pflicht: Kartendaten © OpenStreetMap-Mitwirkende
            const SimpleAttributionWidget(
              source: Text('© OpenStreetMap-Mitwirkende'),
              backgroundColor: Color(0xCC0C0F18),
              alignment: Alignment.bottomLeft,
            ),
          ],
        ),
        const Positioned(
          right: 16,
          bottom: 16,
          child: CompassWidget(),
        ),
        if (_loading)
          const Center(child: CircularProgressIndicator(color: _teal)),
      ],
    );
  }

  Widget _buildPanel() {
    final country = _destination?.country ?? '—';
    final countryName = {
      'CH': 'SCHWEIZ',
      'AT': 'ÖSTERREICH',
      'FR': 'FRANKREICH',
      'NL': 'NIEDERLANDE',
      'PL': 'POLEN',
      'CZ': 'TSCHECHIEN',
      'DK': 'DÄNEMARK',
    }[country] ?? country;

    final crossing = _destination?.name ?? '—';
    final distKm = _route?.distanceKm.round() ?? 0;
    final durMin = _route?.durationMinutes ?? 0;
    final hours = durMin ~/ 60;
    final mins = durMin % 60;

    return Container(
      color: _bg2,
      child: Column(
        children: [
          Container(height: 2, color: _teal),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(countryName,
                    style: const TextStyle(
                        color: _textMain,
                        fontSize: 48,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2)),
                Text(crossing,
                    style: const TextStyle(color: _textMid, fontSize: 14)),
                const SizedBox(height: 4),
                const Text(
                  'Nächste sichere Grenze — automatisch ermittelt',
                  style: TextStyle(color: _textDim, fontSize: 13),
                ),
                const Divider(color: Color(0xFF1A2234), height: 24),
                Row(
                  children: [
                    _Stat(value: '$distKm', unit: 'KM', label: 'Distanz'),
                    Container(
                        width: 1,
                        height: 70,
                        color: const Color(0xFF1A2234)),
                    _Stat(
                        value: hours > 0 ? '${hours}h $mins' : '$mins',
                        unit: 'MIN',
                        label: 'Fahrzeit'),
                  ],
                ),
                const Divider(color: Color(0xFF1A2234), height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(_statusText,
                          style: TextStyle(
                              color: _statusIsWarning ? _orange : _textDim,
                              fontSize: 13)),
                    ),
                    if (_route != null && _tileStoreReady)
                      TextButton(
                        onPressed: _openOfflineSheet,
                        style: TextButton.styleFrom(
                          foregroundColor: _teal,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 36),
                        ),
                        child: const Text('Offline sichern',
                            style: TextStyle(fontSize: 13)),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String unit;
  final String label;

  const _Stat({required this.value, required this.unit, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(value,
                    style: const TextStyle(
                        color: Color(0xFFE4EAF6),
                        fontSize: 40,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'monospace')),
                const SizedBox(width: 4),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(unit,
                      style: const TextStyle(
                          color: Color(0xFF7A8CA0),
                          fontSize: 14,
                          fontFamily: 'monospace')),
                ),
              ],
            ),
            Text(label,
                style: const TextStyle(
                    color: Color(0xFF3E4E60), fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
