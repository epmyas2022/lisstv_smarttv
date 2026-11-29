package site.isaacdev.lisstv.tv

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.speech.RecognizerIntent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHOD_CHANNEL = "site.isaacdev.lisstv.tv/launcher"
        private const val EVENT_CHANNEL = "site.isaacdev.lisstv.tv/deep_links"
        private const val VOICE_SEARCH_REQUEST_CODE = 4201
    }

    private val watchNextExecutor = Executors.newSingleThreadExecutor()
    private var initialDeepLink: String? = null
    private var deepLinkSink: EventChannel.EventSink? = null
    private var pendingVoiceResult: MethodChannel.Result? = null
    private lateinit var watchNextManager: WatchNextManager

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        watchNextManager = WatchNextManager(applicationContext)
        captureDeepLink(intent, emitToStream = false)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "upsertWatchNext" -> {
                        @Suppress("UNCHECKED_CAST")
                        val map = call.arguments as? Map<String, Any?>
                        if (map != null) {
                            watchNextExecutor.execute { watchNextManager.upsert(map) }
                        }
                        result.success(null)
                    }
                    "removeWatchNext" -> {
                        val id = call.argument<String>("internalId").orEmpty()
                        watchNextExecutor.execute { watchNextManager.remove(id) }
                        result.success(null)
                    }
                    "syncWatchNextList" -> {
                        @Suppress("UNCHECKED_CAST")
                        val programs = call.argument<List<Map<String, Any?>>>("programs").orEmpty()
                        watchNextExecutor.execute { watchNextManager.syncList(programs) }
                        result.success(null)
                    }
                    "getInitialDeepLink" -> {
                        val link = initialDeepLink
                        initialDeepLink = null
                        result.success(link)
                    }
                    "openNativeTextInput" -> {
                        val title = call.argument<String>("title").orEmpty()
                        val initialValue = call.argument<String>("initialValue").orEmpty()
                        val hint = call.argument<String>("hint").orEmpty()
                        val obscureText = call.argument<Boolean>("obscureText") ?: false
                        val isEmail = call.argument<Boolean>("isEmail") ?: false
                        runOnUiThread {
                            TvTextInputDialog.show(
                                activity = this,
                                title = title,
                                initialValue = initialValue,
                                hint = hint,
                                obscureText = obscureText,
                                isEmail = isEmail,
                            ) { value ->
                                result.success(value)
                            }
                        }
                    }
                    "startVoiceSearch" -> {
                        val prompt = call.argument<String>("prompt")
                            ?: "Di el nombre de una película o serie"
                        pendingVoiceResult?.success(null)
                        pendingVoiceResult = result
                        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                            putExtra(
                                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
                            )
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE, Locale.getDefault())
                            putExtra(RecognizerIntent.EXTRA_PROMPT, prompt)
                        }
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, VOICE_SEARCH_REQUEST_CODE)
                        } catch (_: ActivityNotFoundException) {
                            pendingVoiceResult = null
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    deepLinkSink = events
                    val buffered = initialDeepLink
                    if (buffered != null && events != null) {
                        initialDeepLink = null
                        runOnUiThread { events.success(buffered) }
                    }
                }

                override fun onCancel(arguments: Any?) {
                    deepLinkSink = null
                }
            })
    }

    override fun onDestroy() {
        pendingVoiceResult?.success(null)
        pendingVoiceResult = null
        watchNextExecutor.shutdown()
        super.onDestroy()
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == VOICE_SEARCH_REQUEST_CODE) {
            val callback = pendingVoiceResult
            pendingVoiceResult = null
            if (resultCode == Activity.RESULT_OK) {
                val spoken = data
                    ?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
                    ?.firstOrNull()
                    ?.trim()
                callback?.success(spoken)
            } else {
                callback?.success(null)
            }
            return
        }
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureDeepLink(intent, emitToStream = true)
    }

    private fun captureDeepLink(intent: Intent?, emitToStream: Boolean) {
        val data = intent?.data ?: return
        if (data.scheme != "lisstv") return
        val uriString = data.toString()
        val sink = deepLinkSink
        if (emitToStream && sink != null) {
            runOnUiThread { sink.success(uriString) }
        } else {
            initialDeepLink = uriString
        }
    }
}
