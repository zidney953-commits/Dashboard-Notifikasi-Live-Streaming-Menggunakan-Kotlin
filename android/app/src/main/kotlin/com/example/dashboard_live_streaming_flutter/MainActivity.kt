package com.example.dashboard_live_streaming_flutter

import android.Manifest
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        const val EXTRA_FROM_ALARM = "from_alarm"

        /** true saat MyStreaming sedang tampil di layar. */
        @Volatile
        var isVisible = false
    }

    private var channel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mystreaming/alarm")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            val ctx = applicationContext
            when (call.method) {
                // Daftar alarm jadwal terbaru (menggantikan yang lama).
                "sync" -> {
                    val list = call.argument<List<Map<String, Any?>>>("alarms") ?: emptyList()
                    AlarmScheduler.replaceAll(ctx, list.map { itemFrom(it) })
                    result.success(null)
                }
                "schedule" -> {
                    AlarmScheduler.schedule(ctx, itemFrom(call.arguments as Map<*, *>))
                    result.success(null)
                }
                "stop" -> {
                    AlarmService.stopNow(ctx)
                    result.success(null)
                }
                "isRinging" -> result.success(AlarmService.isRinging())
                "canDrawOverlays" -> result.success(AlarmOverlay.canDraw(ctx))
                "requestOverlay" -> result.success(
                    open(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName"))),
                )
                "canUseFullScreenIntent" -> result.success(
                    if (Build.VERSION.SDK_INT >= 34) {
                        (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).canUseFullScreenIntent()
                    } else {
                        true
                    },
                )
                "requestFullScreenIntent" -> result.success(
                    Build.VERSION.SDK_INT >= 34 &&
                        open(Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, Uri.parse("package:$packageName"))),
                )
                "requestNotificationPermission" -> {
                    if (Build.VERSION.SDK_INT >= 33 &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                    ) {
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 77)
                    }
                    result.success(null)
                }
                "takeLaunchFromAlarm" -> {
                    val from = intent?.getBooleanExtra(EXTRA_FROM_ALARM, false) == true
                    intent?.removeExtra(EXTRA_FROM_ALARM)
                    result.success(from)
                }
                else -> result.notImplemented()
            }
        }
        AlarmService.onRing = { item ->
            ch.invokeMethod(
                "ring",
                mapOf("title" to item.title, "body" to item.body, "session_id" to item.session),
            )
        }
        AlarmService.onStopped = { ch.invokeMethod("stopped", null) }
    }

    private fun itemFrom(m: Map<*, *>) = AlarmItem(
        id = (m["id"] as Number).toInt(),
        at = (m["at"] as Number).toLong(),
        title = m["title"] as? String ?: "Waktunya live!",
        body = m["body"] as? String ?: "",
        session = m["session"] as? String,
        sound = m["sound"] as? Boolean ?: true,
    )

    private fun open(i: Intent): Boolean = try {
        startActivity(i)
        true
    } catch (_: Exception) {
        false
    }

    // Dibuka dari alarm ("Buka MyStreaming" / ketuk notifikasi).
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.getBooleanExtra(EXTRA_FROM_ALARM, false)) {
            intent.removeExtra(EXTRA_FROM_ALARM)
            channel?.invokeMethod("openedFromAlarm", null)
        }
    }

    override fun onResume() {
        super.onResume()
        // Aplikasi dibuka saat alarm berbunyi di luar aplikasi → alarm mati.
        if (!isVisible && AlarmService.isRinging()) AlarmService.stopNow(applicationContext)
        isVisible = true
    }

    override fun onPause() {
        isVisible = false
        super.onPause()
    }
}
