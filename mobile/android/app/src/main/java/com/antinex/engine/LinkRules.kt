package com.antinex.engine

import org.json.JSONObject

/** Accept a limited, unambiguous subset of HTTP(S). Never resolve or open a link. */
class LinkRules(config: JSONObject) {
  val version = config.getString("version")
  private val maxBytes = config.getInt("maxBytes")
  private val url = Regex(config.getString("urlPattern"))
  private val label = Regex(config.getString("labelPattern"))
  private val shorteners = config.getJSONArray("shorteners").let { list ->
    (0 until list.length()).map { list.getString(it) }
  }

  private val pattern = Regex(config.getString("messagePattern"), RegexOption.IGNORE_CASE)
  private val maxMessageBytes = config.getInt("maxMessageBytes")
  private val maxLinks = config.getInt("maxLinks")
  private val priority = config.getJSONArray("priority").let { list ->
    (0 until list.length()).map { list.getString(it) }
  }

  // Null means no visible URL. Never infer a verdict from a redacted notification.
  fun message(input: String): String? {
    if (input.length > maxMessageBytes || input.toByteArray().size > maxMessageBytes) return "partial"
    val signals = mutableSetOf<String>()
    for ((index, match) in pattern.findAll(input).withIndex()) {
      if (index >= maxLinks) {
        signals.add("partial")
        break
      }
      val token = match.value.trimEnd { it in ",;:!?)']}" }
      val reason = if (token.endsWith("...") || token.endsWith("…")) null
        else evaluate(token.removeSuffix("."))
      signals.add(reason ?: "partial")
    }
    return priority.firstOrNull { it in signals }
  }

  fun evaluate(input: String): String? {
    val text = input.trim()
    if (text.length > maxBytes || text.any { it !in '!'..'~' || it in "\\<>\"`{}|" } ||
      Regex("%(?![0-9a-fA-F]{2})").containsMatchIn(text)) return null
    val match = url.matchEntire(text.lowercase()) ?: return null
    val host = match.groupValues[3]
    val labels = host.split('.')
    if (host.length > 253 || labels.size < 2 || !labels.all(label::matches)) return null
    match.groups[4]?.let { if (it.value.toInt() !in 1..65535) return null }

    val ip = labels.all { part -> part.all { it.isDigit() } }
    if (ip) {
      if (labels.size != 4 || labels.any { it.length > 3 || it.toInt() > 255 ||
          (it.length > 1 && it.first() == '0') }) return null
    } else if (!labels.last().matches(Regex("[a-z]{2,63}")) &&
      !labels.last().startsWith("xn--")) return null

    return when {
      match.groups[2] != null -> "userinfo"
      ip -> "ip"
      match.groupValues[1] == "http" -> "http"
      labels.any { it.startsWith("xn--") } -> "encoded"
      shorteners.any { host == it || host.endsWith(".$it") } -> "short"
      else -> "none"
    }
  }
}
