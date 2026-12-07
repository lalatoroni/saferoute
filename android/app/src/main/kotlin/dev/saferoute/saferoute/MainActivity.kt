package dev.saferoute.saferoute

import android.os.Handler
import android.os.Looper
import com.valhalla.valhalla.Valhalla
import com.valhalla.config.models.ServiceLimits
import com.valhalla.config.models.ValhallaConfig
import com.valhalla.valhalla.config.ValhallaConfigFactory
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * On-Device-Routing über valhalla-mobile (Issue #17).
 *
 * Kanal "saferoute/valhalla", je Paket eine Valhalla-Instanz (id):
 * - configure({id, tileExtract}) öffnet ein Kachelpaket (.tar)
 * - route({id, request}) liefert die rohe Valhalla-JSON-Antwort
 * - release({id}) gibt das Paket frei (vor Löschen oder Update)
 *
 * Fehlercodes: CONFIG (Paket nicht ladbar), STATE (nicht geöffnet),
 * ROUTE (kein Weg gefunden), ARG.
 *
 * Valhalla läuft auf einem eigenen Thread, nie auf dem UI-Thread.
 */
class MainActivity : FlutterActivity() {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val engines = mutableMapOf<String, Valhalla>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "saferoute/valhalla")
            .setMethodCallHandler { call, result ->
                val id = call.argument<String>("id")
                if (id == null) {
                    result.error("ARG", "id fehlt", null)
                    return@setMethodCallHandler
                }
                when (call.method) {
                    "configure" -> {
                        val tar = call.argument<String>("tileExtract")
                        if (tar == null || !File(tar).isFile) {
                            result.error("CONFIG", "Kachelpaket fehlt", null)
                            return@setMethodCallHandler
                        }
                        worker.execute {
                            try {
                                engines.remove(id)?.close()
                                engines[id] = Valhalla(
                                    applicationContext,
                                    withZoneLimits(ValhallaConfigFactory.usingTileExtract(tar)),
                                )
                                main.post { result.success(true) }
                            } catch (e: Throwable) {
                                main.post { result.error("CONFIG", e.message, null) }
                            }
                        }
                    }
                    "route" -> {
                        val request = call.argument<String>("request")
                        if (request == null) {
                            result.error("ARG", "request fehlt", null)
                            return@setMethodCallHandler
                        }
                        worker.execute {
                            val engine = engines[id]
                            if (engine == null) {
                                main.post { result.error("STATE", "nicht geöffnet", null) }
                                return@execute
                            }
                            try {
                                val raw = engine.routeRaw(request)
                                main.post { result.success(raw) }
                            } catch (e: Throwable) {
                                main.post { result.error("ROUTE", e.message, null) }
                            }
                        }
                    }
                    "release" -> worker.execute {
                        engines.remove(id)?.close()
                        main.post { result.success(null) }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        worker.execute {
            engines.values.forEach { it.close() }
            engines.clear()
        }
        worker.shutdown()
        super.onDestroy()
    }

    /**
     * Gefahrenzonen sind ganze Warngebiete (GUARDRAILS A3). Valhallas
     * Vorgaben (10 km Umfang, 100 Eckpunkte für alle Zonen zusammen) würden
     * fast jede echte Warnung ablehnen; die App könnte dann nur noch warnen,
     * nie umfahren. Gleiche Werte wie auf iOS (SaferouteValhallaPlugin.swift).
     */
    private fun withZoneLimits(config: ValhallaConfig): ValhallaConfig =
        config.copy(
            serviceLimits = (config.serviceLimits ?: ServiceLimits()).copy(
                maxExcludePolygonsLength = MAX_ZONE_PERIMETER_M,
                maxExcludePolygonsVertices = MAX_ZONE_VERTICES,
            ),
        )

    companion object {
        const val MAX_ZONE_PERIMETER_M = 2_000_000
        const val MAX_ZONE_VERTICES = 10_000
    }
}
