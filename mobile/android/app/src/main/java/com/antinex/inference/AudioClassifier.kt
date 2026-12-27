package com.antinex.inference

import android.content.Context
import android.net.Uri
import java.io.ByteArrayOutputStream
import java.security.MessageDigest
import org.json.JSONObject

object AudioClassifier {
  private val library by lazy { System.loadLibrary("antinex_audio") }
  private external fun runModel(input: ByteArray, model: ByteArray): String

  fun read(context: Context, uri: Uri): ByteArray {
    require(uri.scheme == "content" && !uri.authority.isNullOrEmpty())
    return requireNotNull(context.contentResolver.openInputStream(uri)).use {
      val out = ByteArrayOutputStream()
      val buffer = ByteArray(16384)
      while (true) {
        val n = it.read(buffer)
        if (n < 0) break
        require(n > 0 && out.size() + n <= 8 * 1024 * 1024)
        out.write(buffer, 0, n)
      }
      require(out.size() > 0)
      out.toByteArray()
    }
  }

  @Synchronized fun analyze(context: Context, input: ByteArray): TextClassifier.Decision {
    val unavailable = TextClassifier.Decision("audioUnavailable", "AASIST-L")
    return try {
      val meta = JSONObject(context.assets.open("audio.json").bufferedReader().use { it.readText() })
      val model = context.assets.open("aasist-l.onnx").use { it.readBytes() }
      require(model.size == meta.getInt("bytes") && model.size <= 1048576)
      val expected = meta.getString("sha256").chunked(2).map { it.toInt(16).toByte() }.toByteArray()
      require(MessageDigest.getInstance("SHA-256").digest(model).contentEquals(expected))
      library
      TextClassifier.Decision(runModel(input, model), meta.getString("version"))
    } catch (_: Exception) {
      unavailable
    } catch (_: LinkageError) {
      unavailable
    }
  }
}
