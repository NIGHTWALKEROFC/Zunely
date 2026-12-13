package com.nw.zunely

import android.os.Bundle
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        if (!Integrity.ok(this)) Integrity.kill()
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zunely/integrity").setMethodCallHandler { call, result ->
            if (call.method == "state") {
                result.success(mapOf("ok" to Integrity.ok(this), "sealed" to Integrity.sealed()))
            } else {
                result.notImplemented()
            }
        }
    }
}
