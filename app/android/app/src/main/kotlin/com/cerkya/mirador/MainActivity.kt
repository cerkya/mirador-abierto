package com.cerkya.mirador

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.cerkya.mirador/widget")
            .setMethodCallHandler { call, result ->
                if (call.method == "actualizar") {
                    PreciosWidget.actualizar(applicationContext)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }
}
