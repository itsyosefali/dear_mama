package com.example.dear_mama

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.content.ContextCompat

class UnlockReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        if (action == Intent.ACTION_USER_PRESENT) {
            val launchIntent = Intent(context, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                putExtra("from_unlock", true)
                setAction(Intent.ACTION_MAIN)
                addCategory(Intent.CATEGORY_LAUNCHER)
            }
            context.startActivity(launchIntent)
        }
        if (action == Intent.ACTION_BOOT_COMPLETED) {
            // Start the foreground service to keep listening post-boot
            val svc = Intent(context, UnlockForegroundService::class.java)
            ContextCompat.startForegroundService(context, svc)
        }
    }
}
