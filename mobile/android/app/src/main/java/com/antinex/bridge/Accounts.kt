package com.antinex.bridge

import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.AtomicFile
import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.BaseActivityEventListener
import com.facebook.react.bridge.LifecycleEventListener
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.common.LifecycleState
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONObject
import java.io.File
import java.security.KeyStore
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** Account credentials never enter Hermes, the review client or the share service. */
class Accounts(private val context: ReactApplicationContext) :
  BaseActivityEventListener(), LifecycleEventListener {
  private val file = AtomicFile(File(context.noBackupFilesDir, "account-v1"))
  private val alias = "com.antinex.login.v1"
  private val main = Handler(Looper.getMainLooper())
  private val io = Executors.newSingleThreadExecutor()
  private val client by lazy { OkHttpClient.Builder().followRedirects(false)
    .followSslRedirects(false).retryOnConnectionFailure(false).callTimeout(19, TimeUnit.SECONDS).build() }
  private class Failure(val code: String) : Exception()
  private data class Login(val proof: String, val provider: String, val token: String?, val promise: Promise)
  private val expire = Runnable { cancel() }
  private var pending: Login? = null
  private var busy = false
  private var closed = false
  private val ticket = Regex("[a-zA-Z0-9_-]{43}")

  private fun key(): SecretKey {
    val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
    (store.getKey(alias, null) as? SecretKey)?.let { return it }
    return KeyGenerator.getInstance("AES", "AndroidKeyStore").apply {
      init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
        .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
        .setKeySize(256).build())
    }.generateKey()
  }
  private fun save(data: JSONObject) {
    val c = Cipher.getInstance("AES/GCM/NoPadding")
    c.init(Cipher.ENCRYPT_MODE, key())
    val bytes = c.iv + c.doFinal(data.toString().toByteArray())
    val out = file.startWrite()
    try { out.write(bytes); file.finishWrite(out) }
    catch (e: Exception) { file.failWrite(out); throw e }
  }
  private fun read(): JSONObject? {
    if (!file.baseFile.exists()) return null
    val bytes = file.readFully()
    val c = Cipher.getInstance("AES/GCM/NoPadding")
    c.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128,bytes,0,12))
    val data = JSONObject(String(c.doFinal(bytes,12,bytes.size-12), Charsets.UTF_8))
    if (data.getLong("expires") > System.currentTimeMillis()/1000) return data
    file.delete()
    return null
  }
  private fun online(): Boolean {
    val m = context.getSystemService(ConnectivityManager::class.java) ?: return false
    return m.getNetworkCapabilities(m.activeNetwork)?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) == true
  }
  private fun post(path: String, data: JSONObject, token: String?): JSONObject {
    if (!online()) throw Failure("E_OFFLINE")
    val req = Request.Builder().url("https://antinex-api.juarpla.workers.dev/v1/account/$path")
      .post(data.toString().toRequestBody("application/json".toMediaType()))
    if (token != null) req.header("Authorization","Bearer $token")
    client.newCall(req.build()).execute().use {
      when (it.code) {
        401 -> { if (token != null && path != "logout") file.delete(); throw Failure("E_EXPIRED") }
        429 -> throw Failure("E_LIMIT")
        200 -> return JSONObject(it.peekBody(8192).string())
        else -> throw Failure("E_ACCOUNT")
      }
    }
  }

  private fun snapshot(data: JSONObject?) = Arguments.createMap().apply {
    putBoolean("online", online())
    putString("provider", data?.optString("provider") ?: "")
    putString("email", data?.optString("email")?.takeUnless { it == "null" } ?: "")
  }

  private fun resolve(promise: Promise, data: JSONObject?) {
    val result = snapshot(data)
    main.post {
      busy = false
      promise.resolve(result)
    }
  }

  private fun failed(promise: Promise, error: Exception) {
    main.post {
      busy = false
      promise.reject((error as? Failure)?.code ?: "E_ACCOUNT", "Account unavailable")
    }
  }

  fun perform(action: String, promise: Promise) {
    main.post {
      if (busy || closed) {
        promise.reject("E_BUSY", "Account unavailable")
        return@post
      }
      if (action != "status") busy = true
      io.execute {
        try {
          val saved = read()
          val token = saved?.getString("session")
          when (action) {
            "status" -> promise.resolve(snapshot(saved))
            "me" -> {
              if (token == null) throw Failure("E_EXPIRED")
              val profile = post("me", JSONObject(), token)
              check(profile.getString("provider") == saved.getString("provider"))
              saved.put("email", profile.opt("email"))
              save(saved)
              resolve(promise, saved)
            }
            "logout" -> {
              file.delete()
              check(!file.baseFile.exists())
              resolve(promise, null)
              if (token != null) runCatching { post("logout", JSONObject(), token) }
            }
            "delete", "apple", "google" -> {
              val deleting = action == "delete"
              require(deleting == (token != null))
              val provider = saved?.getString("provider") ?: action
              val path = if (deleting) "delete-start" else "start"
              val start = post(path, JSONObject().put("provider", provider), token)
              val login = Login(start.getString("proof"), provider, token, promise)
              openBrowser(Uri.parse(start.getString("url")), login)
            }
            else -> throw Failure("E_ACCOUNT")
          }
        } catch (e: Exception) {
          failed(promise, e)
        }
      }
    }
  }

  private fun openBrowser(uri: Uri, login: Login) {
    val host = if (login.provider == "apple") "appleid.apple.com" else "accounts.google.com"
    require(uri.scheme == "https" && uri.host == host && login.proof.matches(ticket))
    main.post {
      try {
        val activity = context.currentActivity ?: throw Failure("E_CANCEL")
        if (closed || context.lifecycleState != LifecycleState.RESUMED) throw Failure("E_CANCEL")
        pending = login
        activity.startActivity(Intent(Intent.ACTION_VIEW, uri).addCategory(Intent.CATEGORY_BROWSABLE))
        main.postDelayed(expire, 600_000)
      } catch (e: Exception) {
        pending = null
        failed(login.promise, e)
      }
    }
  }

  override fun onNewIntent(intent: Intent) {
    val login = pending ?: return
    val uri = intent.data ?: return
    if (uri.scheme != "com.antinex.login" || uri.authority != "return") return
    val value = uri.lastPathSegment ?: return
    if (value == "cancel") return cancel()
    if (!value.matches(ticket) || uri.toString() != "com.antinex.login://return/$value") return
    main.removeCallbacks(expire)
    pending = null
    io.execute {
      try {
        val path = if (login.token != null) "delete-finish" else "finish"
        val data = JSONObject().put("ticket", value).put("proof", login.proof)
        val result = post(path, data, login.token)
        if (login.token != null) {
          check(result.getBoolean("deleted"))
          file.delete()
          check(!file.baseFile.exists())
          resolve(login.promise, null)
        } else {
          check(result.getString("session").matches(ticket))
          check(result.getString("provider") == login.provider)
          save(result)
          resolve(login.promise, result)
        }
      } catch (e: Exception) {
        failed(login.promise, e)
      }
    }
  }

  private fun cancel() {
    val login = pending ?: return
    main.removeCallbacks(expire)
    pending = null
    failed(login.promise, Failure("E_CANCEL"))
  }

  override fun onHostResume() {
    val login = pending ?: return
    main.postDelayed({ if (pending === login) cancel() }, 500)
  }

  override fun onHostPause() {}
  override fun onHostDestroy() = cancel()

  fun close() {
    main.post {
      closed = true
      cancel()
      io.shutdown()
    }
  }
}
