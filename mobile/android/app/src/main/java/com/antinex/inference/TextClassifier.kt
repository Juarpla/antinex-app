package com.antinex.inference

import android.content.Context
import android.os.SystemClock
import android.util.Log
import com.antinex.BuildConfig
import com.antinex.engine.LinkRules
import java.security.MessageDigest
import org.json.JSONObject

object TextClassifier {
  data class Decision(val reason: String, val version: String)

  private val library by lazy { System.loadLibrary("antinex_text") }
  private external fun runModel(input: ByteArray, model: ByteArray): String

  fun analyze(context: Context, text: String, rules: LinkRules): Decision {
    val signal = rules.message(text)
    if (signal != null && (signal != "none" || rules.evaluate(text) != null)) {
      return Decision(signal, rules.version)
    }
    val start = SystemClock.elapsedRealtimeNanos()
    val unavailable = Decision("textUnavailable", rules.version)
    val prediction = try {
      val manifest = JSONObject(context.assets.open("text.json").bufferedReader().use { it.readText() })
      val bytes = context.assets.open("antinex.ftz").use { it.readBytes() }
      require(bytes.size == manifest.getInt("bytes") && bytes.size <= 2097152)
      val sha = MessageDigest.getInstance("SHA-256").digest(bytes)
      val expected = manifest.getString("sha256").chunked(2).map { it.toInt(16).toByte() }.toByteArray()
      require(sha.contentEquals(expected))
      library
      val reason = runModel(text.toByteArray(), bytes)
      Decision(reason, rules.version + " · " + manifest.getString("version"))
    } catch (_: Exception) {
      unavailable
    } catch (_: LinkageError) {
      unavailable
    }
    if (BuildConfig.DEBUG) {
      val elapsed = (SystemClock.elapsedRealtimeNanos() - start) / 1000
      Log.i("AntinexH4", if (prediction.reason == "textUnavailable") "text_unavailable" else "text_local_us=$elapsed")
    }
    return prediction
  }
}
