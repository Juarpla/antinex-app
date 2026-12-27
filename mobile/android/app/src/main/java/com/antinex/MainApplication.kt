package com.antinex

import android.app.Application
import android.util.Log
import com.facebook.react.PackageList
import com.facebook.react.ReactApplication
import com.facebook.react.ReactHost
import com.facebook.react.ReactNativeApplicationEntryPoint.loadReactNative
import com.facebook.react.defaults.DefaultReactHost.getDefaultReactHost

class MainApplication : Application(), ReactApplication {
  private val reactNativeBootstrap by lazy {
    if (BuildConfig.DEBUG) Log.i("AntinexH0", "rn_bootstrap")
    loadReactNative(this)
  }

  override val reactHost: ReactHost by lazy {
    initialiseReactNative()
    if (BuildConfig.DEBUG) Log.i("AntinexH0", "rn_host_created")
    getDefaultReactHost(
      context = applicationContext,
      packageList = PackageList(this).packages.apply { add(com.antinex.bridge.LinkChecksPackage()) },
    )
  }

  fun initialiseReactNative() {
    // The notification listener can start this Application without starting React Native.
    reactNativeBootstrap
  }
}
