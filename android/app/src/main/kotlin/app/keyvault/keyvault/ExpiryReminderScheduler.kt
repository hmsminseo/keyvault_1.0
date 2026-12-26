package app.keyvault.keyvault

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat

/**
 * Daily generic expiry reminder. The notification never names an item, a
 * number, or a date. Scheduling uses AlarmManager so the app does not take a
 * WorkManager dependency.
 */
object ExpiryReminderScheduler {
    const val CHANNEL_ID = "keyvault_expiry"
    const val PREFS = "keyvault_expiry"
    const val KEY_ENABLED = "enabled"
    const val KEY_NOTIFY = "notify"
    const val KEY_TITLE = "title"
    const val KEY_BODY = "body"
    private const val REQUEST = 42
    private const val NOTIFICATION_ID = 42

    fun save(
        context: Context,
        enabled: Boolean,
        notify: Boolean,
        title: String,
        body: String,
    ) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(KEY_ENABLED, enabled)
            .putBoolean(KEY_NOTIFY, notify)
            .putString(KEY_TITLE, title)
            .putString(KEY_BODY, body)
            .apply()
        if (enabled) {
            schedule(context)
        } else {
            cancel(context)
        }
    }

    fun schedule(context: Context) {
        ensureChannel(context)
        val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pending = pending(context)
        val trigger = System.currentTimeMillis() + 60_000L
        alarm.setInexactRepeating(
            AlarmManager.RTC_WAKEUP,
            trigger,
            AlarmManager.INTERVAL_DAY,
            pending,
        )
    }

    fun cancel(context: Context) {
        val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarm.cancel(pending(context))
    }

    fun postIfNeeded(context: Context) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_ENABLED, false) || !prefs.getBoolean(KEY_NOTIFY, false)) {
            return
        }
        if (Build.VERSION.SDK_INT >= 33 &&
            ContextCompat.checkSelfPermission(
                context,
                android.Manifest.permission.POST_NOTIFICATIONS,
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        ensureChannel(context)
        val fallbackTitle = context.getString(R.string.app_name)
        val title = prefs.getString(KEY_TITLE, fallbackTitle) ?: fallbackTitle
        val body = prefs.getString(KEY_BODY, "") ?: ""
        val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
        val content = PendingIntent.getActivity(
            context,
            0,
            launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setContentTitle(title)
            .setContentText(body)
            .setContentIntent(content)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .build()
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(NOTIFICATION_ID, notification)
    }

    private fun pending(context: Context): PendingIntent {
        val intent = Intent(context, ExpiryReminderReceiver::class.java)
        return PendingIntent.getBroadcast(
            context,
            REQUEST,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return
        }
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channel = NotificationChannel(
            CHANNEL_ID,
            context.getString(R.string.app_name),
            NotificationManager.IMPORTANCE_DEFAULT,
        )
        manager.createNotificationChannel(channel)
    }
}

class ExpiryReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action == Intent.ACTION_BOOT_COMPLETED) {
            val prefs = context.getSharedPreferences(
                ExpiryReminderScheduler.PREFS,
                Context.MODE_PRIVATE,
            )
            if (prefs.getBoolean(ExpiryReminderScheduler.KEY_ENABLED, false)) {
                ExpiryReminderScheduler.schedule(context)
            }
            return
        }
        ExpiryReminderScheduler.postIfNeeded(context)
    }
}
