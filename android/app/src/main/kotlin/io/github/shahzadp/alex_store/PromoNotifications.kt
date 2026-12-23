package io.github.shahzadp.alex_store

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import java.util.Calendar
import org.json.JSONArray

/**
 * One promotion notification a day, rotating through the list the Dart side
 * sends.
 *
 * The 6-hour floor is the only hard rule: an alarm can be delivered late, a
 * boot can reschedule it, and the app can schedule again on launch, so the
 * same promo could otherwise arrive twice in a few minutes. Every show goes
 * through [maybeShow], which refuses if the last one was under 6 hours ago.
 */
object PromoNotifications {
    private const val PREFS = "alex_store_promos"
    private const val KEY_PROMOS = "promos"
    private const val KEY_INDEX = "index"
    private const val KEY_LAST_SHOWN = "last_shown"

    private const val CHANNEL_ID = "promotions"
    private const val ALARM_REQUEST = 4402
    private const val NOTIFICATION_ID = 1001
    private const val SIX_HOURS = 6L * 60 * 60 * 1000
    private const val HOUR_OF_DAY = 10

    private const val UPDATE_CHANNEL_ID = "updates"
    private const val UPDATE_NOTIFICATION_ID = 1002
    private const val KEY_UPDATE_VERSION = "update_version"

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** Replaces the rotation. Called whenever the app starts. */
    fun storePromos(context: Context, json: String) {
        prefs(context).edit().putString(KEY_PROMOS, json).apply()
    }

    private fun promos(context: Context): JSONArray =
        try {
            JSONArray(prefs(context).getString(KEY_PROMOS, "[]"))
        } catch (_: Exception) {
            JSONArray()
        }

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java)
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Offers",
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = "A daily offer from Alex Store"
        }
        manager.createNotificationChannel(channel)
    }

    /**
     * The next 10:00 local time, but never before six hours after the last
     * notification. Inexact on purpose: a promotion does not justify the
     * exact-alarm permission, and Android may move it to protect the battery.
     */
    private fun nextTrigger(context: Context): Long {
        val now = System.currentTimeMillis()
        val last = prefs(context).getLong(KEY_LAST_SHOWN, 0L)
        val earliest = if (last > 0) last + SIX_HOURS else now
        val at = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, HOUR_OF_DAY)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        if (at.timeInMillis <= now) at.add(Calendar.DAY_OF_YEAR, 1)
        return maxOf(at.timeInMillis, earliest)
    }

    fun scheduleNext(context: Context) {
        if (promos(context).length() == 0) return
        val alarm = context.getSystemService(AlarmManager::class.java)
        val pending = PendingIntent.getBroadcast(
            context,
            ALARM_REQUEST,
            Intent(context, PromoReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, nextTrigger(context), pending)
    }

    fun cancel(context: Context) {
        val alarm = context.getSystemService(AlarmManager::class.java)
        val pending = PendingIntent.getBroadcast(
            context,
            ALARM_REQUEST,
            Intent(context, PromoReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        alarm.cancel(pending)
        pending.cancel()
    }

    /** Shows the next promo if it is allowed, then arms tomorrow's alarm. */
    fun maybeShow(context: Context) {
        val stored = prefs(context)
        val now = System.currentTimeMillis()
        val last = stored.getLong(KEY_LAST_SHOWN, 0L)
        if (last > 0 && now - last < SIX_HOURS) {
            scheduleNext(context)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            // The next launch can ask again; do not consume a promo or move the
            // rotation index for one that was never seen.
            scheduleNext(context)
            return
        }
        val list = promos(context)
        if (list.length() == 0) return
        val index = Math.floorMod(stored.getInt(KEY_INDEX, 0), list.length())
        val item = list.optJSONObject(index) ?: return
        show(
            context,
            item.optString("title", "Alex Store"),
            item.optString("body", ""),
        )
        stored.edit()
            .putInt(KEY_INDEX, (index + 1) % list.length())
            .putLong(KEY_LAST_SHOWN, now)
            .apply()
        scheduleNext(context)
    }

    private fun show(context: Context, title: String, body: String) {
        ensureChannel(context)
        val open = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val content = PendingIntent.getActivity(
            context,
            0,
            open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        builder.setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setContentIntent(content)
            .setAutoCancel(true)
        context.getSystemService(NotificationManager::class.java)
            .notify(NOTIFICATION_ID, builder.build())
    }

    /**
     * One notification per release, not one per launch. The stored version is
     * only written after the notification is actually posted, so a denied
     * permission leaves it eligible for the next launch.
     */
    fun showUpdate(context: Context, version: String, url: String, title: String) {
        if (version.isBlank() || !url.startsWith("https://")) return
        val stored = prefs(context)
        if (stored.getString(KEY_UPDATE_VERSION, null) == version) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) return

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = context.getSystemService(NotificationManager::class.java)
            if (manager.getNotificationChannel(UPDATE_CHANNEL_ID) == null) {
                manager.createNotificationChannel(
                    NotificationChannel(
                        UPDATE_CHANNEL_ID,
                        "Updates",
                        NotificationManager.IMPORTANCE_DEFAULT,
                    ).apply { description = "A newer Alex Store release" },
                )
            }
        }

        // Open the app, where the banner has the in-app Download button -
        // not a browser, and not the release page.
        val open = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val content = PendingIntent.getActivity(
            context,
            1,
            open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, UPDATE_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        builder.setSmallIcon(R.drawable.ic_notification)
            .setContentTitle("Update available")
            .setContentText("$title is ready to download.")
            .setStyle(
                Notification.BigTextStyle().bigText(
                    "$title is ready to download.\n\nTap to download the update.",
                ),
            )
            .setContentIntent(content)
            .setAutoCancel(true)

        context.getSystemService(NotificationManager::class.java)
            .notify(UPDATE_NOTIFICATION_ID, builder.build())
        stored.edit().putString(KEY_UPDATE_VERSION, version).apply()
    }
}

/** The alarm's receiver: show a promo (if due) and arm the next one. */
class PromoReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        PromoNotifications.maybeShow(context)
    }
}

/** Re-arms the daily alarm after a reboot, when pending intents are gone. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
            PromoNotifications.scheduleNext(context)
        }
    }
}
