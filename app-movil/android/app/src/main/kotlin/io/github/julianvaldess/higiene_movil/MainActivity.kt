package io.github.julianvaldess.higiene_movil

import android.os.Process
import android.os.SystemClock
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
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
    }
}
