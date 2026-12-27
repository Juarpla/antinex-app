package com.antinex.bridge

import android.app.Activity
import android.app.KeyguardManager
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.security.keystore.KeyPermanentlyInvalidatedException
import android.view.WindowManager
import androidx.biometric.BiometricManager.Authenticators
import androidx.biometric.BiometricPrompt
import androidx.core.app.NotificationManagerCompat
import androidx.fragment.app.FragmentActivity
import com.antinex.storage.VaultFile
import com.facebook.react.bridge.*
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors
import javax.crypto.Cipher

class VaultModule(private val context: ReactApplicationContext) :
  NativeVaultSpec(context), LifecycleEventListener {
  private val handler = Handler(Looper.getMainLooper())
  private val io = Executors.newSingleThreadExecutor()
  private val vault = VaultFile(File(context.noBackupFilesDir, "vault.axv"))
  private val keyguard = context.getSystemService(KeyguardManager::class.java)
  private var token = ""
  private var expires = 0L
  private var session: VaultFile.Session? = null
  private var auth: Promise? = null
  private var picker: Promise? = null
  private var pending: VaultFile.Request? = null
  private var prompt: BiometricPrompt? = null
  private val timeout = Runnable { close() }

  private val results = object : BaseActivityEventListener() {
    override fun onActivityResult(activity: Activity, requestCode: Int, resultCode: Int, data: Intent?) {
      when (requestCode) {
        7312 -> {
          val promise = auth ?: return
          val request = pending ?: return
          pending = null
          if (resultCode != Activity.RESULT_OK) fail(promise, "E_CANCEL")
          else finish(promise, request, null)
        }
        7313 -> {
          val promise = picker ?: return
          picker = null
          val uri = data?.data
          if (resultCode != Activity.RESULT_OK || uri == null) {
            promise.reject("E_CANCEL", "Cancelled")
            return
          }
          io.execute {
            try {
              require(uri.scheme == "content")
              val text = context.contentResolver.openInputStream(uri)!!.use { input ->
                val buffer = ByteArray(65537)
                var count = 0
                while (count < buffer.size) {
                  val n = input.read(buffer, count, buffer.size - count)
                  if (n <= 0) break
                  count += n
                }
                require(count in 1..65536)
                buffer.decodeToString(0, count, throwOnInvalidSequence = true)
              }
              require(!text.contains('\u0000') && text.isNotBlank())
              promise.resolve(text)
            } catch (_: Exception) { promise.reject("E_FILE", "Invalid text") }
          }
        }
      }
    }
  }

  init {
    context.addLifecycleEventListener(this)
    context.addActivityEventListener(results)
  }

  private fun secure(enabled: Boolean) {
    val window = context.currentActivity?.window ?: return
    if (enabled) window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
    else window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
  }

  @Synchronized private fun close() {
    handler.removeCallbacks(timeout)
    session?.clear()
    session = null
    token = ""
    expires = 0
  }

  private fun fail(call: Promise, code: String) {
    if (auth !== call) return
    auth = null
    pending = null
    prompt = null
    secure(false)
    call.reject(code, "Vault unavailable")
  }

  private fun finish(call: Promise, request: VaultFile.Request, cipher: Cipher?) {
    io.execute {
      try {
        val unlocked = request.open(cipher ?: request.cipher())
        val payload = try { request.read(unlocked) } catch (error: Exception) {
          unlocked.clear()
          throw error
        }
        handler.post {
          if (auth !== call || context.currentActivity == null) {
            unlocked.clear()
            fail(call, "E_CANCEL")
          } else {
            auth = null
            prompt = null
            synchronized(this) {
              session = unlocked
              token = UUID.randomUUID().toString()
              expires = SystemClock.elapsedRealtime() + 300000
              handler.postDelayed(timeout, 300000)
              call.resolve(Arguments.createMap().apply {
                putString("token", token)
                putString("payload", payload)
              })
            }
          }
        }
      } catch (_: Exception) { handler.post { fail(call, "E_ACCESS") } }
    }
  }

  @Suppress("DEPRECATION")
  override fun unlock(reason: String, promise: Promise) {
    handler.post {
      val activity = context.currentActivity as? FragmentActivity
      if (auth != null || activity == null || picker != null) {
        promise.reject("E_BUSY", "Try again")
        return@post
      }
      if (!keyguard.isDeviceSecure) {
        promise.reject("E_SETUP", "Screen lock required")
        return@post
      }
      close()
      auth = promise
      secure(true)
      io.execute {
        try {
          val request = vault.Request()
          val cipher = if (Build.VERSION.SDK_INT >= 30) request.cipher() else null
          handler.post start@{
            if (auth !== promise) return@start
            try {
              if (cipher == null) {
                pending = request
                activity.startActivityForResult(keyguard.createConfirmDeviceCredentialIntent(reason, null), 7312)
              } else {
                val callback = object : BiometricPrompt.AuthenticationCallback() {
                  override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                    val approved = result.cryptoObject?.cipher
                    if (approved == null) fail(promise, "E_ACCESS")
                    else finish(promise, request, approved)
                  }
                  override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                    fail(promise, when (errorCode) {
                      BiometricPrompt.ERROR_NEGATIVE_BUTTON, BiometricPrompt.ERROR_USER_CANCELED,
                      BiometricPrompt.ERROR_CANCELED -> "E_CANCEL"
                      else -> "E_ACCESS"
                    })
                  }
                }
                val info = BiometricPrompt.PromptInfo.Builder().setTitle(reason)
                  .setAllowedAuthenticators(Authenticators.BIOMETRIC_STRONG or Authenticators.DEVICE_CREDENTIAL)
                  .build()
                prompt = BiometricPrompt(activity, callback)
                prompt!!.authenticate(info, BiometricPrompt.CryptoObject(cipher))
              }
            } catch (_: Exception) { fail(promise, "E_ACCESS") }
          }
        } catch (error: Exception) {
          val code = if (error is KeyPermanentlyInvalidatedException || error is VaultFile.LostKey)
            "E_KEY" else "E_ACCESS"
          handler.post { fail(promise, code) }
        }
      }
    }
  }

  override fun save(token: String, payload: String, promise: Promise) {
    io.execute {
      synchronized(this) {
        val current = session
        if (current == null || this.token != token || SystemClock.elapsedRealtime() >= expires) {
          promise.reject("E_LOCKED", "Locked")
        } else try {
          current.write(payload)
          promise.resolve(null)
        } catch (_: Exception) { promise.reject("E_WRITE", "Save failed") }
      }
    }
  }

  override fun lock(promise: Promise) {
    handler.post {
      prompt?.cancelAuthentication()
      auth?.let { fail(it, "E_CANCEL") }
      close()
      secure(false)
      promise.resolve(null)
    }
  }

  override fun pickText(promise: Promise) {
    handler.post {
      val activity = context.currentActivity
      if (activity == null || picker != null || auth != null || session != null) {
        promise.reject("E_BUSY", "Try again")
        return@post
      }
      picker = promise
      try {
        activity.startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
          type = "text/plain"
          addCategory(Intent.CATEGORY_OPENABLE)
          putExtra(Intent.EXTRA_LOCAL_ONLY, true)
        }, 7313)
      } catch (_: Exception) {
        picker = null
        promise.reject("E_FILE", "Picker unavailable")
      }
    }
  }

  override fun review(promise: Promise) {
    promise.resolve(Arguments.createMap().apply {
      putBoolean("secured", keyguard.isDeviceSecure)
      putBoolean("notifications", NotificationManagerCompat.from(context).areNotificationsEnabled())
    })
  }

  override fun onHostPause() = close()
  override fun onHostResume() {}
  override fun onHostDestroy() {
    close()
    auth?.let { fail(it, "E_CANCEL") }
    picker?.reject("E_CANCEL", "Cancelled")
    picker = null
  }

  override fun invalidate() {
    context.removeLifecycleEventListener(this)
    context.removeActivityEventListener(results)
    close()
    io.shutdown()
    super.invalidate()
  }
}
