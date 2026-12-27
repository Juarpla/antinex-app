package com.antinex.engine

import java.io.File
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Test

class LinkRulesTest {
  @Test
  fun sharedFixtures() {
    val shared = File("../../../shared")
    val rules = LinkRules(JSONObject(shared.resolve("rules/links.json").readText()))
    val fixtures = JSONArray(shared.resolve("fixtures/links.json").readText())
    for (i in 0 until fixtures.length()) {
      val pair = fixtures.getJSONArray(i)
      val expected = if (pair.isNull(1)) null else pair.getString(1)
      assertEquals("fixture $i", expected, rules.evaluate(pair.getString(0)))
    }
    val messages = JSONArray(shared.resolve("fixtures/messages.json").readText())
    for (i in 0 until messages.length()) {
      val pair = messages.getJSONArray(i)
      assertEquals("message $i", if (pair.isNull(1)) null else pair.getString(1), rules.message(pair.getString(0)))
    }
    assertEquals("partial", rules.message("x".repeat(8193)))
    val limit = "https://example.invalid/".padEnd(4096, 'a')
    assertEquals("none", rules.evaluate(limit))
    assertEquals(null, rules.evaluate(limit + "b"))
  }
}
