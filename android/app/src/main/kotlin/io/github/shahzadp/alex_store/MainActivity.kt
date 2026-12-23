package io.github.shahzadp.alex_store

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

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
                "showUpdate" -> {
                    PromoNotifications.showUpdate(
                        this,
                        call.argument<String>("version") ?: "",
                        call.argument<String>("url") ?: "",
                        call.argument<String>("title") ?: "Alex Store",
                    )
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "alex_store/app",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "versionName" -> {
                    @Suppress("DEPRECATION")
                    val info = packageManager.getPackageInfo(packageName, 0)
                    result.success(info.versionName)
                }
                "installApk" -> {
                    installApk(call.argument<String>("path") ?: "", result)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Hand a downloaded APK to the system installer. */
    private fun installApk(path: String, result: MethodChannel.Result) {
        val file = File(path)
        if (!file.exists()) {
            result.success("missing")
            return
        }

        // Android 8+ makes the user allow this install source once. Send them
        // to the per-app switch instead of leaving a button that does nothing.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !packageManager.canRequestPackageInstalls()
        ) {
            try {
                startActivity(
                    Intent(
                        Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:$packageName"),
                    ),
                )
                result.success("permission")
            } catch (_: Exception) {
                result.success("unavailable")
            }
            return
        }

        val uri = FileProvider.getUriForFile(this, "$packageName.updates", file)
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        try {
            startActivity(intent)
            result.success("started")
        } catch (_: Exception) {
            result.success("unavailable")
        }
    }
}
