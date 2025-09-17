package com.example.dear_mama

import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.Intent
import android.os.Build
import androidx.core.content.ContextCompat

class MainActivity : FlutterActivity() {
	private val CHANNEL = "com.example.dear_mama/intent"

	override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
		super.configureFlutterEngine(flutterEngine)
	// Start background foreground-service for unlock monitoring
	val svc = Intent(this, UnlockForegroundService::class.java)
	ContextCompat.startForegroundService(this, svc)
		MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
			when (call.method) {
				"getInitialIntentExtras" -> {
					val extras = intent?.extras
					val fromUnlock = extras?.getBoolean("from_unlock", false) ?: false
					result.success(mapOf("from_unlock" to fromUnlock))
				}
				else -> result.notImplemented()
			}
		}
	}
}
