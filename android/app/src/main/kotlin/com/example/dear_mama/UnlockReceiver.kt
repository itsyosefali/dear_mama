package com.example.dear_mama

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.content.ContextCompat
import androidx.core.app.NotificationManagerCompat
import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import androidx.core.app.NotificationCompat
import android.app.PendingIntent

class UnlockReceiver : BroadcastReceiver() {
    private val TAG = "MamaUnlockRx"
    override fun onReceive(context: Context, intent: Intent?) {
        try {
            val action = intent?.action ?: return
            if (action == Intent.ACTION_USER_PRESENT) {
                val appCtx = context.applicationContext
                val prefs = appCtx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                val content = computePopupTextFromPrefs(prefs)
                if (!content.isNullOrBlank()) showFullScreenNotification(appCtx, content)
            }
            if (action == Intent.ACTION_BOOT_COMPLETED) {
                // Start the foreground service to keep listening post-boot
                val svc = Intent(context, UnlockForegroundService::class.java)
                ContextCompat.startForegroundService(context, svc)
            }
        } catch (t: Throwable) {
            android.util.Log.e(TAG, "Error in UnlockReceiver onReceive", t)
        }
    }

    private fun showFullScreenNotification(context: Context, content: String) {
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
            } catch (_: Throwable) { }
        }
    }

    private fun computePopupTextFromPrefs(prefs: android.content.SharedPreferences): String? {
        return try {
            val hasMask = prefs.contains("flutter.mama_active_days_mask")
            val maskBits: Long = try {
                prefs.getLong("flutter.mama_active_days_mask", -1L)
            } catch (_: ClassCastException) {
                prefs.getInt("flutter.mama_active_days_mask", 0).toLong()
            }
            val today = java.util.Calendar.getInstance().get(java.util.Calendar.DAY_OF_WEEK)
            val mon1sun7 = when (today) {
                java.util.Calendar.MONDAY -> 1
                java.util.Calendar.TUESDAY -> 2
                java.util.Calendar.WEDNESDAY -> 3
                java.util.Calendar.THURSDAY -> 4
                java.util.Calendar.FRIDAY -> 5
                java.util.Calendar.SATURDAY -> 6
                else -> 7
            }
            val enabled = if (!hasMask) true else ((maskBits and (1L shl (mon1sun7 - 1))) != 0L)
            if (!enabled) return null
            val full = prefs.getString("flutter.mama_active_message_text", null)?.trim()
            if (full.isNullOrEmpty()) return null
            val csv = prefs.getString("flutter.mama_active_selected_lines", null)
            if (csv.isNullOrBlank()) return full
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
