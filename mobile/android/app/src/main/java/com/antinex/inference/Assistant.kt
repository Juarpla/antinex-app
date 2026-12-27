package com.antinex.inference

import android.os.SystemClock
import android.util.Log
import com.antinex.BuildConfig
import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.LifecycleEventListener
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.common.LifecycleState
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.Executors
import okhttp3.Call
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject

/** Foreground only. A single worker owns the package and the inference session. */
class Assistant(private val context: ReactApplicationContext) : LifecycleEventListener {
  private val worker = Executors.newSingleThreadExecutor()
  private val manifest by lazy {
    JSONObject(context.assets.open("assistant.json").bufferedReader().use { it.readText() })
  }
  private val file by lazy { File(context.noBackupFilesDir, manifest.getString("version") + ".gguf") }
  private val staging by lazy { File(context.noBackupFilesDir, "assistant.partial") }
  private val length get() = manifest.getLong("bytes")
  private val supported = android.os.Process.is64Bit()
  @Volatile private var percent = 0
  @Volatile private var call: Call? = null
  @Volatile private var failure: String? = null
  @Volatile private var generation = false
  @Volatile private var cancelled = false
  private val library = lazy { System.loadLibrary("antinex_assistant") }
  private external fun ticket(): Long
  private external fun stop()
  private external fun explain(path: String, reason: String, es: Boolean, token: Long): String?

  init { worker.execute { staging.delete() } }

  fun status(promise: Promise) {
    try {
      val state = when {
        !supported -> "unsupported"
        call != null -> "downloading"
        failure != null -> failure
        !file.exists() -> "missing"
        file.length() != length -> "invalid"
        else -> "ready"
      }
      promise.resolve(Arguments.createMap().apply {
        putString("state", state)
        putString("version", manifest.getString("version"))
        putInt("percent", percent)
      })
    } catch (_: Exception) { promise.reject("E_PACKAGE", "Package unavailable") }
  }

  private fun matches(input: File, abort: () -> Boolean): Boolean {
    if (input.length() != length) return false
    val sha = MessageDigest.getInstance("SHA-256")
    val buffer = ByteArray(256 * 1024)
    input.inputStream().use {
      while (!abort()) {
        val n = it.read(buffer)
        if (n < 0) break
        sha.update(buffer, 0, n)
      }
    }
    val expected = manifest.getString("sha256").chunked(2).map { it.toInt(16).toByte() }.toByteArray()
    return !abort() && MessageDigest.isEqual(sha.digest(), expected)
  }

  @Synchronized fun install(promise: Promise) {
    if (!supported || call != null || generation) {
      promise.reject("E_BUSY", "Unavailable")
      return
    }
    val download = OkHttpClient.Builder().followSslRedirects(false).build()
      .newCall(Request.Builder().url(manifest.getString("url")).build())
    val prior = failure
    percent = 0
    failure = null
    call = download
    worker.execute {
      var error: String? = null
      try {
        download.execute().use { response ->
          require(response.code == 200)
          val body = requireNotNull(response.body)
          require(body.contentLength() in listOf(-1L, length))
          body.byteStream().use { source ->
            staging.outputStream().use { output ->
              val buffer = ByteArray(128 * 1024)
              var total = 0L
              while (!download.isCanceled()) {
                val n = source.read(buffer)
                if (n < 0) break
                total += n
                require(total <= length)
                output.write(buffer, 0, n)
                percent = (total * 100 / length).toInt()
              }
              output.fd.sync()
            }
          }
        }
        if (!matches(staging) { download.isCanceled() }) {
          error = "invalid"
        } else synchronized(this) {
          if (!download.isCanceled()) check(staging.renameTo(file))
        }
      } catch (_: Exception) {
        error = "failed"
      } finally {
        staging.delete()
        synchronized(this) {
          failure = if (download.isCanceled()) prior else error
          call = null
        }
        if (error == null || download.isCanceled()) promise.resolve(null)
        else promise.reject("E_PACKAGE", "Download failed")
      }
    }
  }

  @Synchronized fun cancelInstall() { call?.cancel() }

  @Synchronized fun remove(promise: Promise) {
    if (call != null || generation || (file.exists() && !file.delete())) {
      promise.reject("E_BUSY", "Removal unavailable")
      return
    }
    failure = null
    promise.resolve(null)
  }

  @Synchronized fun assist(reason: String, locale: String, promise: Promise) {
    if (generation || call != null || !supported || context.lifecycleState != LifecycleState.RESUMED) {
      promise.reject("E_BUSY", "Unavailable")
      return
    }
    generation = true
    cancelled = false
    worker.execute {
      var answer: String? = null
      val start = SystemClock.elapsedRealtime()
      try {
        if (!matches(file) { cancelled }) {
          if (!cancelled) failure = if (file.exists()) "invalid" else null
        } else {
          library.value
          val token = ticket()
          if (!cancelled) answer = explain(file.absolutePath, reason, locale == "es-419", token)
        }
      } catch (_: Exception) {
        answer = null
      } catch (_: LinkageError) {
        answer = null
      } finally {
        synchronized(this) {
          generation = false
          if (BuildConfig.DEBUG) Log.i("AntinexH6", "cancelled=$cancelled total_ms=" + (SystemClock.elapsedRealtime()-start))
          if (cancelled) promise.reject("E_CANCEL", "Cancelled")
          else if (answer.isNullOrBlank()) promise.reject("E_ASSIST", "Assistance unavailable")
          else promise.resolve(answer)
        }
      }
    }
  }

  @Synchronized fun cancel() {
    if (!generation) return
    cancelled = true
    if (library.isInitialized()) stop()
  }
  override fun onHostPause() = cancel()
  override fun onHostDestroy() = cancel()
  override fun onHostResume() {}
  fun close() { cancel(); cancelInstall(); worker.shutdown() }
}
