package com.ivemoved.ive_moved

import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.ivemoved.app/oauth"
    private var channel: MethodChannel? = null
    private var pendingUri: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "open" -> {
                    val raw = call.arguments as? String
                    if (raw.isNullOrEmpty()) {
                        result.error("bad_url", "Missing url", null)
                        return@setMethodCallHandler
                    }
                    startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(raw)))
                    result.success(null)
                }
                "drain" -> {
                    result.success(pendingUri)
                    pendingUri = null
                }
                else -> result.notImplemented()
            }
        }
        channel = ch
        intent?.data?.let { sendUri(it) }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.data?.let { sendUri(it) }
    }

    private fun sendUri(uri: Uri) {
        val value = uri.toString()
        val ch = channel
        if (ch == null) {
            pendingUri = value
        } else {
            ch.invokeMethod("uri", value)
        }
    }
}
