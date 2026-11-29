package com.krish.calc

import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.SoundEffectConstants
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.sin

class MainActivity : FlutterFragmentActivity() {
    companion object {
        const val PREFS_NAME = "krishcalc_floating_prefs"
        const val KEY_NOTE_TEXT = "note_text"
    }

    // Short 10ms damped iOS-style tactile click waveform (44.1 kHz, 16-bit mono)
    private val tickPcm: ShortArray by lazy {
        val sampleRate = 44100
        val count = (sampleRate * 0.010).toInt()
        ShortArray(count) { i ->
            val t = i.toDouble() / sampleRate
            val env = exp(-t * 480.0)
            val tone = sin(2.0 * PI * 1450.0 * t) * 0.65 + sin(2.0 * PI * 2900.0 * t) * 0.35
            (tone * env * 14000.0).toInt().toShort()
        }
    }

    private fun playCrispTick() {
        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        if (am != null && am.ringerMode != AudioManager.RINGER_MODE_NORMAL) {
            return
        }
        try {
            val sysSoundsEnabled = Settings.System.getInt(
                contentResolver,
                Settings.System.SOUND_EFFECTS_ENABLED,
                0
            ) == 1
            if (sysSoundsEnabled) {
                am?.playSoundEffect(SoundEffectConstants.CLICK, 0.7f)
            }
        } catch (_: Throwable) {}

        // Also synthesize subtle crisp iOS keypad tick so feedback stays audible even
        // when OS "Touch sounds" setting is muted.
        Thread {
            try {
                val pcm = tickPcm
                val attrs = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
                val format = AudioFormat.Builder()
                    .setSampleRate(44100)
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build()
                val track = AudioTrack.Builder()
                    .setAudioAttributes(attrs)
                    .setAudioFormat(format)
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .setBufferSizeInBytes(pcm.size * 2)
                    .build()
                track.write(pcm, 0, pcm.size)
                track.play()
                Thread.sleep(25)
                track.stop()
                track.release()
            } catch (_: Throwable) {}
        }.start()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.krish.calc/platform")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "playClickSound" -> {
                        playCrispTick()
                        result.success(true)
                    }
                    "openUrl" -> {
                        val url = call.argument<String>("url")
                        if (!url.isNullOrBlank()) {
                            try {
                                val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                                startActivity(intent)
                                result.success(true)
                            } catch (_: Throwable) {
                                result.success(false)
                            }
                        } else {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.krish.calc/floating")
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
