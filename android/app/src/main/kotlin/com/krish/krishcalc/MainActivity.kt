package com.krish.krishcalc

import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.SoundEffectConstants
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    companion object {
        const val PREFS_NAME = "krishcalc_floating_prefs"
        const val KEY_NOTE_TEXT = "note_text"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.krish.krishcalc/platform")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "playClickSound" -> {
                        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                        am?.playSoundEffect(SoundEffectConstants.CLICK)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.krish.krishcalc/floating")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasOverlayPermission" -> {
                        val ok = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            Settings.canDrawOverlays(this)
                        } else {
                            true
                        }
                        result.success(ok)
                    }
                    "requestOverlayPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
                            !Settings.canDrawOverlays(this)
                        ) {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:$packageName")
                            )
                            startActivity(intent)
                        }
                        result.success(true)
                    }
                    "showFloatingWidget" -> {
                        val opacity = (call.argument<Double>("opacity") ?: 0.85).toFloat()
                        val text = call.argument<String>("text") ?: ""
                        getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                            .edit()
                            .putString(KEY_NOTE_TEXT, text)
                            .apply()

                        val svcIntent = Intent(this, FloatingWidgetService::class.java).apply {
                            putExtra("opacity", opacity)
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            startForegroundService(svcIntent)
                        } else {
                            startService(svcIntent)
                        }
                        result.success(true)
                    }
                    "hideFloatingWidget" -> {
                        stopService(Intent(this, FloatingWidgetService::class.java))
                        result.success(true)
                    }
                    "syncNoteText" -> {
                        val text = call.argument<String>("text") ?: ""
                        getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                            .edit()
                            .putString(KEY_NOTE_TEXT, text)
                            .apply()
                        result.success(true)
                    }
                    "readNoteText" -> {
                        val text = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                            .getString(KEY_NOTE_TEXT, null)
                        result.success(text)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
