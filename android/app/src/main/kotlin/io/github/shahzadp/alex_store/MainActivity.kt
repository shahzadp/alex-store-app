package io.github.shahzadp.alex_store

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.atomic.AtomicBoolean

class MainActivity : FlutterActivity() {
    private var pendingLocationResult: MethodChannel.Result? = null
    private var pendingLocationStarted = 0L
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
                "location" -> {
                    requestLocation(result)
                }
                "warmLocation" -> {
                    // Fire-and-forget background refresh so the next Buy tap
                    // hits a warm cached fix instead of waiting for GPS.
                    currentLocation(null, 0L, 10000L)
                    result.success(true)
                }
                "startupPermissions" -> {
                    result.success(
                        mapOf(
                            "location" to hasFineLocation(),
                            "install" to canInstallApks(),
                        ),
                    )
                }
                "requestLocationPermission" -> {
                    requestStartupLocation(result)
                }
                "openInstallSettings" -> {
                    result.success(openInstallSettings())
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

    private fun hasFineLocation(): Boolean =
        checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED

    /** Android 8+ requires the shopper to allow this install source in Settings. */
    private fun canInstallApks(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O || packageManager.canRequestPackageInstalls()

    private fun openInstallSettings(): Boolean {
        if (canInstallApks()) return true
        return try {
            startActivity(
                Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:$packageName"),
                ),
            )
            true
        } catch (_: Exception) {
            false
        }
    }

    /** Asks for precise location at startup; permanently denied -> Settings. */
    private fun requestStartupLocation(result: MethodChannel.Result) {
        if (hasFineLocation()) {
            result.success("granted")
            return
        }
        val prefs = getSharedPreferences("alex_store_app", MODE_PRIVATE)
        val askedBefore = prefs.getBoolean("location_asked", false)
        val canShowDialog = shouldShowRequestPermissionRationale(
            Manifest.permission.ACCESS_FINE_LOCATION,
        )
        if (askedBefore && !canShowDialog) {
            try {
                startActivity(
                    Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.parse("package:$packageName"),
                    ),
                )
                result.success("settings")
            } catch (_: Exception) {
                result.success("unavailable")
            }
            return
        }
        prefs.edit().putBoolean("location_asked", true).apply()
        requestPermissions(
            arrayOf(
                Manifest.permission.ACCESS_FINE_LOCATION,
                Manifest.permission.ACCESS_COARSE_LOCATION,
            ),
            4403,
        )
        result.success("prompted")
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        // 4403 is the startup gate; Dart re-checks on resume.
        if (requestCode != 4402) return
        val pending = pendingLocationResult ?: return
        pendingLocationResult = null
        if (grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        ) {
            val permMs = System.currentTimeMillis() - pendingLocationStarted
            currentLocation(pending, permMs, 1800L)
        } else {
            pending.success(
                mapOf(
                    "status" to "denied",
                    "permMs" to System.currentTimeMillis() - pendingLocationStarted,
                ),
            )
        }
    }

    /** Ask for fine location on the Buy tap, then return the best fix. */
    private fun requestLocation(result: MethodChannel.Result) {
        val fine = checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION)
        val coarse = checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
        if (fine == PackageManager.PERMISSION_GRANTED ||
            coarse == PackageManager.PERMISSION_GRANTED
        ) {
            currentLocation(result, 0L, 1800L)
            return
        }
        // One pending result: the permission dialog resolves this exact tap.
        pendingLocationResult?.success(mapOf("status" to "cancelled"))
        pendingLocationResult = result
        pendingLocationStarted = System.currentTimeMillis()
        requestPermissions(
            arrayOf(
                Manifest.permission.ACCESS_FINE_LOCATION,
                Manifest.permission.ACCESS_COARSE_LOCATION,
            ),
            4402,
        )
    }

    /**
     * Fast, cached location for the Buy button.
     *
     * A recent last-known or persisted fix (<= 30s old, <= 100m) is returned
     * immediately with zero GPS wait. Otherwise we ask for a fresh fix with a
     * short [waitMs] deadline (1.8s on a tap, 10s for background warmup) and
     * cache the best result for the next tap. Indoors GPS can take >9s to lock;
     * waiting that long on every Buy tap measured ~9s with no accuracy gain.
     */
    private fun currentLocation(
        result: MethodChannel.Result?,
        permMs: Long,
        waitMs: Long = 1800L,
    ) {
        val fixStarted = System.currentTimeMillis()
        val manager = getSystemService(LocationManager::class.java)
        val fine = checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
        val coarse = checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
        val providers = mutableListOf<String>()
        if (manager != null && fine && manager.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
            providers.add(LocationManager.GPS_PROVIDER)
        }
        if (manager != null && coarse && manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
            providers.add(LocationManager.NETWORK_PROVIDER)
        }
        if (manager == null || providers.isEmpty()) {
            result?.success(
                mapOf(
                    "status" to "unavailable",
                    "permMs" to permMs,
                    "fixMs" to System.currentTimeMillis() - fixStarted,
                ),
            )
            return
        }

        val prefs = getSharedPreferences("alex_store_app", MODE_PRIVATE)
        val now = System.currentTimeMillis()
        var best: Location? = null

        // Persisted fix from a previous launch (warm start).
        if (prefs.contains("best_lat")) {
            val saved = Location(LocationManager.GPS_PROVIDER).apply {
                latitude = prefs.getFloat("best_lat", 0f).toDouble()
                longitude = prefs.getFloat("best_lng", 0f).toDouble()
                accuracy = prefs.getFloat("best_acc", 999f)
                time = prefs.getLong("best_at", 0L)
            }
            if (now - saved.time < 5 * 60 * 1000L) best = saved
        }

        // Last-known fixes, preferring a fresh, accurate one.
        for (provider in providers) {
            try {
                val last = manager.getLastKnownLocation(provider) ?: continue
                val previous = best
                val better = previous == null ||
                    (now - last.time < 30_000L && now - previous.time >= 30_000L) ||
                    (last.accuracy < previous.accuracy &&
                        (now - last.time < 30_000L || now - previous.time >= 30_000L))
                if (better) best = last
            } catch (_: SecurityException) {
            }
        }

        val handler = Handler(Looper.getMainLooper())
        val done = AtomicBoolean(false)
        var listener: LocationListener? = null
        fun complete() {
            if (!done.compareAndSet(false, true)) return
            handler.removeCallbacksAndMessages(null)
            listener?.let {
                try {
                    manager.removeUpdates(it)
                } catch (_: SecurityException) {
                }
            }
            val loc = best
            val fixMs = System.currentTimeMillis() - fixStarted
            if (loc == null) {
                result?.success(
                    mapOf(
                        "status" to "unavailable",
                        "permMs" to permMs,
                        "fixMs" to fixMs,
                    ),
                )
                return
            }
            prefs.edit()
                .putFloat("best_lat", loc.latitude.toFloat())
                .putFloat("best_lng", loc.longitude.toFloat())
                .putFloat("best_acc", loc.accuracy)
                .putLong("best_at", if (loc.time > 0) loc.time else now)
                .apply()
            result?.success(
                mapOf(
                    "status" to "ok",
                    "lat" to loc.latitude,
                    "lng" to loc.longitude,
                    "accuracy" to loc.accuracy.toDouble(),
                    "permMs" to permMs,
                    "fixMs" to fixMs,
                ),
            )
        }

        // Fresh fix: no new GPS acquisition needed.
        val immediate = best
        if (immediate != null &&
            now - immediate.time <= 30_000L &&
            immediate.accuracy <= 100f
        ) {
            complete()
            return
        }

        listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                if (done.get()) return
                val previous = best
                if (previous == null || location.accuracy < previous.accuracy) {
                    best = location
                }
                if (location.accuracy <= 15f ||
                    location.provider == LocationManager.GPS_PROVIDER
                ) {
                    complete()
                }
            }

            @Suppress("DEPRECATION")
            override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}

            override fun onProviderEnabled(provider: String) {}
            override fun onProviderDisabled(provider: String) {}
        }

        val active = listener
        for (provider in providers) {
            try {
                manager.requestSingleUpdate(provider, active, Looper.getMainLooper())
            } catch (_: SecurityException) {
            } catch (_: IllegalArgumentException) {
            }
        }
        handler.postDelayed({ complete() }, waitMs)
    }
}
