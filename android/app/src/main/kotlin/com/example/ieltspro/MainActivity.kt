package com.example.ieltspro

import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Build
import android.security.NetworkSecurityPolicy
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var connectivity: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        connectivity = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ieltspro/connectivity")
        connectivity?.setMethodCallHandler { call, result ->
            when (call.method) {
                "online" -> result.success(hasValidatedInternet())
                "cleartextAllowed" -> {
                    val host = call.arguments as? String
                    result.success(
                        Build.VERSION.SDK_INT >= Build.VERSION_CODES.N &&
                            !host.isNullOrBlank() &&
                            NetworkSecurityPolicy.getInstance().isCleartextTrafficPermitted(host)
                    )
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        connectivity?.setMethodCallHandler(null)
        connectivity = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    // Used after a transport failure. LAN and USB can work without validated internet.
    private fun hasValidatedInternet(): Boolean? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return null
        return try {
            val manager = getSystemService(ConnectivityManager::class.java) ?: return null
            val network = manager.activeNetwork ?: return false
            val capabilities = manager.getNetworkCapabilities(network) ?: return null
            capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
                capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
        } catch (_: SecurityException) {
            null
        }
    }
}
