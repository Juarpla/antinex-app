package com.antinex.ingress

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.antinex.MainActivity
import com.antinex.R
import com.antinex.engine.LinkRules
import com.antinex.storage.CheckStore
import com.antinex.inference.AudioClassifier
import com.antinex.inference.TextClassifier
import java.security.KeyStore
import java.util.Locale
import java.util.concurrent.atomic.AtomicReference
import javax.crypto.KeyGenerator
import javax.crypto.Mac
import javax.crypto.SecretKey
import org.json.JSONObject

object Intake {
  @Volatile var connected = false
  @Volatile var changed: (() -> Unit)? = null
  val requestedCase = AtomicReference("")
  const val OPEN_CASE = "com.antinex.OPEN_CASE"
  private const val CHANNEL = "antinex_risk"
  private const val ALIAS = "com.antinex.intake.tag.v1"
  private var key: SecretKey? = null

  fun hasAccess(context: Context): Boolean {
    val component = ComponentName(context, ShieldNotificationListener::class.java)
    return if (Build.VERSION.SDK_INT >= 27) {
      context.getSystemService(NotificationManager::class.java).isNotificationListenerAccessGranted(component)
    } else {
      Settings.Secure.getString(context.contentResolver, "enabled_notification_listeners")
        ?.split(':')?.any { ComponentName.unflattenFromString(it) == component } == true
    }
  }

  fun localized(context: Context): Context {
    val locale = context.getSharedPreferences("preferences", Context.MODE_PRIVATE)
      .getString("language", null) ?: return context
    val config = android.content.res.Configuration(context.resources.configuration)
    config.setLocale(Locale.forLanguageTag(locale))
    return context.createConfigurationContext(config)
  }

  @Synchronized private fun tag(source: String, bytes: ByteArray): String {
    if (key == null) {
      val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
      key = store.getKey(ALIAS, null) as? SecretKey ?: KeyGenerator.getInstance(
        KeyProperties.KEY_ALGORITHM_HMAC_SHA256, "AndroidKeyStore").run {
        init(KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_SIGN).build())
        generateKey()
      }
    }
    val mac = Mac.getInstance("HmacSHA256")
    mac.init(key)
    mac.update(source.toByteArray())
    // Bound the input sent to Keystore for large shared audio.
    return Base64.encodeToString(mac.doFinal(java.security.MessageDigest.getInstance("SHA-256").digest(bytes)),
      Base64.NO_WRAP)
  }

  fun accept(context: Context, source: String, bytes: ByteArray, permitted: () -> Boolean = { true }): CheckStore.Saved? {
    val rules = LinkRules(JSONObject(context.assets.open("links.json").bufferedReader().use { it.readText() }))
    if (!permitted()) return null
    val result = if (source == "audio") AudioClassifier.analyze(context, bytes)
      else TextClassifier.analyze(context, bytes.decodeToString(), rules)
    val reason = result.reason
    // Experimental text findings never trigger OS risk notifications.
    if (source == "notification" && (reason == "none" ||
        (reason.startsWith("text") && reason != "textHigh"))) return null
    val fingerprint = tag(source, bytes)
    if (!permitted()) return null
    val saved = CheckStore(context).append(reason, result.version, source, fingerprint)
    if (saved.fresh) {
      runCatching { changed?.invoke() }
      if (reason in setOf("ip", "http", "userinfo")) {
        // An unavailable notification channel must never undo a saved finding.
        runCatching { notifyRisk(localized(context), saved.row.getString("id")) }
      }
    }
    return saved
  }

  fun open(context: Context, id: String) = Intent(context, MainActivity::class.java)
    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
    .putExtra(OPEN_CASE, id)

  private fun notifyRisk(context: Context, id: String) {
    if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return
    val manager = context.getSystemService(NotificationManager::class.java)
    if (Build.VERSION.SDK_INT >= 26) {
      manager.createNotificationChannel(NotificationChannel(CHANNEL,
        context.getString(R.string.risk_channel), NotificationManager.IMPORTANCE_DEFAULT))
    }
    val action = PendingIntent.getActivity(context, id.hashCode(), open(context, id),
      PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    val notice = NotificationCompat.Builder(context, CHANNEL)
      .setSmallIcon(R.drawable.ic_alert)
      .setContentTitle(context.getString(R.string.risk_title))
      .setContentText(context.getString(R.string.risk_body))
      .setVisibility(Notification.VISIBILITY_PRIVATE)
      .setContentIntent(action).setAutoCancel(true).build()
    manager.notify(id.hashCode(), notice)
  }
}
