package com.example.dashboard_live_streaming_flutter

import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** Tampilan alarm penuh layar (dipakai AlarmActivity & AlarmOverlay). */
object AlarmViews {
    private fun dp(ctx: Context, v: Float): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v, ctx.resources.displayMetrics).toInt()

    private fun text(ctx: Context, value: String, sp: Float, bold: Boolean, alpha: Int = 255) =
        TextView(ctx).apply {
            text = value
            setTextColor(Color.argb(alpha, 255, 255, 255))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, sp)
            gravity = Gravity.CENTER
            if (bold) typeface = Typeface.DEFAULT_BOLD
        }

    private fun wrap(ctx: Context, top: Float) = LinearLayout.LayoutParams(
        LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT,
    ).apply { topMargin = dp(ctx, top) }

    fun build(
        ctx: Context,
        title: String,
        body: String,
        onStop: () -> Unit,
        onOpen: () -> Unit,
    ): View {
        val root = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(ctx, 28f), dp(ctx, 48f), dp(ctx, 28f), dp(ctx, 48f))
            // Biru → ungu, warna MyStreaming.
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(Color.parseColor("#2563EB"), Color.parseColor("#7C3AED")),
            )
            isClickable = true
        }
        val circle = TextView(ctx).apply {
            text = "⏰"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 56f)
            gravity = Gravity.CENTER
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.argb(46, 255, 255, 255))
            }
        }
        val size = dp(ctx, 130f)
        root.addView(circle, LinearLayout.LayoutParams(size, size))
        // Ikon bergoyang seperti alarm.
        circle.animate().rotation(12f).setDuration(120).withEndAction(object : Runnable {
            var right = false
            override fun run() {
                if (!circle.isAttachedToWindow) return
                right = !right
                circle.animate().rotation(if (right) -12f else 12f).setDuration(120).withEndAction(this).start()
            }
        }).start()

        val clock = SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date())
        root.addView(text(ctx, clock, 64f, true), wrap(ctx, top = 28f))
        root.addView(text(ctx, title, 26f, true), wrap(ctx, top = 8f))
        root.addView(text(ctx, body, 17f, false, alpha = 225), wrap(ctx, top = 12f))
        root.addView(text(ctx, "MyStreaming", 14f, true, alpha = 170), wrap(ctx, top = 20f))

        val stop = Button(ctx).apply {
            text = "Matikan"
            isAllCaps = false
            setTextColor(Color.parseColor("#4F46E5"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 20f)
            typeface = Typeface.DEFAULT_BOLD
            background = GradientDrawable().apply {
                cornerRadius = dp(ctx, 32f).toFloat()
                setColor(Color.WHITE)
            }
            setOnClickListener { onStop() }
        }
        root.addView(stop, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(ctx, 64f)).apply {
            topMargin = dp(ctx, 48f)
        })

        val open = Button(ctx).apply {
            text = "Buka MyStreaming"
            isAllCaps = false
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 17f)
            background = GradientDrawable().apply {
                cornerRadius = dp(ctx, 32f).toFloat()
                setStroke(dp(ctx, 2f), Color.argb(200, 255, 255, 255))
                setColor(Color.TRANSPARENT)
            }
            setOnClickListener { onOpen() }
        }
        root.addView(open, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(ctx, 56f)).apply {
            topMargin = dp(ctx, 12f)
        })
        return root
    }

    /** Intent membuka MyStreaming dari alarm. */
    fun openAppIntent(ctx: Context) = Intent(ctx, MainActivity::class.java).apply {
        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        putExtra(MainActivity.EXTRA_FROM_ALARM, true)
    }
}

/**
 * Alarm penuh layar DI ATAS APLIKASI LAIN (WhatsApp, TikTok, YouTube, ...)
 * saat HP sedang dipakai. Butuh izin "Tampil di atas aplikasi lain".
 */
object AlarmOverlay {
    private var current: View? = null
    private val main = Handler(Looper.getMainLooper())

    fun canDraw(ctx: Context): Boolean = Settings.canDrawOverlays(ctx)

    fun show(ctx: Context, title: String, body: String) {
        if (!canDraw(ctx)) return
        main.post {
            dismiss(ctx)
            val app = ctx.applicationContext
            val wm = app.getSystemService(Context.WINDOW_SERVICE) as WindowManager
            val view = AlarmViews.build(
                app, title, body,
                onStop = { AlarmService.stopNow(app) },
                onOpen = {
                    AlarmService.stopNow(app)
                    try {
                        app.startActivity(AlarmViews.openAppIntent(app))
                    } catch (_: Exception) {
                    }
                },
            )
            val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else
                @Suppress("DEPRECATION") WindowManager.LayoutParams.TYPE_PHONE
            val params = WindowManager.LayoutParams(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
                type,
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                    WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
                PixelFormat.TRANSLUCENT,
            )
            try {
                wm.addView(view, params)
                current = view
            } catch (_: Exception) {
            }
        }
    }

    fun dismiss(ctx: Context) {
        val view = current ?: return
        current = null
        main.post {
            try {
                (ctx.applicationContext.getSystemService(Context.WINDOW_SERVICE) as WindowManager).removeView(view)
            } catch (_: Exception) {
            }
        }
    }
}
