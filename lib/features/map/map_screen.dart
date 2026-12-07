import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/data/tile_source.dart';
import '../../core/database/tile_cache_store.dart';
import '../../core/routing/routing_packages.dart';
import '../../core/services/border_service.dart';
import '../../core/services/first_mile.dart';
import '../../core/services/offline_map_service.dart';
import '../../core/services/route_planner.dart';
import '../../core/services/warning_service.dart';
import '../../core/database/db_helper.dart';
import '../../core/models/danger_zone.dart';
import '../../core/models/route_result.dart';
import '../../core/models/situation_status.dart';
import '../../core/models/warning_source.dart';
import '../../core/data/dach_borders.dart';
import 'widgets/compass_widget.dart';
import 'widgets/destination_picker.dart';
import 'widgets/first_mile_layer.dart';
import 'widgets/offline_map_sheet.dart';
import 'widgets/official_notice.dart';
import 'widgets/routing_package_sheet.dart';
import 'widgets/situation_status_view.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  /// Ohne Routing-Paket kann die App keine Route rechnen. Ehrlich sagen und
  /// den Weg zum Laden zeigen, statt still nichts anzuzeigen.
  static const noPackageText = 'Keine Route: Offline-Routing ist noch nicht '
      'eingerichtet. Tippe auf „Einrichten“.';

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
  // Von Anfang an gesetzt: Ohne eigenen Provider nutzt flutter_map einen
  // eigenen HTTP-Client an der Host-Allowlist vorbei (GUARDRAILS D2).
  CachedTileProvider _tileProvider = CachedTileProvider();
  bool _tileStoreReady = false;

  /// Offline-Routing-Pakete (#17); `null`, solange die Ablage nicht offen ist.
  RoutingPackages? _packages;

  /// Engine, die die angezeigte Route berechnet hat.
  String? _engineLabel;

  /// Luftlinie zur nächsten Hauptstraße (A10, A11).
  FirstMile? _firstMile;

  Position? _position;
  RouteResult? _route;
  BorderCrossing? _destination;
  List<BorderCrossing> _crossingOptions = const [];
  bool _manualDestination = false;
  List<DangerZone> _dangerZones = [];
  DateTime? _lastSync;
  List<WarningSource> _failedSources = const [];
  bool _loading = true;
  String _statusText = 'Berechne Route …';
  bool _statusIsWarning = false;

  /// Lässt die Altersanzeige der Warndaten weiterlaufen, auch wenn die App
  /// lange offen bleibt (GUARDRAILS A2).
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
    _init();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _tileStore.close();
    super.dispose();
  }

  Future<void> _init() async {
    await _openTileStore();
    await _openRoutingPackages();
    final zones = await _loadDangerZones();
    await _locateAndRoute(zones);
  }

  Future<void> _openTileStore() async {
    try {
      await _tileStore.init();
      if (mounted) {
        setState(() {
          _tileProvider = CachedTileProvider(store: _tileStore);
          _tileStoreReady = true;
        });
      }
    } catch (_) {
      // Ohne Kachelspeicher läuft die Karte weiter — nur eben online.
    }
  }

  Future<void> _openRoutingPackages() async {
    try {
      final packages = await RoutingPackages.open();
      if (mounted) setState(() => _packages = packages);
    } catch (_) {
      // Ohne Paketablage gibt es keine Route; die App sagt das (siehe _routeTo).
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
        // Keine einzige Quelle erreichbar: Das muss als Totalausfall
        // sichtbar sein, nicht als vollständige Lage (GUARDRAILS A4).
        failed = WarningSource.values.toList();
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
      final ranked = const BorderService().rankedCrossings(
        lon: pos.longitude,
        lat: pos.latitude,
      );
      setState(() {
        _position = pos;
        _crossingOptions = ranked;
      });
      await _routeTo(pos, ranked.first, zones);
    } catch (_) {
      setState(() {
        _loading = false;
        _statusText = 'Routenberechnung fehlgeschlagen.';
        _statusIsWarning = true;
      });
    }
  }

  /// Berechnet die Route zu [border]; schwere Gefahrenzonen werden umfahren.
  Future<void> _routeTo(
    Position pos,
    BorderCrossing border,
    List<DangerZone> zones,
  ) async {
    try {
      // Nur schwere Lagen sperren Straßen — sonst blockiert eine
      // bundesweite Sturmwarnung jede Route (siehe WarningSeverity).
      final polygons = zones
          .where((z) => z.blocksRouting)
          .map((z) => z.polygon)
          .toList();
      // Nur Pakete auf dem Gerät: Start und Ziel verlassen es nie (D3).
      final engines = _packages?.engines ?? const [];
      if (engines.isEmpty) {
        if (!mounted) return;
        setState(() {
          _destination = border;
          _route = null;
          _engineLabel = null;
          _firstMile = null;
          _loading = false;
          _statusText = noPackageText;
          _statusIsWarning = true;
        });
        return;
      }
      final plan = await RoutePlanner(engines).plan(
        fromLon: pos.longitude,
        fromLat: pos.latitude,
        toLon: border.lon,
        toLat: border.lat,
        excludePolygons: polygons,
      );

      if (!mounted) return;
      setState(() {
        _destination = border;
        _route = plan.route;
        _engineLabel = plan.engineLabel;
        _firstMile = plan.firstMile;
        _loading = false;
        _statusText = plan.statusText;
        _statusIsWarning = plan.isWarning;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _statusText = 'Routenberechnung fehlgeschlagen.';
        _statusIsWarning = true;
      });
    }
  }

  Future<void> _openDestinationPicker() async {
    final pos = _position;
    if (pos == null || _crossingOptions.isEmpty) return;
    final chosen = await showModalBottomSheet<BorderCrossing>(
      context: context,
      backgroundColor: _bg2,
      isScrollControlled: true,
      builder: (sheetContext) => DestinationPicker(
        options: _crossingOptions,
        selected: _destination,
        onSelected: (crossing) => Navigator.of(sheetContext).pop(crossing),
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() {
      _manualDestination = chosen.name != _crossingOptions.first.name;
      _loading = true;
      _statusText = 'Berechne Route …';
      _statusIsWarning = false;
    });
    await _routeTo(pos, chosen, _dangerZones);
  }

  Future<void> _openRoutingSheet() async {
    final packages = _packages;
    if (packages == null) return;
    String fingerprint() =>
        packages.installed.map((p) => '${p.name}:${p.sha256}').join(',');
    final before = fingerprint();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _bg2,
      isScrollControlled: true,
      builder: (_) => RoutingPackageSheet(packages: packages),
    );
    await packages.refresh();
    if (!mounted) return;
    setState(() {});
    // Neues oder gelöschtes Paket: Route neu berechnen.
    final pos = _position;
    final dest = _destination;
    if (fingerprint() != before && pos != null && dest != null) {
      setState(() {
        _loading = true;
        _statusText = 'Berechne Route …';
        _statusIsWarning = false;
      });
      await _routeTo(pos, dest, _dangerZones);
    }
  }

  /// Ob und mit welchem Stand offline geroutet wird; das Paket kennt keine
  /// Sperrungen nach seinem Stand.
  String get _routingSourceText {
    final installed = _packages?.installed ?? const [];
    // Ältester Stand zählt: So alt ist das Wissen über die Straßen höchstens.
    final pkg = installed.isEmpty
        ? 'Offline-Routing nicht eingerichtet'
        : 'Offline-Paket Stand ${formatDate(installed.map((p) => p.osmDate).reduce((a, b) => a.isBefore(b) ? a : b))}';
    final engine = _engineLabel;
    return engine == null ? pkg : '$pkg · berechnet mit: $engine';
  }

  /// Bewertung von Datenalter und Quellenlage (GUARDRAILS A2, A4).
  SituationStatus get _situation => SituationStatus(
        lastSync: _lastSync,
        failedSources: _failedSources,
        now: DateTime.now(),
      );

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
    final situation = _situation;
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
                  // Grün nur bei frischen, vollständigen Daten.
                  SyncIndicator(status: situation),
                ],
              ),
              SituationMessages(status: situation),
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
              // Solange der Speicher nicht offen ist, nur über das Netz —
              // aber immer über den geprüften Client (GUARDRAILS D2).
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
            if (_firstMile != null) FirstMileLayer(firstMile: _firstMile!),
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
    final countryName = (countryNames[country] ?? country).toUpperCase();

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
                Row(
                  children: [
                    Expanded(
                      child: Text(crossing,
                          style:
                              const TextStyle(color: _textMid, fontSize: 14)),
                    ),
                    if (_crossingOptions.isNotEmpty)
                      TextButton(
                        onPressed: _openDestinationPicker,
                        style: TextButton.styleFrom(
                          foregroundColor: _teal,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 36),
                        ),
                        child: const Text('Ziel ändern',
                            style: TextStyle(fontSize: 13)),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                // Kein „sicher": Ob ein Übergang offen ist, weiß die App nicht
                // (GUARDRAILS A9, B2).
                Text(
                  _manualDestination
                      ? 'Selbst gewähltes Ziel'
                      : 'Nächster Grenzübergang (Luftlinie) — automatisch '
                          'ermittelt',
                  style: const TextStyle(color: _textDim, fontSize: 13),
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
                Row(
                  children: [
                    Expanded(
                      child: Text(_routingSourceText,
                          style:
                              const TextStyle(color: _textDim, fontSize: 12)),
                    ),
                    if (_packages != null)
                      TextButton(
                        onPressed: _openRoutingSheet,
                        style: TextButton.styleFrom(
                          foregroundColor: _teal,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 36),
                        ),
                        child: Text(
                            _packages!.installed.isEmpty ? 'Einrichten' : 'Verwalten',
                            style: const TextStyle(fontSize: 13)),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                const OfficialNotice(),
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
