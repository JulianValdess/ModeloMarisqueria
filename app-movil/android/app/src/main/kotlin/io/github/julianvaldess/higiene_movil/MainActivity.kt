package io.github.julianvaldess.higiene_movil

import android.os.Process
import android.os.SystemClock
import android.media.MediaPlayer
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var reproductor: MediaPlayer? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Milisegundos desde que Android arranco la app. El splash dura 3 s contados desde ahi, no
        // desde que corre el codigo de Flutter (que en un telefono lento llega 1 o 2 s despues).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "higiene/arranque")
            .setMethodCallHandler { llamada, resultado ->
                if (llamada.method == "msDesdeInicio") {
                    resultado.success(SystemClock.elapsedRealtime() - Process.getStartElapsedRealtime())
                } else {
                    resultado.notImplemented()
                }
            }
        // Grabaciones de assets/voz, para cuando el telefono no tiene voz en espanol (lib/voz.dart).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "higiene/voz")
            .setMethodCallHandler { llamada, resultado ->
                when (llamada.method) {
                    "reproducir" -> try {
                        reproducir(llamada.arguments as String)
                        resultado.success(null)
                    } catch (e: Exception) {
                        detener()
                        resultado.error("voz", e.message, null)
                    }
                    "detener" -> {
                        detener()
                        resultado.success(null)
                    }
                    else -> resultado.notImplemented()
                }
            }
    }

    private fun reproducir(asset: String) {
        detener()
        val ruta = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(asset)
        val nuevo = MediaPlayer()
        reproductor = nuevo
        assets.openFd(ruta).use { nuevo.setDataSource(it.fileDescriptor, it.startOffset, it.length) }
        nuevo.setOnCompletionListener { if (reproductor === it) detener() }
        nuevo.prepare()
        nuevo.start()
    }

    private fun detener() {
        reproductor?.release()
        reproductor = null
    }

    override fun onDestroy() {
        detener()
        super.onDestroy()
    }
}
