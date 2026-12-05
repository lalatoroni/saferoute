package dev.saferoute.saferoute

import android.os.Debug
import android.os.Handler
import android.os.Looper
import com.valhalla.valhalla.Valhalla
import com.valhalla.valhalla.config.ValhallaConfigFactory
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * SPIKE (Issue #13): On-Device-Routing über valhalla-mobile.
 *
 * Kanal "saferoute/valhalla":
 * - configure({tileExtract}) lädt ein Valhalla-Kachelpaket (.tar)
 * - route(requestJson) liefert die rohe Valhalla-JSON-Antwort
 * - memory() liefert Speicherwerte für die Messung
 *
 * Valhalla läuft auf einem eigenen Thread, nie auf dem UI-Thread.
 */
class MainActivity : FlutterActivity() {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var valhalla: Valhalla? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "saferoute/valhalla")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "configure" -> {
                        val tar = call.argument<String>("tileExtract")
                        if (tar == null) {
                            result.error("ARG", "tileExtract fehlt", null)
                            return@setMethodCallHandler
                        }
                        worker.execute {
                            try {
                                valhalla?.close()
                                valhalla = Valhalla(
                                    applicationContext,
                                    ValhallaConfigFactory.usingTileExtract(tar),
                                )
                                main.post { result.success(true) }
                            } catch (e: Throwable) {
                                main.post { result.error("CONFIG", e.message, null) }
                            }
                        }
                    }
                    "route" -> {
                        val request = call.arguments as? String
                        val engine = valhalla
                        if (request == null || engine == null) {
                            result.error("STATE", "nicht konfiguriert", null)
                            return@setMethodCallHandler
                        }
                        worker.execute {
                            try {
                                val raw = engine.routeRaw(request)
                                main.post { result.success(raw) }
                            } catch (e: Throwable) {
                                main.post { result.error("ROUTE", e.message, null) }
                            }
                        }
                    }
                    "memory" -> {
                        val rt = Runtime.getRuntime()
                        result.success(
                            mapOf(
                                "nativeHeapAllocated" to Debug.getNativeHeapAllocatedSize().toInt(),
                                "javaHeapUsed" to (rt.totalMemory() - rt.freeMemory()).toInt(),
                                "totalPssKb" to Debug.getPss().toInt(),
                            ),
                        )
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        worker.execute { valhalla?.close() }
        worker.shutdown()
        super.onDestroy()
    }
}
