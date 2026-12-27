package com.antinex

import android.os.Bundle
import android.content.Intent
import com.antinex.ingress.Intake
import com.facebook.react.ReactActivity
import com.facebook.react.ReactActivityDelegate
import com.facebook.react.defaults.DefaultReactActivityDelegate

class MainActivity : ReactActivity() {
  override fun onCreate(savedInstanceState: Bundle?) {
    selectCase(intent)
    (application as MainApplication).initialiseReactNative()
    super.onCreate(savedInstanceState)
  }

  override fun onNewIntent(intent: Intent) {
    super.onNewIntent(intent)
    selectCase(intent)
  }

  private fun selectCase(intent: Intent) {
    val id = intent.getStringExtra(Intake.OPEN_CASE) ?: return
    intent.removeExtra(Intake.OPEN_CASE)
    if (id.length != 36) return
    Intake.requestedCase.set(id)
    Intake.changed?.invoke()
  }

  override fun getMainComponentName(): String = "Antinex"

  override fun createReactActivityDelegate(): ReactActivityDelegate =
    DefaultReactActivityDelegate(this, mainComponentName)
}
