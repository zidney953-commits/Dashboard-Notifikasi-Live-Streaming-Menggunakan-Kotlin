package com.example.dashboard_live_streaming_flutter

import android.app.Activity
import android.app.AlarmManager
import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.view.WindowManager
import org.json.JSONObject

/** Satu alarm jadwal live. */
data class AlarmItem(
    val id: Int,
    val at: Long,
    val title: String,
    val body: String,
    val session: String?,
    val sound: Boolean,
) {
    fun toJson(): String = JSONObject().apply {
        put("id", id); put("at", at); put("title", title); put("body", body)
        put("session", session ?: JSONObject.NULL); put("sound", sound)
    }.toString()

    companion object {
        fun fromJson(raw: String?): AlarmItem? = try {
            val o = JSONObject(raw ?: return null)
            AlarmItem(
                o.getInt("id"), o.getLong("at"), o.optString("title", "Waktunya live!"),
                o.optString("body", ""), if (o.isNull("session")) null else o.optString("session"),
                o.optBoolean("sound", true),
            )
        } catch (_: Exception) {
            null
        }
    }
}

/** Daftar alarm tersimpan (agar bisa dipasang ulang setelah HP restart). */
object AlarmStore {
    private fun prefs(ctx: Context) =
        ctx.getSharedPreferences("mystreaming_alarms", Context.MODE_PRIVATE)

    fun all(ctx: Context): List<AlarmItem> =
        prefs(ctx).all.values.mapNotNull { AlarmItem.fromJson(it as? String) }

    fun get(ctx: Context, id: Int): AlarmItem? = AlarmItem.fromJson(prefs(ctx).getString(id.toString(), null))
    fun put(ctx: Context, item: AlarmItem) = prefs(ctx).edit().putString(item.id.toString(), item.toJson()).apply()
    fun remove(ctx: Context, id: Int) = prefs(ctx).edit().remove(id.toString()).apply()
}

/** Memasang alarm ke AlarmManager (setAlarmClock = paling tepat waktu). */
object AlarmScheduler {
    const val TEST_ID = 999999
    private const val ACTION = "com.mystreaming.app.ALARM"

    private fun pending(ctx: Context, id: Int) = PendingIntent.getBroadcast(
        ctx, id,
        Intent(ctx, AlarmReceiver::class.java).setAction(ACTION).putExtra("id", id),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    fun schedule(ctx: Context, item: AlarmItem) {
        AlarmStore.put(ctx, item)
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val show = PendingIntent.getActivity(
            ctx, 0, AlarmViews.openAppIntent(ctx),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        try {
            am.setAlarmClock(AlarmManager.AlarmClockInfo(item.at, show), pending(ctx, item.id))
        } catch (_: SecurityException) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, item.at, pending(ctx, item.id))
        }
    }

    fun cancel(ctx: Context, id: Int) {
        (ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(pending(ctx, id))
        AlarmStore.remove(ctx, id)
    }

    /** Ganti semua alarm jadwal dengan daftar baru (alarm tes dibiarkan). */
    fun replaceAll(ctx: Context, items: List<AlarmItem>) {
        val keep = items.map { it.id }.toSet()
        AlarmStore.all(ctx).forEach { if (it.id != TEST_ID && it.id !in keep) cancel(ctx, it.id) }
        val now = System.currentTimeMillis()
        items.filter { it.at > now }.forEach { schedule(ctx, it) }
    }

    fun rescheduleAll(ctx: Context) {
        val now = System.currentTimeMillis()
        AlarmStore.all(ctx).forEach { if (it.at > now) schedule(ctx, it) else AlarmStore.remove(ctx, it.id) }
    }
}

/** Dipicu AlarmManager tepat saat waktu jadwal tiba. */
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        val id = intent.getIntExtra("id", -1)
        val item = AlarmStore.get(ctx, id) ?: return
        AlarmStore.remove(ctx, id)
        AlarmService.start(ctx, item)
    }
}

/** HP dinyalakan ulang / aplikasi diperbarui → pasang ulang alarm. */
class AlarmBootReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) = AlarmScheduler.rescheduleAll(ctx)
}

/**
 * Layanan yang membunyikan alarm: suara MP3 berulang selama 2 menit,
 * getar, notifikasi layar penuh (HP terkunci/layar mati), dan overlay
 * penuh layar di atas aplikasi lain (HP sedang dipakai).
 */
class AlarmService : Service() {
    companion object {
        private const val ACTION_START = "start"
        private const val ACTION_STOP = "stop"
        private const val CHANNEL = "mystreaming_alarm_v2"
        private const val NOTIF_ID = 4242

        /** Lama alarm berbunyi sebelum berhenti sendiri: 2 menit. */
        const val RING_MS = 120_000L

        @Volatile var current: AlarmItem? = null
        private var instance: AlarmService? = null

        /** MainActivity → Flutter (pop up di dalam aplikasi). */
        var onRing: ((AlarmItem) -> Unit)? = null
        var onStopped: (() -> Unit)? = null

        fun start(ctx: Context, item: AlarmItem) {
            val i = Intent(ctx, AlarmService::class.java).setAction(ACTION_START).putExtra("item", item.toJson())
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) ctx.startForegroundService(i) else ctx.startService(i)
        }

        /** Matikan alarm (tombol Matikan / aplikasi dibuka). */
        fun stopNow(ctx: Context) {
            instance?.stopAlarm()
        }

        fun isRinging() = current != null
    }

    private val main = Handler(Looper.getMainLooper())
    private var player: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private val autoStop = Runnable { stopAlarm() }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        instance = this
        if (intent?.action == ACTION_STOP) {
            stopAlarm()
            return START_NOT_STICKY
        }
        val item = AlarmItem.fromJson(intent?.getStringExtra("item"))
        if (item == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        startAlarm(item)
        return START_NOT_STICKY
    }

    private fun startAlarm(item: AlarmItem) {
        stopSound()
        current = item
        val notif = buildNotification(item)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(NOTIF_ID, notif)
        }

        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "MyStreaming:alarm").apply {
            acquire(RING_MS + 10_000L)
        }
        if (item.sound) playSound()
        vibrate()

        val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        val inUse = pm.isInteractive && !km.isKeyguardLocked
        when {
            // MyStreaming sedang dibuka → pop up penuh layar di dalam aplikasi.
            MainActivity.isVisible -> main.post { onRing?.invoke(item) }
            // HP sedang dipakai (WhatsApp, YouTube, ...) → overlay penuh layar.
            inUse && AlarmOverlay.canDraw(this) -> AlarmOverlay.show(this, item.title, item.body)
            // Layar mati / terkunci → tampilkan AlarmActivity penuh layar.
            !inUse -> try {
                startActivity(AlarmActivity.intent(this))
            } catch (_: Exception) {
                // Sistem akan memakai full-screen notification.
            }
        }
        main.removeCallbacks(autoStop)
        main.postDelayed(autoStop, RING_MS)
    }

    private fun playSound() {
        try {
            player = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build(),
                )
                val afd = resources.openRawResourceFd(R.raw.mystreaming_alarm)
                setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                afd.close()
                isLooping = true // berulang terus sampai dimatikan / 2 menit
                prepare()
                start()
            }
        } catch (_: Exception) {
            player = null
        }
    }

    private fun vibrate() {
        try {
            @Suppress("DEPRECATION")
            val v = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            val pattern = longArrayOf(0, 800, 600)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                v.vibrate(VibrationEffect.createWaveform(pattern, 0))
            } else {
                @Suppress("DEPRECATION") v.vibrate(pattern, 0)
            }
            vibrator = v
        } catch (_: Exception) {
        }
    }

    private fun stopSound() {
        try {
            player?.stop()
        } catch (_: Exception) {
        }
        player?.release()
        player = null
        vibrator?.cancel()
        vibrator = null
    }

    fun stopAlarm() {
        main.removeCallbacks(autoStop)
        stopSound()
        wakeLock?.let { if (it.isHeld) it.release() }
        wakeLock = null
        AlarmOverlay.dismiss(this)
        AlarmActivity.current?.finish()
        val wasRinging = current != null
        current = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION") stopForeground(true)
        }
        stopSelf()
        instance = null
        if (wasRinging) main.post { onStopped?.invoke() }
    }

    override fun onDestroy() {
        if (current != null) stopAlarm()
        super.onDestroy()
    }

    private fun buildNotification(item: AlarmItem): Notification {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // Kanal lama (v2.3/v2.4) tidak dipakai lagi.
            nm.deleteNotificationChannel("mystreaming_alarm_v1")
            nm.deleteNotificationChannel("mystreaming_alarm_silent_v1")
            val ch = NotificationChannel(CHANNEL, "Alarm jadwal live", NotificationManager.IMPORTANCE_HIGH).apply {
                description = "Alarm penuh layar saat waktu jadwal live tiba"
                setSound(null, null) // suara diputar oleh layanan ini (berulang 2 menit)
                enableVibration(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            nm.createNotificationChannel(ch)
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val fullScreen = PendingIntent.getActivity(this, 1, AlarmActivity.intent(this), flags)
        val stop = PendingIntent.getService(
            this, 2, Intent(this, AlarmService::class.java).setAction(ACTION_STOP), flags,
        )
        val open = PendingIntent.getActivity(this, 3, AlarmViews.openAppIntent(this), flags)

        val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL)
        } else {
            @Suppress("DEPRECATION") Notification.Builder(this).setPriority(Notification.PRIORITY_MAX)
        }
        return b.setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(item.title)
            .setContentText(item.body)
            .setStyle(Notification.BigTextStyle().bigText(item.body))
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setFullScreenIntent(fullScreen, true)
            .setContentIntent(open) // diketuk = dibuka → alarm mati
            .setDeleteIntent(stop)
            .setOngoing(true)
            .addAction(Notification.Action.Builder(null, "Matikan", stop).build())
            .addAction(Notification.Action.Builder(null, "Buka MyStreaming", open).build())
            .build()
    }
}

/** Halaman alarm penuh layar (tampil di atas layar kunci). */
class AlarmActivity : Activity() {
    companion object {
        @Volatile var current: AlarmActivity? = null

        fun intent(ctx: Context) = Intent(ctx, AlarmActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_NO_USER_ACTION)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        val item = AlarmService.current
        if (item == null) {
            finish()
            return
        }
        current = this
        setContentView(
            AlarmViews.build(
                this, item.title, item.body,
                onStop = {
                    AlarmService.stopNow(this)
                    finish()
                },
                onOpen = {
                    AlarmService.stopNow(this)
                    startActivity(AlarmViews.openAppIntent(this))
                    finish()
                },
            ),
        )
    }

    @Deprecated("Tombol kembali tidak menutup alarm; pakai Matikan.")
    override fun onBackPressed() {
        // Abaikan: alarm hanya berhenti lewat tombol Matikan / Buka.
    }

    override fun onDestroy() {
        if (current === this) current = null
        super.onDestroy()
    }
}
