package com.rapidcircuitry.ble_tester

import android.app.*
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import androidx.core.app.NotificationCompat

/**
 * Medical-grade foreground service for BLE monitoring.
 *
 * Resilience layers:
 * 1. START_STICKY → Android restarts the service if the process is killed
 * 2. Partial wake lock → CPU stays active during screen-off
 * 3. Notification auto-refresh → re-posts every 10s if swiped on OEM ROMs
 * 4. AlarmManager restart → schedules restart in onTaskRemoved / onDestroy
 * 5. BootReceiver → restarts after device reboot
 * 6. stopWithTask="false" in manifest → survives app swipe
 */
class BleForegroundService : Service() {

    companion object {
        private const val CHANNEL_ID = "BLE_MED_SERVICE_CH"
        private const val NOTIFICATION_ID = 1
        private const val NOTIFICATION_REFRESH_MS = 10_000L // 10 seconds
        private const val TAG = "BLE_SERVICE"
    }

    private var wakeLock: android.os.PowerManager.WakeLock? = null
    private var serviceStartTime: Long = 0L
    private val handler = Handler(Looper.getMainLooper())

    // Periodic notification re-poster for OEM ROMs that allow swiping ongoing notifications
    private val notificationRefresher = object : Runnable {
        override fun run() {
            try {
                val mgr = getSystemService(NotificationManager::class.java)
                mgr.notify(NOTIFICATION_ID, buildNotification())
            } catch (e: Exception) {
                Log.e(TAG, "Notification refresh error: ${e.message}")
            }
            handler.postDelayed(this, NOTIFICATION_REFRESH_MS)
        }
    }

    // ──────────────────────────────────────────
    // Lifecycle
    // ──────────────────────────────────────────

    override fun onCreate() {
        super.onCreate()
        serviceStartTime = SystemClock.elapsedRealtime()
        createNotificationChannel()
        acquireWakeLock()
        Log.d(TAG, "onCreate — service created")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        Log.d(TAG, "onStartCommand — promoting to foreground")

        val notification = buildNotification()
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(NOTIFICATION_ID, notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }

        // Start periodic notification refresh (OEM resilience)
        handler.removeCallbacks(notificationRefresher)
        handler.postDelayed(notificationRefresher, NOTIFICATION_REFRESH_MS)

        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        Log.d(TAG, "onTaskRemoved — scheduling restart via AlarmManager")
        scheduleRestart(requestCode = 1)
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        Log.d(TAG, "onDestroy — cleaning up and scheduling restart")
        handler.removeCallbacks(notificationRefresher)
        releaseWakeLock()
        scheduleRestart(requestCode = 2)
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    // ──────────────────────────────────────────
    // Notification
    // ──────────────────────────────────────────

    private fun buildNotification(): Notification {
        val elapsed = SystemClock.elapsedRealtime() - serviceStartTime
        val hours = (elapsed / 3_600_000).toInt()
        val minutes = ((elapsed % 3_600_000) / 60_000).toInt()
        val elapsedText = if (hours > 0) "Running for ${hours}h ${minutes}m" else "Running for ${minutes}m"

        // Tap opens the app
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            this, 0, openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Medical monitoring active")
            .setContentText(elapsedText)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .build()

        // Belt-and-suspenders: force system-level non-dismissible flags
        notification.flags = notification.flags or
            Notification.FLAG_ONGOING_EVENT or
            Notification.FLAG_NO_CLEAR or
            Notification.FLAG_FOREGROUND_SERVICE

        return notification
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Medical BLE Monitoring",
                NotificationManager.IMPORTANCE_LOW   // Silent, persistent
            ).apply {
                description = "Keeps BLE connection alive for medical monitoring"
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            getSystemService(NotificationManager::class.java)
                .createNotificationChannel(channel)
        }
    }

    // ──────────────────────────────────────────
    // Wake Lock
    // ──────────────────────────────────────────

    private fun acquireWakeLock() {
        val pm = getSystemService(Context.POWER_SERVICE) as android.os.PowerManager
        wakeLock = pm.newWakeLock(
            android.os.PowerManager.PARTIAL_WAKE_LOCK,
            "BLETester::MedicalMonitorWakeLock"
        ).apply {
            acquire(8 * 60 * 60 * 1000L) // 8 hours
        }
        Log.d(TAG, "Wake lock acquired (8h timeout)")
    }

    private fun releaseWakeLock() {
        if (wakeLock?.isHeld == true) {
            wakeLock?.release()
            Log.d(TAG, "Wake lock released")
        }
    }

    // ──────────────────────────────────────────
    // Self-restart via AlarmManager
    // ──────────────────────────────────────────

    private fun scheduleRestart(requestCode: Int) {
        try {
            val restartIntent = Intent(applicationContext, BleForegroundService::class.java)
            val pi = PendingIntent.getService(
                applicationContext, requestCode, restartIntent,
                PendingIntent.FLAG_ONE_SHOT or PendingIntent.FLAG_IMMUTABLE
            )
            val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
            am.set(
                AlarmManager.ELAPSED_REALTIME_WAKEUP,
                SystemClock.elapsedRealtime() + 1000,
                pi
            )
            Log.d(TAG, "Restart scheduled (requestCode=$requestCode)")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to schedule restart: ${e.message}")
        }
    }
}
