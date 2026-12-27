package com.antinex.inference

import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import com.antinex.BuildConfig
import com.facebook.react.bridge.LifecycleEventListener
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.common.LifecycleState
import android.util.Base64
import com.google.android.gms.tasks.Tasks
import com.google.android.play.core.integrity.IntegrityManagerFactory
import com.google.android.play.core.integrity.StandardIntegrityManager
import java.io.File
import java.security.MessageDigest
import java.security.SecureRandom
import java.util.concurrent.TimeUnit
import okhttp3.Call
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONObject

/** Dedicated transport. No cookies, disk cache, diagnostics, retries or redirects. */
class CaseReview(private val context: ReactApplicationContext) : LifecycleEventListener {
  private val client by lazy {
    OkHttpClient.Builder().callTimeout(18, TimeUnit.SECONDS)
      .retryOnConnectionFailure(false).followRedirects(false).followSslRedirects(false).build()
  }
  private val catalog by lazy {
    JSONObject(context.assets.open("review.json").bufferedReader().use { it.readText() })
  }
  private val endpoint = when (val host = BuildConfig.REVIEW_HOST) {
    "" -> null
    "localhost" -> "http://127.0.0.1:18707/v1/case-review"
    else -> if (BuildConfig.PLAY_PROJECT_NUMBER > 0L) "https://$host/v1/case-review" else null
  }
  private var job: Thread? = null
  private var pending: Call? = null
  private class Failed(val code: String) : Exception()
  private fun encoded(bytes: ByteArray) =
    Base64.encodeToString(bytes, Base64.NO_PADDING or Base64.NO_WRAP or Base64.URL_SAFE)

  private fun installation(): String {
    val file = File(context.noBackupFilesDir, "review-install-v1")
    if (!file.exists()) {
      file.writeBytes(ByteArray(32).also { SecureRandom().nextBytes(it) })
    }
    val seed = file.readBytes()
    if (seed.size != 32) throw Failed("E_AUTH")
    return encoded(MessageDigest.getInstance("SHA-256").digest(seed))
  }

  fun status(): String {
    if (endpoint == null) return "disabled"
    val online = runCatching {
      val manager = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
      val caps = manager.getNetworkCapabilities(manager.activeNetwork)
      caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true &&
        caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
    }.getOrDefault(false)
    return if (online) "online" else "offline"
  }

  private fun ready() {
    if (Thread.currentThread().isInterrupted || context.lifecycleState != LifecycleState.RESUMED)
      throw Failed("E_CANCEL")
    if (status() != "online") throw Failed("E_OFFLINE")
  }

  private fun post(url: String, body: String, id: String? = null,
                   nonce: String? = null, proof: String? = null): String {
    val request = Request.Builder().url(url)
      .header("User-Agent", "Antinex").header("Cache-Control", "no-store")
      .post(body.toRequestBody("application/json".toMediaType()))
    if (id != null) request.header("X-Antinex-Platform", "android").header("X-Antinex-Installation", id)
    if (nonce != null && proof != null)
      request.header("X-Antinex-Nonce", nonce).header("X-Antinex-Proof", proof)
    val call = client.newCall(request.build())
    synchronized(this) { ready(); pending = call }
    try {
      call.execute().use {
        val data = it.body
        if (it.code == 429) throw Failed(if (it.header("X-Antinex-Limit") == "daily") "E_DAILY" else "E_LIMIT")
        if (it.code == 401 || it.code == 403) throw Failed("E_AUTH")
        if (it.code != 200 || data == null || data.contentType()?.subtype != "json" ||
            data.contentLength() > 512 || data.source().request(513)) throw Failed("E_REVIEW")
        return data.string()
      }
    } finally { synchronized(this) { pending = null } }
  }

  private fun review(url: String, reason: String): String {
    ready()
    val json = catalog.getJSONObject(reason).toString()
    if (BuildConfig.REVIEW_HOST == "localhost") return post(url, json)
    val id = installation()
    val challenge = post(url.substringBeforeLast('/') + "/review-challenge", "", id)
    val nonce = JSONObject(challenge).getString("nonce")
    if (!nonce.matches(Regex("[a-zA-Z0-9_-]{43}"))) throw Failed("E_AUTH")
    val input = "antinex-review-v1\nandroid\n$id\n$nonce\n$json".toByteArray(Charsets.UTF_8)
    val hash = encoded(MessageDigest.getInstance("SHA-256").digest(input))
    val proof = try {
      ready()
      val manager = IntegrityManagerFactory.createStandard(context)
      val config = StandardIntegrityManager.PrepareIntegrityTokenRequest.builder()
        .setCloudProjectNumber(BuildConfig.PLAY_PROJECT_NUMBER).build()
      val provider = Tasks.await(manager.prepareIntegrityToken(config), 30, TimeUnit.SECONDS)
      ready()
      val req = StandardIntegrityManager.StandardIntegrityTokenRequest.builder().setRequestHash(hash).build()
      Tasks.await(provider.request(req), 15, TimeUnit.SECONDS).token()
    } catch (e: Failed) { throw e }
      catch (e: InterruptedException) { throw Failed("E_CANCEL") }
      catch (_: Exception) { throw Failed("E_AUTH") }
    return post(url, json, id, nonce, proof)
  }

  @Synchronized fun request(reason: String, promise: Promise) {
    val url = endpoint
    if (job != null || url == null || context.lifecycleState != LifecycleState.RESUMED) {
      promise.reject("E_UNAVAILABLE", "Unavailable")
      return
    }
    val thread = Thread({
      try {
        val answer = review(url, reason)
        ready()
        promise.resolve(answer)
      } catch (e: Exception) {
        val code = when {
          Thread.currentThread().isInterrupted -> "E_CANCEL"
          e is Failed -> e.code
          else -> "E_REVIEW"
        }
        promise.reject(code, "Review unavailable")
      } finally { synchronized(this) { job = null } }
    }, "AntinexReview")
    job = thread
    thread.start()
  }

  @Synchronized fun cancel() { job?.interrupt(); pending?.cancel() }
  override fun onHostPause() = cancel()
  override fun onHostDestroy() = cancel()
  override fun onHostResume() {}
}
