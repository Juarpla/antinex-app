package com.antinex.storage

import android.content.Context
import android.util.AtomicFile
import java.io.File
import java.io.FileNotFoundException
import java.util.UUID
import org.json.JSONArray
import org.json.JSONObject

class CheckStore(context: Context) {
  private val file = AtomicFile(File(context.noBackupFilesDir, "checks-v1.json"))

  // Listener, share activity and React Native use different instances in the same process.
  private companion object { val writer = Any() }

  fun history(): List<JSONObject> = synchronized(writer) {
    val list = try {
      JSONArray(file.readFully().decodeToString())
    } catch (error: FileNotFoundException) {
      if (file.baseFile.exists()) throw error
      return emptyList()
    }
    (0 until list.length()).map { list.getJSONObject(it) }
  }

  data class Saved(val row: JSONObject, val fresh: Boolean)

  fun append(reason: String, version: String, source: String = "manual", tag: String? = null): Saved =
    synchronized(writer) {
      val existing = history()
      val now = System.currentTimeMillis()
      if (tag != null) {
        existing.firstOrNull {
          it.optString("tag") == tag && it.optString("version") == version &&
            now - it.getLong("createdAt") in 0L..3_600_000L
        }?.let { return Saved(it, false) }
      }
      val check = JSONObject()
        .put("id", UUID.randomUUID().toString())
        .put("createdAt", now)
        .put("reason", reason)
        .put("version", version)
        .put("source", source)
        .put("tag", tag)
      val next = JSONArray().put(check)
      existing.take(49).forEach { next.put(it) }
      val stream = file.startWrite()
      try {
        stream.write(next.toString().toByteArray())
        stream.fd.sync()
        file.finishWrite(stream)
      } catch (error: Exception) {
        file.failWrite(stream)
        throw error
      }
      Saved(check, true)
    }
}
