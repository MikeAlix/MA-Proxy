package com.maproxy.app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // MA Proxy's own bridge (VPN lifecycle, battery exemption, app list, permissions).
        flutterEngine.plugins.add(MaProxyPlugin())
    }
}
