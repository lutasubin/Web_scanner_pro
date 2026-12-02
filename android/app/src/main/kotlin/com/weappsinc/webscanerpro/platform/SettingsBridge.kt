package com.weappsinc.webscanerpro.platform

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class SettingsBridge(private val context: Context) {
    private val appContext = context.applicationContext
    private val worker = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    private fun preferences() =
        appContext.getSharedPreferences("web_scanner_settings", Context.MODE_PRIVATE)

    fun handle(call: MethodCall, result: MethodChannel.Result): Boolean {
        when (call.method) {
            "getSettings" -> worker.execute {
                try {
                    val prefs = preferences()
                    val data = mapOf(
                        "theme" to prefs.getString("theme", "system"),
                        "onboardingDone" to prefs.getBoolean("onboardingDone", false),
                        "languageCode" to prefs.getString("languageCode", "vi"),
                        "showHomeHand" to prefs.getBoolean("showHomeHand", true),
                        "shownNotifyDialog" to prefs.getBoolean("shownNotifyDialog", false),
                        "shownStorageDialog" to prefs.getBoolean("shownStorageDialog", false),
                        "captureEnabled" to prefs.getBoolean("captureEnabled", true),
                        "ratedStars" to prefs.getInt("ratedStars", 0),
                        "ratePromptCount" to prefs.getInt("ratePromptCount", 0),
                        "lastRatePromptAtMs" to prefs.getLong("lastRatePromptAtMs", 0L),
                        "rateActionsSincePrompt" to prefs.getInt("rateActionsSincePrompt", 0),
                    )
                    mainHandler.post { result.success(data) }
                } catch (_: Exception) {
                    mainHandler.post {
                        result.error("settings_failed", "Không đọc được cài đặt.", null)
                    }
                }
            }
            "updateSettings" -> update(call, result)
            "openExternalUrl" -> openExternalUrl(call, result)
            else -> return false
        }
        return true
    }

    private fun openExternalUrl(call: MethodCall, result: MethodChannel.Result) {
        val url = call.argument<String>("url").orEmpty().trim()
        if (url.isBlank()) {
            result.error("invalid_url", "URL không hợp lệ.", null)
            return
        }
        try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            result.success(null)
        } catch (_: Exception) {
            result.error("open_url_failed", "Không mở được liên kết.", null)
        }
    }

    private fun update(call: MethodCall, result: MethodChannel.Result) {
        val theme = call.argument<String>("theme")
        if (theme != null && theme !in setOf("system", "light", "dark")) {
            result.error("invalid_theme", "Giao diện không hợp lệ.", null)
            return
        }
        val onboardingDone = call.argument<Boolean>("onboardingDone")
        val languageCode = call.argument<String>("languageCode")
        val showHomeHand = call.argument<Boolean>("showHomeHand")
        val shownNotifyDialog = call.argument<Boolean>("shownNotifyDialog")
        val shownStorageDialog = call.argument<Boolean>("shownStorageDialog")
        val captureEnabled = call.argument<Boolean>("captureEnabled")
        val ratedStars = call.argument<Int>("ratedStars")
        val ratePromptCount = call.argument<Int>("ratePromptCount")
        val lastRatePromptAtMs = call.argument<Number>("lastRatePromptAtMs")
        val rateActionsSincePrompt = call.argument<Int>("rateActionsSincePrompt")

        worker.execute {
            try {
                val editor = preferences().edit()
                theme?.let { editor.putString("theme", it) }
                onboardingDone?.let { editor.putBoolean("onboardingDone", it) }
                languageCode?.let { editor.putString("languageCode", it) }
                showHomeHand?.let { editor.putBoolean("showHomeHand", it) }
                shownNotifyDialog?.let { editor.putBoolean("shownNotifyDialog", it) }
                shownStorageDialog?.let { editor.putBoolean("shownStorageDialog", it) }
                captureEnabled?.let { editor.putBoolean("captureEnabled", it) }
                ratedStars?.let { editor.putInt("ratedStars", it.coerceIn(0, 5)) }
                ratePromptCount?.let { editor.putInt("ratePromptCount", it.coerceAtLeast(0)) }
                lastRatePromptAtMs?.let { editor.putLong("lastRatePromptAtMs", it.toLong().coerceAtLeast(0L)) }
                rateActionsSincePrompt?.let { editor.putInt("rateActionsSincePrompt", it.coerceAtLeast(0)) }
                editor.apply()
                mainHandler.post { result.success(null) }
            } catch (_: Exception) {
                mainHandler.post {
                    result.error("settings_failed", "Không lưu được cài đặt.", null)
                }
            }
        }
    }
}
