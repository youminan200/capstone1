package com.findy.app.findy_app

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "kr.findy.lostfound/secure_session"
    private val prefsName = "findy_secure_session"
    private val sessionKey = "session_json"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                val prefs = applicationContext.getSharedPreferences(prefsName, Context.MODE_PRIVATE)
                when (call.method) {
                    "save" -> {
                        val value = call.argument<String>("value")
                        if (value != null) {
                            prefs.edit().putString(sessionKey, value).apply()
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }
                    "read" -> {
                        result.success(prefs.getString(sessionKey, null))
                    }
                    "clear" -> {
                        prefs.edit().remove(sessionKey).apply()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
