package dev.miravyndev.lobbyledger

import android.content.Intent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * Hosts the Flutter engine. FlutterFragmentActivity (not FlutterActivity) is
 * required by androidx.biometric, which the app lock uses.
 */
class MainActivity : FlutterFragmentActivity() {
    private var bridge: LedgerBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val created = LedgerBridge(this)
        bridge = created
        created.attach(flutterEngine.dartExecutor.binaryMessenger)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        bridge?.onActivityResult(requestCode, resultCode, data)
    }
}
