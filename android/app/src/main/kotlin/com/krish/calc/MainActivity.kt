package com.krish.calc

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.view.SoundEffectConstants
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import java.util.Locale
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.sin

class MainActivity : FlutterFragmentActivity() {
    companion object {
        const val PREFS_NAME = "krishcalc_floating_prefs"
        const val KEY_NOTE_TEXT = "note_text"
        private const val REQ_RECORD_AUDIO = 4101
        private const val REQ_SPEECH_INTENT = 4102
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var voiceChannel: MethodChannel? = null

    private var pendingPermGranted: (() -> Unit)? = null
    private var pendingPermDenied: ((Boolean) -> Unit)? = null

    private var speechRecognizer: SpeechRecognizer? = null
    private var isListeningSpeech = false
    private var hasSpeechPartialOrFinal = false
    private var speechDialogFallbackTried = false

    private var mediaRecorder: MediaRecorder? = null
    private var recordingFile: File? = null
    private var recordingStartMs: Long = 0L

    private var mediaPlayer: MediaPlayer? = null
    private var playingFilePath: String? = null
    private val playbackTicker = object : Runnable {
        override fun run() {
            val mp = mediaPlayer ?: return
            val path = playingFilePath ?: return
            try {
                if (mp.isPlaying) {
                    voiceChannel?.invokeMethod(
                        "onPlaybackPosition",
                        mapOf(
                            "filePath" to path,
                            "positionMs" to mp.currentPosition,
                            "durationMs" to mp.duration,
                        ),
                    )
                    mainHandler.postDelayed(this, 150L)
                }
            } catch (_: Throwable) {}
        }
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

    private fun getAppSigningSha1(): String? {
        return try {
            val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val info = packageManager.getPackageInfo(
                    packageName,
                    PackageManager.GET_SIGNING_CERTIFICATES,
                )
                val signingInfo = info.signingInfo
                if (signingInfo == null) {
                    null
                } else if (signingInfo.hasMultipleSigners()) {
                    signingInfo.apkContentsSigners
                } else {
                    signingInfo.signingCertificateHistory
                }
            } else {
                @Suppress("DEPRECATION")
                val info = packageManager.getPackageInfo(
                    packageName,
                    PackageManager.GET_SIGNATURES,
                )
                @Suppress("DEPRECATION")
                info.signatures
            }
            val cert = signatures?.firstOrNull() ?: return null
            val md = MessageDigest.getInstance("SHA-1")
            md.digest(cert.toByteArray()).joinToString(":") { "%02X".format(it) }
        } catch (_: Throwable) {
            null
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
                    "getAppSigningSha1" -> {
                        result.success(getAppSigningSha1())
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
                    "shareToWhatsApp" -> {
                        val title = call.argument<String>("title") ?: "smart_calc_note"
                        val text = call.argument<String>("text") ?: ""
                        val audioPaths = call.argument<List<String>>("audioPaths") ?: emptyList()
                        result.success(shareNoteFileToWhatsApp(title, text, audioPaths))
                    }
                    "shareAttachmentToWhatsApp" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val filename = call.argument<String>("filename") ?: "smart_calc_note.png"
                        val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
                        val text = call.argument<String>("text") ?: ""
                        if (bytes != null) {
                            result.success(shareBinaryToWhatsApp(bytes, filename, mimeType, text))
                        } else {
                            result.success("error")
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

        val vChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.krish.calc/voice")
        voiceChannel = vChannel
        vChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "isSpeechAvailable" -> {
                    val available = SpeechRecognizer.isRecognitionAvailable(this) ||
                        Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                            .resolveActivity(packageManager) != null
                    result.success(available)
                }
                "startVoiceTyping" -> handleStartVoiceTyping(call.argument<String>("localeId"), result)
                "stopVoiceTyping" -> {
                    try {
                        speechRecognizer?.stopListening()
                    } catch (_: Throwable) {}
                    result.success(true)
                }
                "cancelVoiceTyping" -> {
                    cleanupSpeechRecognizer()
                    voiceChannel?.invokeMethod("onVoiceTypingState", mapOf("state" to "done"))
                    result.success(true)
                }
                "startAudioRecording" -> handleStartAudioRecording(result)
                "stopAudioRecording" -> handleStopAudioRecording(result)
                "cancelAudioRecording" -> {
                    cleanupMediaRecorder(deleteFile = true)
                    result.success(true)
                }
                "startAudioPlayback" -> {
                    val path = call.argument<String>("filePath")
                    val posMs = call.argument<Int>("positionMs") ?: 0
                    if (path.isNullOrBlank()) {
                        result.error("invalid_arg", "Missing filePath.", null)
                    } else {
                        handleStartAudioPlayback(path, posMs, result)
                    }
                }
                "pauseAudioPlayback" -> {
                    var pos = 0
                    try {
                        val mp = mediaPlayer
                        if (mp != null && mp.isPlaying) {
                            mp.pause()
                            pos = mp.currentPosition
                        }
                        mainHandler.removeCallbacks(playbackTicker)
                    } catch (_: Throwable) {}
                    result.success(pos)
                }
                "stopAudioPlayback" -> {
                    cleanupMediaPlayer()
                    result.success(true)
                }
                "deleteAudioFile" -> {
                    val path = call.argument<String>("filePath")
                    if (!path.isNullOrBlank()) {
                        if (playingFilePath == path) {
                            cleanupMediaPlayer()
                        }
                        val deleted = try {
                            File(path).let { if (it.exists()) it.delete() else true }
                        } catch (_: Throwable) {
                            false
                        }
                        result.success(deleted)
                    } else {
                        result.success(false)
                    }
                }
                "openAppSettings" -> {
                    try {
                        val intent = Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.parse("package:$packageName")
                        )
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Throwable) {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun ensureRecordPermission(
        onGranted: () -> Unit,
        onDenied: (permanentlyDenied: Boolean) -> Unit,
    ) {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
            onGranted()
            return
        }
        pendingPermDenied?.invoke(false)
        pendingPermGranted = onGranted
        pendingPermDenied = onDenied
        requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQ_RECORD_AUDIO)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_RECORD_AUDIO) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            val onGrant = pendingPermGranted
            val onDeny = pendingPermDenied
            pendingPermGranted = null
            pendingPermDenied = null
            if (granted) {
                onGrant?.invoke()
            } else {
                val permDenied = !shouldShowRequestPermissionRationale(Manifest.permission.RECORD_AUDIO)
                onDeny?.invoke(permDenied)
            }
        }
    }

    private fun handleStartVoiceTyping(localeId: String?, result: MethodChannel.Result) {
        if (mediaRecorder != null) {
            result.error("busy_recording", "Stop audio recording before starting voice typing.", null)
            return
        }
        ensureRecordPermission(
            onGranted = {
                startSpeechSession(localeId, result)
            },
            onDenied = { permDenied ->
                result.error(
                    if (permDenied) "permission_permanently_denied" else "permission_denied",
                    "Microphone permission is required for voice typing.",
                    null,
                )
            },
        )
    }

    private fun createSpeechIntent(localeId: String?): Intent {
        return Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)
            putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, packageName)
            val langTag = if (!localeId.isNullOrBlank()) localeId else Locale.getDefault().toLanguageTag()
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, langTag)
            putExtra(RecognizerIntent.EXTRA_PROMPT, "Speak calculation or note")
        }
    }

    private fun launchSpeechIntentDialog(localeId: String?): Boolean {
        val intent = createSpeechIntent(localeId)
        if (intent.resolveActivity(packageManager) == null) {
            return false
        }
        return try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQ_SPEECH_INTENT)
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun startSpeechSession(localeId: String?, result: MethodChannel.Result) {
        cleanupSpeechRecognizer()
        hasSpeechPartialOrFinal = false
        speechDialogFallbackTried = false

        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            if (launchSpeechIntentDialog(localeId)) {
                isListeningSpeech = true
                voiceChannel?.invokeMethod("onVoiceTypingState", mapOf("state" to "ready"))
                result.success(mapOf("started" to true, "mode" to "dialog"))
            } else {
                result.error(
                    "speech_unavailable",
                    "Speech recognition service is unavailable on this device. You can still record audio notes.",
                    null,
                )
            }
            return
        }

        try {
            val sr = SpeechRecognizer.createSpeechRecognizer(this)
            speechRecognizer = sr
            isListeningSpeech = true
            voiceChannel?.invokeMethod("onVoiceTypingState", mapOf("state" to "starting"))

            sr.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {
                    voiceChannel?.invokeMethod("onVoiceTypingState", mapOf("state" to "ready"))
                }

                override fun onBeginningOfSpeech() {
                    voiceChannel?.invokeMethod("onVoiceTypingState", mapOf("state" to "speaking"))
                }

                override fun onRmsChanged(rmsdB: Float) {
                    voiceChannel?.invokeMethod("onVoiceTypingRms", mapOf("rms" to rmsdB.toDouble()))
                }

                override fun onBufferReceived(buffer: ByteArray?) {}

                override fun onEndOfSpeech() {
                    voiceChannel?.invokeMethod("onVoiceTypingState", mapOf("state" to "processing"))
                }

                override fun onError(error: Int) {
                    if (!hasSpeechPartialOrFinal && !speechDialogFallbackTried &&
                        (error == SpeechRecognizer.ERROR_CLIENT || error == SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS)
                    ) {
                        speechDialogFallbackTried = true
                        cleanupSpeechRecognizer()
                        if (launchSpeechIntentDialog(localeId)) {
                            isListeningSpeech = true
                            voiceChannel?.invokeMethod("onVoiceTypingState", mapOf("state" to "ready"))
                            return
                        }
                    }

                    isListeningSpeech = false
                    cleanupSpeechRecognizer()
                    val msg = when (error) {
                        SpeechRecognizer.ERROR_NO_MATCH,
                        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "No speech detected. Please speak clearly and try again."
                        SpeechRecognizer.ERROR_AUDIO -> "Could not access microphone audio."
                        SpeechRecognizer.ERROR_NETWORK,
                        SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "Network error during voice recognition."
                        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "Microphone permission is required."
                        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "Speech recognizer is busy. Try again."
                        else -> "Voice typing could not complete (code $error)."
                    }
                    voiceChannel?.invokeMethod(
                        "onVoiceTypingError",
                        mapOf("code" to error.toString(), "message" to msg),
                    )
                    voiceChannel?.invokeMethod("onVoiceTypingState", mapOf("state" to "done"))
                }

                override fun onResults(results: Bundle?) {
                    isListeningSpeech = false
                    val list = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        ?.map { it.trim() }
                        ?.filter { it.isNotEmpty() }
                        ?: emptyList()
                    val spoken = list.firstOrNull().orEmpty()
                    cleanupSpeechRecognizer()
                    if (spoken.isNotEmpty()) {
                        hasSpeechPartialOrFinal = true
                        voiceChannel?.invokeMethod(
                            "onVoiceTypingResult",
                            mapOf("text" to spoken, "candidates" to list),
                        )
                    } else {
                        voiceChannel?.invokeMethod(
                            "onVoiceTypingError",
                            mapOf("code" to "empty", "message" to "No speech detected. Please try again."),
                        )
                    }
                    voiceChannel?.invokeMethod("onVoiceTypingState", mapOf("state" to "done"))
                }

                override fun onPartialResults(partialResults: Bundle?) {
                    val list = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    val partial = list?.firstOrNull()?.trim().orEmpty()
                    if (partial.isNotEmpty()) {
                        hasSpeechPartialOrFinal = true
                        voiceChannel?.invokeMethod("onVoiceTypingPartial", mapOf("text" to partial))
                    }
                }

                override fun onEvent(eventType: Int, params: Bundle?) {}
            })

            sr.startListening(createSpeechIntent(localeId))
            result.success(mapOf("started" to true, "mode" to "inline"))
        } catch (t: Throwable) {
            cleanupSpeechRecognizer()
            if (launchSpeechIntentDialog(localeId)) {
                isListeningSpeech = true
                voiceChannel?.invokeMethod("onVoiceTypingState", mapOf("state" to "ready"))
                result.success(mapOf("started" to true, "mode" to "dialog"))
            } else {
                result.error("speech_error", t.message ?: "Failed to start voice typing.", null)
            }
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_SPEECH_INTENT) {
            isListeningSpeech = false
            if (resultCode == Activity.RESULT_OK && data != null) {
                val list = data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
                    ?.map { it.trim() }
                    ?.filter { it.isNotEmpty() }
                    ?: emptyList()
                val spoken = list.firstOrNull().orEmpty()
                if (spoken.isNotEmpty()) {
                    voiceChannel?.invokeMethod(
                        "onVoiceTypingResult",
                        mapOf("text" to spoken, "candidates" to list),
                    )
                }
            }
            voiceChannel?.invokeMethod("onVoiceTypingState", mapOf("state" to "done"))
        }
    }

    private fun cleanupSpeechRecognizer() {
        isListeningSpeech = false
        try {
            speechRecognizer?.cancel()
            speechRecognizer?.destroy()
        } catch (_: Throwable) {}
        speechRecognizer = null
    }

    private fun handleStartAudioRecording(result: MethodChannel.Result) {
        if (isListeningSpeech) {
            cleanupSpeechRecognizer()
            voiceChannel?.invokeMethod("onVoiceTypingState", mapOf("state" to "done"))
        }
        cleanupMediaPlayer()
        ensureRecordPermission(
            onGranted = {
                try {
                    cleanupMediaRecorder(deleteFile = true)
                    val dir = File(filesDir, "voice_notes").apply { mkdirs() }
                    val outFile = File(dir, "voice_${System.currentTimeMillis()}.m4a")
                    val recorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        MediaRecorder(this)
                    } else {
                        @Suppress("DEPRECATION")
                        MediaRecorder()
                    }
                    recorder.apply {
                        setAudioSource(MediaRecorder.AudioSource.MIC)
                        setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                        setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                        setAudioEncodingBitRate(96000)
                        setAudioSamplingRate(44100)
                        setOutputFile(outFile.absolutePath)
                        prepare()
                        start()
                    }
                    mediaRecorder = recorder
                    recordingFile = outFile
                    recordingStartMs = SystemClock.elapsedRealtime()
                    result.success(mapOf("started" to true, "filePath" to outFile.absolutePath))
                } catch (t: Throwable) {
                    cleanupMediaRecorder(deleteFile = true)
                    result.error("recorder_error", t.message ?: "Unable to start audio recording.", null)
                }
            },
            onDenied = { permDenied ->
                result.error(
                    if (permDenied) "permission_permanently_denied" else "permission_denied",
                    "Microphone permission is required to record voice notes.",
                    null,
                )
            },
        )
    }

    private fun handleStopAudioRecording(result: MethodChannel.Result) {
        val recorder = mediaRecorder
        val file = recordingFile
        if (recorder == null || file == null) {
            result.success(null)
            return
        }
        val elapsedMs = (SystemClock.elapsedRealtime() - recordingStartMs).coerceAtLeast(0L)
        var stoppedOk = false
        try {
            recorder.stop()
            stoppedOk = true
        } catch (_: Throwable) {
            stoppedOk = false
        } finally {
            try {
                recorder.release()
            } catch (_: Throwable) {}
            mediaRecorder = null
        }

        if (!stoppedOk || !file.exists() || file.length() == 0L) {
            try {
                if (file.exists()) file.delete()
            } catch (_: Throwable) {}
            recordingFile = null
            result.error("recording_too_short", "Recording was too short to save. Please try again.", null)
            return
        }

        recordingFile = null
        result.success(
            mapOf(
                "filePath" to file.absolutePath,
                "durationMs" to elapsedMs.toInt(),
            ),
        )
    }

    private fun cleanupMediaRecorder(deleteFile: Boolean) {
        try {
            mediaRecorder?.stop()
        } catch (_: Throwable) {}
        try {
            mediaRecorder?.release()
        } catch (_: Throwable) {}
        mediaRecorder = null
        if (deleteFile) {
            try {
                recordingFile?.let { if (it.exists()) it.delete() }
            } catch (_: Throwable) {}
            recordingFile = null
        }
    }

    private fun handleStartAudioPlayback(filePath: String, positionMs: Int, result: MethodChannel.Result) {
        val file = File(filePath)
        if (!file.exists()) {
            result.error("file_missing", "Recorded audio file could not be found.", null)
            return
        }
        cleanupMediaPlayer()
        try {
            val mp = MediaPlayer()
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build(),
            )
            mp.setDataSource(filePath)
            mp.prepare()
            if (positionMs > 0 && positionMs < mp.duration) {
                mp.seekTo(positionMs)
            }
            mp.setOnCompletionListener {
                val finishedPath = playingFilePath
                cleanupMediaPlayer()
                if (finishedPath != null) {
                    voiceChannel?.invokeMethod("onPlaybackComplete", mapOf("filePath" to finishedPath))
                }
            }
            mp.start()
            mediaPlayer = mp
            playingFilePath = filePath
            mainHandler.post(playbackTicker)
            result.success(
                mapOf(
                    "playing" to true,
                    "durationMs" to mp.duration,
                ),
            )
        } catch (t: Throwable) {
            cleanupMediaPlayer()
            result.error("playback_error", t.message ?: "Unable to play audio clip.", null)
        }
    }

    private fun cleanupMediaPlayer() {
        mainHandler.removeCallbacks(playbackTicker)
        playingFilePath = null
        try {
            mediaPlayer?.stop()
        } catch (_: Throwable) {}
        try {
            mediaPlayer?.release()
        } catch (_: Throwable) {}
        mediaPlayer = null
    }

    private fun shareNoteFileToWhatsApp(
        title: String,
        text: String,
        audioPaths: List<String>,
    ): String {
        val uris = ArrayList<Uri>()
        val authority = "$packageName.note_file_provider"
        val cleanTitle = title.replace(Regex("[^a-zA-Z0-9._ -]"), "_").trim()
        val fileBase = if (cleanTitle.isEmpty()) "smart_calc_note" else cleanTitle

        try {
            val shareDir = File(cacheDir, "shared_notes").apply { mkdirs() }
            if (text.isNotBlank() || audioPaths.isEmpty()) {
                val noteFile = File(shareDir, "$fileBase.txt")
                noteFile.writeText(text)
                uris.add(FileProvider.getUriForFile(this, authority, noteFile))
            }
            for (path in audioPaths) {
                val f = File(path)
                if (f.exists()) {
                    uris.add(FileProvider.getUriForFile(this, authority, f))
                }
            }
        } catch (_: Throwable) {
            return "error"
        }

        val waPackages = listOf("com.whatsapp", "com.whatsapp.w4b")
        for (pkg in waPackages) {
            val intent = if (uris.size <= 1) {
                Intent(Intent.ACTION_SEND).apply {
                    type = if (uris.isNotEmpty() && audioPaths.isNotEmpty() && text.isBlank()) "audio/*" else "text/plain"
                    if (uris.isNotEmpty()) {
                        putExtra(Intent.EXTRA_STREAM, uris[0])
                    }
                    if (text.isNotBlank()) {
                        putExtra(Intent.EXTRA_TEXT, text)
                    }
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    setPackage(pkg)
                }
            } else {
                Intent(Intent.ACTION_SEND_MULTIPLE).apply {
                    type = "*/*"
                    putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
                    if (text.isNotBlank()) {
                        putExtra(Intent.EXTRA_TEXT, text)
                    }
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    setPackage(pkg)
                }
            }
            if (intent.resolveActivity(packageManager) != null) {
                return try {
                    startActivity(intent)
                    "whatsapp"
                } catch (_: Throwable) {
                    "error"
                }
            }
        }
        return "not_installed"
    }

    private fun shareBinaryToWhatsApp(
        bytes: ByteArray,
        filename: String,
        mimeType: String,
        text: String,
    ): String {
        val safeName = filename.replace(Regex("[^a-zA-Z0-9._ -]"), "_").trim()
            .ifEmpty { "smart_calc_export.bin" }
        val uri: Uri
        try {
            val shareDir = File(cacheDir, "shared_notes").apply { mkdirs() }
            val outFile = File(shareDir, safeName)
            outFile.writeBytes(bytes)
            uri = FileProvider.getUriForFile(this, "$packageName.note_file_provider", outFile)
        } catch (_: Throwable) {
            return "error"
        }

        val waPackages = listOf("com.whatsapp", "com.whatsapp.w4b")
        for (pkg in waPackages) {
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = mimeType
                putExtra(Intent.EXTRA_STREAM, uri)
                if (text.isNotBlank()) {
                    putExtra(Intent.EXTRA_TEXT, text)
                }
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                setPackage(pkg)
            }
            if (intent.resolveActivity(packageManager) != null) {
                return try {
                    startActivity(intent)
                    "whatsapp"
                } catch (_: Throwable) {
                    "error"
                }
            }
        }
        return "not_installed"
    }

    override fun onDestroy() {
        cleanupSpeechRecognizer()
        cleanupMediaRecorder(deleteFile = true)
        cleanupMediaPlayer()
        pendingPermGranted = null
        pendingPermDenied = null
        voiceChannel?.setMethodCallHandler(null)
        voiceChannel = null
        super.onDestroy()
    }
}
