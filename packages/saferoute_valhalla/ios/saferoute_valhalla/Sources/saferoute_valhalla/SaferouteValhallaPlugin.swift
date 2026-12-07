import Flutter
import Foundation
import Valhalla
import ValhallaConfigModels

/// On-Device-Routing über valhalla-mobile (Issue #17), Gegenstück zu
/// MainActivity.kt auf Android.
///
/// Kanal "saferoute/valhalla", je Paket eine Valhalla-Instanz (id):
/// - configure({id, tileExtract}) öffnet ein Kachelpaket (.tar)
/// - route({id, request}) liefert die rohe Valhalla-JSON-Antwort
/// - release({id}) gibt das Paket frei (vor Löschen oder Update)
///
/// Fehlercodes: CONFIG (Paket nicht ladbar), STATE (nicht geöffnet),
/// ROUTE (kein Weg gefunden), ARG.
///
/// Valhalla läuft auf einer eigenen seriellen Queue, nie auf dem UI-Thread.
public class SaferouteValhallaPlugin: NSObject, FlutterPlugin {
  private let worker = DispatchQueue(label: "dev.saferoute.valhalla")
  private var engines: [String: Valhalla] = [:]

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "saferoute/valhalla", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(SaferouteValhallaPlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    guard let id = args?["id"] as? String else {
      result(FlutterError(code: "ARG", message: "id fehlt", details: nil))
      return
    }
    let reply: (Any?) -> Void = { value in DispatchQueue.main.async { result(value) } }

    switch call.method {
    case "configure":
      guard let tar = args?["tileExtract"] as? String,
        FileManager.default.fileExists(atPath: tar)
      else {
        result(FlutterError(code: "CONFIG", message: "Kachelpaket fehlt", details: nil))
        return
      }
      worker.async {
        do {
          self.engines.removeValue(forKey: id)?.close()
          var config = try ValhallaConfig(tileExtractTar: URL(fileURLWithPath: tar))
          // Gefahrenzonen sind ganze Warngebiete (GUARDRAILS A3). Valhallas
          // Vorgaben (10 km Umfang, 100 Eckpunkte für alle Zonen zusammen)
          // würden fast jede echte Warnung ablehnen. Gleiche Werte wie in
          // MainActivity.kt.
          var limits = config.serviceLimits ?? ServiceLimits()
          limits.maxExcludePolygonsLength = 2_000_000
          limits.maxExcludePolygonsVertices = 10_000
          config.serviceLimits = limits
          // Eigene Konfigdatei je Paket, damit sich Basis- und Detailpaket
          // nicht gegenseitig überschreiben.
          self.engines[id] = try Valhalla(config, configName: "valhalla-\(id).json")
          reply(true)
        } catch {
          reply(FlutterError(code: "CONFIG", message: "\(error)", details: nil))
        }
      }
    case "route":
      guard let request = args?["request"] as? String else {
        result(FlutterError(code: "ARG", message: "request fehlt", details: nil))
        return
      }
      worker.async {
        guard let engine = self.engines[id] else {
          reply(FlutterError(code: "STATE", message: "nicht geöffnet", details: nil))
          return
        }
        do {
          reply(try engine.route(rawRequest: request))
        } catch {
          reply(FlutterError(code: "ROUTE", message: "\(error)", details: nil))
        }
      }
    case "release":
      worker.async {
        self.engines.removeValue(forKey: id)?.close()
        reply(nil)
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
