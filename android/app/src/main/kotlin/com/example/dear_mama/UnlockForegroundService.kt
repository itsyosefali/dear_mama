package com.example.dear_mama

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat

class UnlockForegroundService : Service() {
    private val CHANNEL_ID = "mama_bg_service"
    private val NOTIF_ID = 2001
    private val TAG = "MamaUnlockSvc"

    private val unlockReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent?) {
            try {
                val action = intent?.action ?: return
                if (action == Intent.ACTION_USER_PRESENT) {
                    val appCtx = context.applicationContext
                    val prefs = appCtx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                    val message = computePopupTextFromPrefs(prefs)
                    if (!message.isNullOrBlank()) {
                        showFullScreenNotification(appCtx, message)
                    }
                }
            } catch (t: Throwable) {
                android.util.Log.e(TAG, "Error handling USER_PRESENT broadcast", t)
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        createChannel()
        val notification = buildNotification()
        startForeground(NOTIF_ID, notification)
        // Register for USER_PRESENT to be notified when the device is unlocked
        registerReceiver(unlockReceiver, IntentFilter(Intent.ACTION_USER_PRESENT))
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        return START_STICKY
    }

    override fun onDestroy() {
        try {
            unregisterReceiver(unlockReceiver)
        } catch (_: Exception) { }
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "MamaPop Background",
                NotificationManager.IMPORTANCE_MIN
            ).apply {
                description = "Keeps MamaPop running to detect unlock events"
                setShowBadge(false)
            }
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(): Notification {
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).apply {
                setAction(Intent.ACTION_MAIN)
                addCategory(Intent.CATEGORY_LAUNCHER)
            },
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("MamaPop is watching unlocks")
            .setContentText("Tap to open")
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .build()
    }

    private fun showFullScreenNotification(context: Context, content: String) {
        // Notification channel for full-screen alerts
        val fsChannelId = "mama_fullscreen"
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                var channel = nm.getNotificationChannel(fsChannelId)
                if (channel == null) {
                    channel = NotificationChannel(
                        fsChannelId,
                        "Mama Fullscreen",
                        NotificationManager.IMPORTANCE_HIGH
                    )
                    channel.description = "Unlock companion for Mama"
                    nm.createNotificationChannel(channel)
                }
            }

            val contentIntent = PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                    putExtra("from_unlock", true)
                    setAction(Intent.ACTION_MAIN)
                    addCategory(Intent.CATEGORY_LAUNCHER)
                },
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
            )

            val notif = NotificationCompat.Builder(context, fsChannelId)
                .setSmallIcon(android.R.drawable.ic_dialog_info)
                .setContentTitle("MamaPop")
                .setContentText(content.take(40))
                .setStyle(NotificationCompat.BigTextStyle().bigText(content))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setCategory(NotificationCompat.CATEGORY_CALL)
                .setFullScreenIntent(contentIntent, true)
                .setAutoCancel(true)
                .build()

            NotificationManagerCompat.from(context).notify(1001, notif)
        } catch (t: Throwable) {
            // Fallback to a simple high-priority notification if full-screen fails
            android.util.Log.w(TAG, "Falling back to heads-up notification", t)
            try {
                val fallback = NotificationCompat.Builder(context, fsChannelId)
                    .setSmallIcon(android.R.drawable.ic_dialog_info)
                    .setContentTitle("MamaPop")
                    .setContentText(content.take(40))
                    .setStyle(NotificationCompat.BigTextStyle().bigText(content))
                    .setPriority(NotificationCompat.PRIORITY_HIGH)
                    .setAutoCancel(true)
                    .build()
                NotificationManagerCompat.from(context).notify(1002, fallback)
            } catch (_: Throwable) {
                // Give up silently
            }
        }
    }

    private fun computePopupTextFromPrefs(prefs: android.content.SharedPreferences): String? {
        return try {
            // Days gating
            val hasMask = prefs.contains("flutter.mama_active_days_mask")
            val maskBits: Long = try {
                prefs.getLong("flutter.mama_active_days_mask", -1L)
            } catch (_: ClassCastException) {
                prefs.getInt("flutter.mama_active_days_mask", 0).toLong()
            }
            val today = java.util.Calendar.getInstance().get(java.util.Calendar.DAY_OF_WEEK)
            // Map Calendar.SUNDAY(1)..SATURDAY(7) -> Mon=1..Sun=7 mask
            val mon1sun7 = when (today) {
                java.util.Calendar.MONDAY -> 1
                java.util.Calendar.TUESDAY -> 2
                java.util.Calendar.WEDNESDAY -> 3
                java.util.Calendar.THURSDAY -> 4
                java.util.Calendar.FRIDAY -> 5
                java.util.Calendar.SATURDAY -> 6
                else -> 7 // SUNDAY
            }
            val enabled = if (!hasMask) true else ((maskBits and (1L shl (mon1sun7 - 1))) != 0L)
            if (!enabled) return null

            // Lines selection
            val full = prefs.getString("flutter.mama_active_message_text", null)?.trim()
            if (full.isNullOrEmpty()) return null
            val csv = prefs.getString("flutter.mama_active_selected_lines", null)
            if (csv.isNullOrBlank()) return full // no selection -> all
            val parts = try { csv.split(',').mapNotNull { it.trim().toIntOrNull() }.sorted() } catch (_: Exception) { emptyList<Int>() }
            val lines = full.split('\n').toTypedArray()
            val filtered = parts.mapNotNull { i -> lines.getOrNull(i)?.trim() }.filter { it.isNotEmpty() }
            if (filtered.isEmpty()) return null
            filtered.joinToString("\n")
        } catch (t: Throwable) {
            android.util.Log.e(TAG, "Error computing popup text from prefs", t)
            null
        }
    }
}
