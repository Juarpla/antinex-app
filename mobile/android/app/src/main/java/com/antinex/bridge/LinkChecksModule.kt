package com.antinex.bridge

import android.app.Activity
import android.content.Intent
import com.antinex.inference.AudioClassifier
import com.facebook.react.bridge.BaseActivityEventListener
import android.content.Context
import com.antinex.engine.LinkRules
import com.antinex.ingress.Intake
import com.antinex.inference.TextClassifier
import com.antinex.storage.CheckStore
import com.facebook.react.BaseReactPackage
import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.module.model.ReactModuleInfo
import com.facebook.react.module.model.ReactModuleInfoProvider
import org.json.JSONObject

class LinkChecksPackage : BaseReactPackage() {
  override fun getModule(name: String, context: ReactApplicationContext): com.facebook.react.bridge.NativeModule? =
    when (name) {
      NativeLinkChecksSpec.NAME -> LinkChecksModule(context)
      NativeVaultSpec.NAME -> VaultModule(context)
      else -> null
    }

  override fun getReactModuleInfoProvider() = ReactModuleInfoProvider {
    val name = NativeLinkChecksSpec.NAME
    mapOf(
      name to ReactModuleInfo(name, LinkChecksModule::class.java.name, false, false, false, true),
      NativeVaultSpec.NAME to ReactModuleInfo(NativeVaultSpec.NAME, VaultModule::class.java.name,
        false, false, false, true)
    )
  }
}

class LinkChecksModule(private val context: ReactApplicationContext) : NativeLinkChecksSpec(context) {
  private val accounts = Accounts(context)
  override fun account(action: String, promise: Promise) = accounts.perform(action, promise)
  private val review = com.antinex.inference.CaseReview(context)
  override fun reviewStatus(promise: Promise) { promise.resolve(review.status()) }
  override fun requestReview(reason: String, promise: Promise) = review.request(reason, promise)
  override fun cancelReview(promise: Promise) { review.cancel(); promise.resolve(null) }

  private val assistant = com.antinex.inference.Assistant(context)
  override fun assistantStatus(promise: Promise) = assistant.status(promise)
  override fun installAssistant(promise: Promise) = assistant.install(promise)
  override fun cancelInstall(promise: Promise) { assistant.cancelInstall(); promise.resolve(null) }
  override fun removeAssistant(promise: Promise) = assistant.remove(promise)
  override fun assist(reason: String, locale: String, promise: Promise) = assistant.assist(reason, locale, promise)
  override fun stopAssistant(promise: Promise) { assistant.cancel(); promise.resolve(null) }

  private val store = CheckStore(context)
  private val preferences = context.getSharedPreferences("preferences", Context.MODE_PRIVATE)
  private val rules by lazy {
    LinkRules(JSONObject(context.assets.open("links.json").bufferedReader().use { it.readText() }))
  }

  private fun asMap(check: JSONObject) = Arguments.createMap().apply {
    putString("id", check.getString("id"))
    putDouble("createdAt", check.getDouble("createdAt"))
    putString("reason", check.getString("reason"))
    putString("source", check.optString("source", "manual"))
    putString("version", check.getString("version"))
  }

  // Async TurboModule methods run on the native modules queue. Keep file access serialized.
  @Synchronized
  private fun runCheck(promise: Promise, operation: () -> Any?) {
    try {
      promise.resolve(operation())
    } catch (_: Exception) {
      promise.reject("E_LOCAL", "Local operation failed")
    }
  }

  override fun history(promise: Promise) = runCheck(promise) {
    Arguments.createArray().apply { store.history().forEach { pushMap(asMap(it)) } }
  }

  override fun verify(link: String, promise: Promise) {
    try {
      val reason = rules.evaluate(link)
      if (reason == null) {
        promise.reject("E_LINK", "Invalid link")
        return
      }
      runCheck(promise) { asMap(store.append(reason, rules.version).row) }
    } catch (_: Exception) {
      promise.reject("E_LOCAL", "Rules unavailable")
    }
  }

  override fun verifyText(message: String, promise: Promise) {
    if (message.isBlank() || message.toByteArray().size > 8192) {
      promise.reject("E_TEXT", "Invalid message")
      return
    }
    runCheck(promise) {
      val result = TextClassifier.analyze(context, message, rules)
      asMap(store.append(result.reason, result.version, "message").row)
    }
  }

  override fun language(promise: Promise) = runCheck(promise) {
    preferences.getString("language", "")
  }

  override fun setLanguage(locale: String, promise: Promise) = runCheck(promise) {
    require(locale == "es-419" || locale == "en-US")
    check(preferences.edit().putString("language", locale).commit())
    null
  }

  private val refresh: () -> Unit = {
    if (context.lifecycleState == com.facebook.react.common.LifecycleState.RESUMED &&
        context.hasActiveReactInstance()) {
      context.emitDeviceEvent("AntinexChanged", null)
    }
  }

  private val audioRequest = 0x4155
  private var picking: Promise? = null
  private val picker = object : BaseActivityEventListener() {
    override fun onActivityResult(activity: Activity, requestCode: Int, resultCode: Int, data: Intent?) {
      if (requestCode != audioRequest) return
      val promise = picking ?: return
      picking = null
      val uri = data?.data
      if (resultCode != Activity.RESULT_OK || uri == null) {
        promise.reject("E_CANCEL", "Cancelled")
        return
      }
      Thread {
        val bytes = try { AudioClassifier.read(context, uri) } catch (_: Exception) {
          promise.reject("E_FILE", "Could not read audio")
          return@Thread
        }
        runCheck(promise) {
          val result = AudioClassifier.analyze(context, bytes)
          asMap(store.append(result.reason, result.version, "file").row)
        }
      }.start()
    }
  }

  override fun pickAudio(promise: Promise) {
    context.runOnUiQueueThread {
      val activity = context.currentActivity
      if (activity == null || picking != null) {
        promise.reject("E_FILE", "Picker unavailable")
        return@runOnUiQueueThread
      }
      picking = promise
      try {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
          addCategory(Intent.CATEGORY_OPENABLE)
          type = "*/*"
          putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("audio/*", "application/ogg", "application/octet-stream"))
          putExtra(Intent.EXTRA_LOCAL_ONLY, true)
        }
        activity.startActivityForResult(intent, audioRequest)
      } catch (_: Exception) {
        picking = null
        promise.reject("E_FILE", "Picker unavailable")
      }
    }
  }

  override fun initialize() {
    super.initialize()
    context.addLifecycleEventListener(review)
    context.addLifecycleEventListener(assistant)
    context.addActivityEventListener(picker)
    context.addActivityEventListener(accounts)
    context.addLifecycleEventListener(accounts)
    Intake.changed = refresh
  }

  override fun invalidate() {
    if (Intake.changed === refresh) Intake.changed = null
    context.removeLifecycleEventListener(assistant)
    context.removeLifecycleEventListener(review)
    review.cancel()
    assistant.close()
    context.removeActivityEventListener(picker)
    context.removeActivityEventListener(accounts)
    context.removeLifecycleEventListener(accounts)
    accounts.close()
    super.invalidate()
  }

  override fun notificationAccess(promise: Promise) = runCheck(promise) { Intake.hasAccess(context) }
  override fun listenerConnected(promise: Promise) = runCheck(promise) { Intake.connected }
  override fun syncInbox(promise: Promise) = runCheck(promise) { Intake.requestedCase.getAndSet("") }
  // Android requests POST_NOTIFICATIONS from the foreground through PermissionsAndroid.
  override fun requestAlerts(promise: Promise) = runCheck(promise) {
    androidx.core.app.NotificationManagerCompat.from(context).areNotificationsEnabled()
  }
}
