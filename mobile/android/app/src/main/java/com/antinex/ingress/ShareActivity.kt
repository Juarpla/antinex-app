package com.antinex.ingress

import android.app.Activity
import android.app.AlertDialog
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import com.antinex.R
import com.antinex.BuildConfig
import com.antinex.inference.AudioClassifier

/** A native target. The full app opens only when the user asks to see the result. */
class ShareActivity : Activity() {
  private var dialog: AlertDialog? = null

  override fun onCreate(state: Bundle?) {
    super.onCreate(state)
    if (intent.action != Intent.ACTION_SEND) { finish(); return }
    val local = Intake.localized(this)
    Thread {
      val row = runCatching {
        val audio = intent.type?.startsWith("audio/") == true
        val start = android.os.SystemClock.elapsedRealtime()
        val data = if (audio) readAudio() else {
          require(intent.type == "text/plain")
          val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT) ?: intent.clipData?.getItemAt(0)?.text
          require(text != null && text.length <= 8192)
          text.toString().trim().toByteArray().also { require(it.size in 1..8192) }
        }
        Intake.accept(applicationContext, if (audio) "audio" else "share", data)?.row.also {
          if (audio && BuildConfig.DEBUG) {
            val elapsed = android.os.SystemClock.elapsedRealtime() - start
            android.util.Log.i("AntinexH5", "total_ms=$elapsed")
          }
        }
      }.getOrNull()
      runOnUiThread {
        if (isFinishing || isDestroyed) return@runOnUiThread
        val message = when (row?.optString("reason")) {
          null -> R.string.share_failed
          "textHigh" -> R.string.text_high
          "textLow" -> R.string.text_low
          "audioHigh", "audioLow", "audioUnsure" -> R.string.share_audio
          "audioShort", "audioLong", "audioQuiet" -> R.string.audio_length
          "audioCorrupt", "audioUnsupported" -> R.string.audio_format
          "ip", "userinfo", "http" -> R.string.risk_title
          "none" -> R.string.share_clear
          else -> R.string.share_uncertain
        }
        val builder = AlertDialog.Builder(this, android.R.style.Theme_Material_Dialog_Alert)
          .setTitle("Antinex").setMessage(local.getString(message))
          .setNegativeButton(local.getString(R.string.share_done)) { _, _ -> finish() }
          .setOnCancelListener { finish() }
        if (row != null) builder.setPositiveButton(local.getString(R.string.share_open)) { _, _ ->
          startActivity(Intake.open(this, row.getString("id")))
          finish()
        }
        dialog = builder.show()
      }
    }.start()
  }

  @Suppress("DEPRECATION")
  private fun readAudio(): ByteArray {
    val uri = intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM) ?: intent.clipData?.getItemAt(0)?.uri
    return AudioClassifier.read(this, requireNotNull(uri))
  }

  override fun onDestroy() {
    dialog?.dismiss()
    super.onDestroy()
  }
}
