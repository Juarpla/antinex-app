package com.antinex.ingress

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log
import com.antinex.BuildConfig
import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

class ShieldNotificationListener : NotificationListenerService() {
  private val jobs = ThreadPoolExecutor(1, 1, 10, TimeUnit.SECONDS, ArrayBlockingQueue(32),
    ThreadPoolExecutor.DiscardOldestPolicy()).apply { allowCoreThreadTimeOut(true) }
  @Volatile private var generation = 0

  override fun onListenerConnected() {
    Intake.connected = true
    Intake.changed?.invoke()
    if (BuildConfig.DEBUG) Log.i("AntinexH0", "listener_connected")
  }

  override fun onNotificationPosted(notification: StatusBarNotification) {
    if (!Intake.connected || notification.packageName == packageName) return
    if (BuildConfig.DEBUG) Log.i("AntinexH0", "notification_received")
    val note = notification.notification
    if (note.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
    val epoch = generation
    // Only visible text delivered by Android. Never inspect actions, remote views or message history.
    val text = runCatching {
      val extras = note.extras ?: return
      listOf(Notification.EXTRA_TITLE, Notification.EXTRA_BIG_TEXT, Notification.EXTRA_TEXT)
        .mapNotNull { extras.getCharSequence(it)?.take(8193)?.toString() }
        .distinct().joinToString("\n").take(8193)
    }.getOrNull() ?: return
    if (text.isBlank() || text.toByteArray().size > 8192) return
    jobs.execute {
      runCatching {
        val saved = Intake.accept(applicationContext, "notification", text.toByteArray()) {
          epoch == generation && Intake.connected && Intake.hasAccess(applicationContext)
        }
        if (BuildConfig.DEBUG && saved?.fresh == true) Log.i("AntinexH0", "finding_saved")
      }.onFailure { if (BuildConfig.DEBUG) Log.w("AntinexH0", "local_check_failed") }
    }
  }

  override fun onListenerDisconnected() {
    generation++
    Intake.connected = false
    jobs.queue.clear()
    Intake.changed?.invoke()
    if (BuildConfig.DEBUG) Log.i("AntinexH0", "listener_disconnected")
  }

  override fun onDestroy() {
    onListenerDisconnected()
    jobs.shutdownNow()
    super.onDestroy()
  }
}
