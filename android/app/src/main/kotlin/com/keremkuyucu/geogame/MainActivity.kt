package com.keremkuyucu.geogame

import android.Manifest
import android.content.Intent
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null
    private var openSettings = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "geogame/daily_reminder")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "schedule" -> {
                        val reminder = call.arguments<Map<String, Any?>>()!!
                        val delay = (reminder["delayMs"] as Number).toLong()
                        DailyReminderWorker.schedule(applicationContext, reminder - "delayMs", delay)
                        result.success(true)
                    }
                    "cancel" -> {
                        DailyReminderWorker.cancel(applicationContext)
                        result.success(true)
                    }
                    "hasPermission" -> result.success(DailyReminderWorker.canNotify(this))
                    "requestPermission" -> requestNotificationPermission(call, result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun requestNotificationPermission(call: MethodCall, result: MethodChannel.Result) {
        if (permissionResult != null || DailyReminderWorker.canNotify(this)) {
            return result.success(DailyReminderWorker.canNotify(this))
        }
        openSettings = call.argument<Boolean>("openSettings") == true
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            if (openSettings) openNotificationSettings()
            return result.success(false)
        }
        // Az önce reddettiyse ayarlara götürme; yalnızca Android hiç sormuyorsa aç.
        if (shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS)) openSettings = false
        permissionResult = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), PERMISSION_REQUEST)
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, grants: IntArray) {
        super.onRequestPermissionsResult(code, permissions, grants)
        if (code != PERMISSION_REQUEST) return
        val granted = DailyReminderWorker.canNotify(this)
        if (!granted && openSettings &&
            !shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS)
        ) {
            openNotificationSettings()
        }
        permissionResult?.success(granted)
        permissionResult = null
    }

    private fun openNotificationSettings() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, android.net.Uri.parse("package:$packageName"))
        }
        startActivity(intent)
    }

    private companion object {
        const val PERMISSION_REQUEST = 20
    }
}
