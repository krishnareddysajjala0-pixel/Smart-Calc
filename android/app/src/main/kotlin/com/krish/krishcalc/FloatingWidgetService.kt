package com.krish.krishcalc

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.os.Build
import android.os.IBinder
import android.text.Editable
import android.text.TextWatcher
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.EditText
import android.widget.ImageButton
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import kotlin.math.pow

class FloatingWidgetService : Service() {
    private lateinit var windowManager: WindowManager
    private var rootView: View? = null
    private lateinit var params: WindowManager.LayoutParams

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        startForeground(1099, buildNotification())
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val opacity = intent?.getFloatExtra("opacity", 0.85f) ?: 0.85f
        if (rootView == null) {
            createOverlay(opacity)
        } else {
            rootView?.alpha = opacity
        }
        return START_STICKY
    }

    override fun onDestroy() {
        rootView?.let { windowManager.removeView(it) }
        rootView = null
        super.onDestroy()
    }

    private fun buildNotification(): Notification {
        val channelId = "krishcalc_floating_channel"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(
                channelId,
                "Smart Calc Floating Widget",
                NotificationManager.IMPORTANCE_LOW
            )
            val nm = getSystemService(NotificationManager::class.java)
            nm?.createNotificationChannel(ch)
        }
        val openIntent = Intent(this, MainActivity::class.java)
        val pi = PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setContentTitle("Smart Calc Floating Calculator")
            .setContentText("Tap to open Smart Calc")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentIntent(pi)
            .build()
    }

    private fun createOverlay(opacity: Float) {
        val density = resources.displayMetrics.density
        val widthPx = (280 * density).toInt()
        val heightPx = (300 * density).toInt()

        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        params = WindowManager.LayoutParams(
            widthPx,
            heightPx,
            type,
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = (30 * density).toInt()
            y = (100 * density).toInt()
        }

        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.parseColor("#E6FFFFFF"))
            alpha = opacity
        }

        // Top drag header
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setBackgroundColor(Color.parseColor("#283593"))
            setPadding((6 * density).toInt(), (4 * density).toInt(), (6 * density).toInt(), (4 * density).toInt())
            gravity = Gravity.CENTER_VERTICAL
        }

        val closeBtn = ImageButton(this).apply {
            setImageResource(android.R.drawable.ic_menu_close_clear_cancel)
            setBackgroundColor(Color.TRANSPARENT)
            setColorFilter(Color.WHITE)
            setOnClickListener { stopSelf() }
        }
        val titleTv = TextView(this).apply {
            text = "Smart Calc"
            setTextColor(Color.WHITE)
            textSize = 14f
            gravity = Gravity.CENTER
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        }
        header.addView(closeBtn, LinearLayout.LayoutParams((32 * density).toInt(), (32 * density).toInt()))
        header.addView(titleTv)

        var initX = 0
        var initY = 0
        var touchX = 0f
        var touchY = 0f
        header.setOnTouchListener { _, ev ->
            when (ev.action) {
                MotionEvent.ACTION_DOWN -> {
                    initX = params.x
                    initY = params.y
                    touchX = ev.rawX
                    touchY = ev.rawY
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    params.x = initX + (ev.rawX - touchX).toInt()
                    params.y = initY + (ev.rawY - touchY).toInt()
                    windowManager.updateViewLayout(container, params)
                    true
                }
                else -> false
            }
        }

        // Action row (+, open app, clear)
        val toolbar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setBackgroundColor(Color.parseColor("#E0E0E0"))
            setPadding((6 * density).toInt(), (2 * density).toInt(), (6 * density).toInt(), (2 * density).toInt())
        }
        val launchBtn = TextView(this).apply {
            text = "OPEN APP"
            setTextColor(Color.parseColor("#283593"))
            textSize = 12f
            setPadding((8 * density).toInt(), (6 * density).toInt(), (8 * density).toInt(), (6 * density).toInt())
            setOnClickListener {
                val i = Intent(this@FloatingWidgetService, MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(i)
                stopSelf()
            }
        }
        val clearBtn = TextView(this).apply {
            text = "CLEAR"
            setTextColor(Color.parseColor("#E11D48"))
            textSize = 12f
            setPadding((8 * density).toInt(), (6 * density).toInt(), (8 * density).toInt(), (6 * density).toInt())
        }
        toolbar.addView(launchBtn)
        toolbar.addView(View(this), LinearLayout.LayoutParams(0, 1, 1f))
        toolbar.addView(clearBtn)

        // Editor + Results split inside ScrollView
        val scroll = ScrollView(this)
        val bodyRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
        }
        val lineNoTv = TextView(this).apply {
            textSize = 13f
            setTextColor(Color.parseColor("#B71C1C"))
            setPadding((6 * density).toInt(), (6 * density).toInt(), (4 * density).toInt(), (6 * density).toInt())
            gravity = Gravity.END
        }
        val prefs = getSharedPreferences(MainActivity.PREFS_NAME, Context.MODE_PRIVATE)
        val initialText = prefs.getString(MainActivity.KEY_NOTE_TEXT, "") ?: ""

        val editText = EditText(this).apply {
            setText(initialText)
            setTextColor(Color.BLACK)
            textSize = 14f
            setBackgroundColor(Color.TRANSPARENT)
            setPadding((6 * density).toInt(), (6 * density).toInt(), (6 * density).toInt(), (6 * density).toInt())
            gravity = Gravity.TOP or Gravity.START
        }
        val resultsTv = TextView(this).apply {
            textSize = 14f
            setTextColor(Color.BLACK)
            setPadding((6 * density).toInt(), (6 * density).toInt(), (6 * density).toInt(), (6 * density).toInt())
        }

        fun recalc(text: String) {
            prefs.edit().putString(MainActivity.KEY_NOTE_TEXT, text).apply()
            val lines = text.split("\n")
            val lineNums = StringBuilder()
            val resOut = StringBuilder()
            val prevVals = mutableListOf<Double?>()
            for (i in lines.indices) {
                lineNums.append("${i + 1}\n")
                val v = evalSimpleLine(lines[i], prevVals)
                prevVals.add(v)
                if (v != null && !v.isNaN() && !v.isInfinite()) {
                    val str = if (v == v.toLong().toDouble()) "${v.toLong()}" else String.format("%.4f", v).trimEnd('0').trimEnd('.')
                    resOut.append("$str\n")
                } else {
                    resOut.append("\n")
                }
            }
            lineNoTv.text = lineNums.toString()
            resultsTv.text = resOut.toString()
        }

        recalc(initialText)
        editText.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {}
            override fun afterTextChanged(s: Editable?) {
                recalc(s?.toString() ?: "")
            }
        })
        clearBtn.setOnClickListener { editText.setText("") }

        bodyRow.addView(lineNoTv, LinearLayout.LayoutParams((28 * density).toInt(), LinearLayout.LayoutParams.WRAP_CONTENT))
        bodyRow.addView(editText, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 2f))
        bodyRow.addView(resultsTv, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))
        scroll.addView(bodyRow)

        container.addView(header)
        container.addView(toolbar)
        container.addView(scroll, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f))

        rootView = container
        windowManager.addView(container, params)
    }

    private fun evalSimpleLine(raw: String, prevVals: List<Double?>): Double? {
        var s = raw.substringBefore("//").substringBefore(";").substringAfter(":").trim()
        if (s.isEmpty()) return null
        s = s.replace(Regex("\\$(\\d+)")) { m ->
            val idx = (m.groupValues[1].toIntOrNull() ?: 0) - 1
            if (idx in prevVals.indices && prevVals[idx] != null) prevVals[idx].toString() else m.value
        }
        s = s.replace("×", "*").replace("÷", "/").replace("$", "")
        s = s.replace(Regex("[a-zA-Z]+"), " ")
        return try {
            SimpleMiniParser(s).parse()
        } catch (_: Exception) {
            null
        }
    }

    private class SimpleMiniParser(private val s: String) {
        private var pos = 0
        fun parse(): Double? {
            skipWs()
            if (pos >= s.length) return null
            val v = parseAdd()
            skipWs()
            return if (pos == s.length) v else null
        }
        private fun skipWs() { while (pos < s.length && s[pos].isWhitespace()) pos++ }
        private fun parseAdd(): Double {
            var left = parseMul()
            while (true) {
                skipWs()
                if (pos < s.length && (s[pos] == '+' || s[pos] == '-')) {
                    val op = s[pos++]
                    val right = parseMul()
                    left = if (op == '+') left + right else left - right
                } else break
            }
            return left
        }
        private fun parseMul(): Double {
            var left = parsePow()
            while (true) {
                skipWs()
                if (pos < s.length && (s[pos] == '*' || s[pos] == '/')) {
                    val op = s[pos++]
                    val right = parsePow()
                    left = if (op == '*') left * right else left / right
                } else break
            }
            return left
        }
        private fun parsePow(): Double {
            val base = parseUnary()
            skipWs()
            if (pos < s.length && s[pos] == '^') {
                pos++
                return base.pow(parsePow())
            }
            return base
        }
        private fun parseUnary(): Double {
            skipWs()
            if (pos < s.length && s[pos] == '-') { pos++; return -parseUnary() }
            if (pos < s.length && s[pos] == '+') { pos++; return parseUnary() }
            return parsePrimary()
        }
        private fun parsePrimary(): Double {
            skipWs()
            if (pos < s.length && s[pos] == '(') {
                pos++
                val v = parseAdd()
                skipWs()
                if (pos < s.length && s[pos] == ')') pos++
                return v
            }
            val start = pos
            while (pos < s.length && (s[pos].isDigit() || s[pos] == '.')) pos++
            return s.substring(start, pos).toDouble()
        }
    }
}
