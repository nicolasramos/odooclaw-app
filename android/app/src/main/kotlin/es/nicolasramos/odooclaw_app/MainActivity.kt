package es.nicolasramos.odooclaw_app

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Forwards `odoooclaw://` deep links (D9, CA13) to the Flutter side.
 *
 * Cold start: the intent arrives in [onCreate]/[onNewIntent] and the
 * URI is handed to Flutter through the `odoooclaw/deep_link` channel.
 * Warm start (singleTop): [onNewIntent] delivers the same way.
 */
class MainActivity : FlutterActivity() {
    private val deepLinkChannel = "odoooclaw/deep_link"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, deepLinkChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "consumePendingLink" -> {
                        val uri = pendingDeepLink
                        pendingDeepLink = null
                        result.success(uri?.toString())
                    }
                    else -> result.notImplemented()
                }
            }
        pendingDeepLink = intent?.data ?: pendingDeepLink
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        pendingDeepLink = intent.data
        // Notify the Flutter side that a new link arrived (warm start).
        val engine = flutterEngine ?: return
        val messenger = engine.dartExecutor.binaryMessenger
        MethodChannel(messenger, deepLinkChannel)
            .invokeMethod("onDeepLink", pendingDeepLink?.toString())
    }

    companion object {
        private var pendingDeepLink: android.net.Uri? = null
    }
}
