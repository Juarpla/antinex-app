package com.antinex.inference

import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import com.antinex.BuildConfig
import com.facebook.react.bridge.LifecycleEventListener
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.common.LifecycleState
import java.io.IOException
import java.util.concurrent.TimeUnit
import okhttp3.Call
import okhttp3.Callback
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.Response
import org.json.JSONObject

/** Dedicated transport. No cookies, disk cache, diagnostics, retries or redirects. */
class CaseReview(private val context: ReactApplicationContext) : LifecycleEventListener {
  private val client by lazy {
    OkHttpClient.Builder().callTimeout(12, TimeUnit.SECONDS)
      .retryOnConnectionFailure(false).followRedirects(false).followSslRedirects(false).build()
  }
  private val catalog by lazy {
    JSONObject(context.assets.open("review.json").bufferedReader().use { it.readText() })
  }
  private val endpoint = when (val host = BuildConfig.REVIEW_HOST) {
    "" -> null
    "localhost" -> "http://127.0.0.1:18707/v1/case-review"
    else -> "https://$host/v1/case-review"
  }
  private var pending: Call? = null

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

  @Synchronized fun request(reason: String, promise: Promise) {
    if (pending != null || context.lifecycleState != LifecycleState.RESUMED || endpoint == null) {
      promise.reject("E_UNAVAILABLE", "Unavailable")
      return
    }
    if (status() != "online") {
      promise.reject("E_OFFLINE", "Offline")
      return
    }
    try {
      // The caller can select a known signal, never supply a request body.
      val json = catalog.getJSONObject(reason).toString()
      val request = Request.Builder().url(endpoint)
        .header("User-Agent", "Antinex").header("Cache-Control", "no-store")
        .post(json.toRequestBody("application/json".toMediaType())).build()
      val call = client.newCall(request)
      pending = call
      call.enqueue(object : Callback {
        private fun finish(error: String?, answer: String? = null) {
          synchronized(this@CaseReview) {
            pending = null
            if (call.isCanceled()) promise.reject("E_CANCEL", "Cancelled")
            else if (error != null) promise.reject(error, "Review unavailable")
            else promise.resolve(answer)
          }
        }

        override fun onFailure(call: Call, e: IOException) = finish("E_REVIEW")
        override fun onResponse(call: Call, response: Response) {
          try {
            response.use {
              val body = it.body
              if (it.code == 429) return finish("E_LIMIT")
              if (it.code != 200 || body == null || body.contentType()?.subtype != "json" ||
                  body.contentLength() > 512 || body.source().request(513)) return finish("E_REVIEW")
              finish(null, body.string())
            }
          } catch (_: Exception) { finish("E_REVIEW") }
        }
      })
    } catch (_: Exception) {
      pending = null
      promise.reject("E_REVIEW", "Review unavailable")
    }
  }

  @Synchronized fun cancel() { pending?.cancel() }
  override fun onHostPause() = cancel()
  override fun onHostDestroy() = cancel()
  override fun onHostResume() {}
}
