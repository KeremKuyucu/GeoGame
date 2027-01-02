package com.keremkuyucu.geogame

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.work.Data
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.time.LocalDate
import java.util.concurrent.TimeUnit

/**
 * Gün serisi hatırlatması. lib/services/daily_reminder_service.dart kurar.
 * Uygulama kapalıyken çalışır; göstermeden önce o günün yarışı başka cihazda
 * bitmiş mi diye sunucuya bakar.
 */
class DailyReminderWorker(context: Context, params: WorkerParameters) : Worker(context, params) {

    override fun doWork(): Result {
        // Pil tasarrufu işi gece yarısından sonraya attıysa seri zaten bitmiştir.
        if (LocalDate.now().toString() != inputData.getString("day")) return Result.success()
        if (!canNotify(applicationContext) || finishedOnServer() || isStopped) return Result.success()
        show()
        return Result.success()
    }

    /** Misafirde ya da bağlantı yokken sorulamaz; o zaman telefondaki kayda güvenilir. */
    private fun finishedOnServer(): Boolean {
        val key = inputData.getString("checkKey") ?: return false
        var connection: HttpURLConnection? = null
        return try {
            val url = URL(inputData.getString("url") + "/rest/v1/rpc/geogame_daily_finished")
            connection = (url.openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"
                connectTimeout = 10_000
                readTimeout = 10_000
                doOutput = true
                setRequestProperty("apikey", inputData.getString("apiKey"))
                setRequestProperty("Content-Type", "application/json")
            }
            val body = JSONObject().put("p_key", key).put("p_day", inputData.getString("day"))
            connection.outputStream.use { it.write(body.toString().toByteArray()) }
            connection.inputStream.bufferedReader().use { it.readText() }.trim() == "true"
        } catch (e: Exception) {
            Log.w("DailyReminder", "Sunucuya sorulamadı", e)
            false
        } finally {
            connection?.disconnect()
        }
    }

    private fun show() {
        val context = applicationContext
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL, inputData.getString("channelName"), NotificationManager.IMPORTANCE_DEFAULT
            )
            context.getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
        val open = PendingIntent.getActivity(
            context, 0, context.packageManager.getLaunchIntentForPackage(context.packageName),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val notification = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_streak)
            .setColor(0xFF6200EE.toInt())
            .setContentTitle(inputData.getString("title"))
            .setContentText(inputData.getString("body"))
            .setContentIntent(open)
            .setAutoCancel(true)
            .build()
        try {
            NotificationManagerCompat.from(context).notify(ID, notification)
        } catch (e: SecurityException) {
            Log.w("DailyReminder", "Bildirim izni yok", e)
        }
    }

    companion object {
        private const val NAME = "daily_reminder"
        private const val CHANNEL = "daily_streak"
        private const val ID = 1

        fun schedule(context: Context, reminder: Map<String, Any?>, delayMs: Long) {
            val request = OneTimeWorkRequestBuilder<DailyReminderWorker>()
                .setInitialDelay(delayMs, TimeUnit.MILLISECONDS)
                .setInputData(Data.Builder().putAll(reminder).build())
                .build()
            WorkManager.getInstance(context).enqueueUniqueWork(NAME, ExistingWorkPolicy.REPLACE, request)
            NotificationManagerCompat.from(context).cancel(ID)
        }

        fun cancel(context: Context) {
            WorkManager.getInstance(context).cancelUniqueWork(NAME)
            NotificationManagerCompat.from(context).cancel(ID)
        }

        fun canNotify(context: Context): Boolean =
            NotificationManagerCompat.from(context).areNotificationsEnabled() &&
                (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
                    ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) ==
                    PackageManager.PERMISSION_GRANTED)
    }
}
