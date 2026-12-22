package io.github.shahzadp.alex_store

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "alex_store/notifications",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "sync" -> {
                    PromoNotifications.storePromos(
                        this,
                        call.argument<String>("promos") ?: "[]",
                    )
                    PromoNotifications.ensureChannel(this)
                    PromoNotifications.scheduleNext(this)
                    result.success(true)
                }
                "requestPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                        PackageManager.PERMISSION_GRANTED
                    ) {
                        requestPermissions(
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            4401,
                        )
                        result.success(false)
                    } else {
                        result.success(true)
                    }
                }
                "showNow" -> {
                    PromoNotifications.maybeShow(this)
                    result.success(true)
                }
                "cancel" -> {
                    PromoNotifications.cancel(this)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }
}
