package dev.miravyndev.lobbyledger

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import androidx.fragment.app.FragmentActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

/**
 * The few Android-only bits Lobby Ledger needs, kept in one place so the Dart
 * side stays on plain method calls:
 *
 *   shareFile(path, mime, title)  opens the system share sheet for an export
 *   pickFile()                    opens the document picker, copies the file to
 *                                 cache/picked and returns its path (or null)
 *   authenticate(title)           shows the system biometric / device-credential
 *                                 prompt and returns true when it succeeded
 *   biometricAvailable()          true when the phone has a usable fingerprint
 *                                 or face sensor
 *   openUrl(url)                  opens a web link in the browser
 *
 * Every method answers instead of throwing: the Dart side treats a failed
 * channel call as "not available here" and shows its own message.
 */
class LedgerBridge(private val activity: Activity) : MethodChannel.MethodCallHandler {
    companion object {
        private const val CHANNEL = "dev.miravyndev.lobbyledger/native"
        private const val PICK_REQUEST = 9101
    }

    private var pendingPick: MethodChannel.Result? = null

    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "shareFile" -> shareFile(call, result)
            "pickFile" -> pickFile(result)
            "authenticate" -> authenticate(call, result)
            "biometricAvailable" -> result.success(biometricAvailable())
            "openUrl" -> openUrl(call, result)
            else -> result.notImplemented()
        }
    }

    private fun biometricAvailable(): Boolean {
        return try {
            val manager = BiometricManager.from(activity)
            manager.canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_WEAK) ==
                BiometricManager.BIOMETRIC_SUCCESS
        } catch (e: Exception) {
            false
        }
    }

    private fun authenticate(call: MethodCall, result: MethodChannel.Result) {
        val title = call.argument<String>("title") ?: ""
        val subtitle = call.argument<String>("subtitle") ?: ""
        val fragmentActivity = activity as? FragmentActivity
        if (fragmentActivity == null) {
            result.success(false)
            return
        }
        try {
            var replied = false
            val executor = ContextCompat.getMainExecutor(activity)
            val callback = object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(promptResult: BiometricPrompt.AuthenticationResult) {
                    if (!replied) {
                        replied = true
                        result.success(true)
                    }
                }

                override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                    if (!replied) {
                        replied = true
                        result.success(false)
                    }
                }

                override fun onAuthenticationFailed() {
                    // A wrong finger; the prompt stays open for another try.
                }
            }
            val prompt = BiometricPrompt(fragmentActivity, executor, callback)
            val builder = BiometricPrompt.PromptInfo.Builder()
                .setTitle(title)
                .setAllowedAuthenticators(
                    BiometricManager.Authenticators.BIOMETRIC_WEAK or
                        BiometricManager.Authenticators.DEVICE_CREDENTIAL
                )
            if (subtitle.isNotEmpty()) {
                builder.setSubtitle(subtitle)
            }
            prompt.authenticate(builder.build())
        } catch (e: Exception) {
            result.success(false)
        }
    }

    private fun shareFile(call: MethodCall, result: MethodChannel.Result) {
        val path = call.argument<String>("path")
        val mime = call.argument<String>("mime") ?: "application/octet-stream"
        val title = call.argument<String>("title") ?: ""
        if (path == null) {
            result.error("invalid_args", "No file path was given", null)
            return
        }
        try {
            val file = File(path)
            if (!file.exists()) {
                result.error("not_found", "The file does not exist", null)
                return
            }
            val uri = FileProvider.getUriForFile(activity, activity.packageName + ".fileprovider", file)
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = mime
                putExtra(Intent.EXTRA_STREAM, uri)
                if (title.isNotEmpty()) {
                    putExtra(Intent.EXTRA_SUBJECT, title)
                }
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            activity.startActivity(Intent.createChooser(intent, title))
            result.success(true)
        } catch (e: Exception) {
            result.error("share_failed", e.message ?: "Could not share the file", null)
        }
    }

    private fun openUrl(call: MethodCall, result: MethodChannel.Result) {
        val url = call.argument<String>("url")
        if (url == null) {
            result.error("invalid_args", "No URL was given", null)
            return
        }
        try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
            activity.startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
            result.error("open_failed", e.message ?: "Could not open the link", null)
        }
    }

    private fun pickFile(result: MethodChannel.Result) {
        if (pendingPick != null) {
            result.error("busy", "A file picker is already open", null)
            return
        }
        pendingPick = result
        try {
            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "*/*"
            }
            activity.startActivityForResult(intent, PICK_REQUEST)
        } catch (e: Exception) {
            pendingPick = null
            result.error("pick_failed", e.message ?: "Could not open the file picker", null)
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICK_REQUEST) {
            return
        }
        val result = pendingPick ?: return
        pendingPick = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        try {
            val name = displayName(uri) ?: "import"
            val dot = name.lastIndexOf('.')
            val ext = if (dot >= 0 && dot < name.length - 1) name.substring(dot + 1) else "dat"
            val dir = File(activity.cacheDir, "picked")
            if (!dir.exists()) {
                dir.mkdirs()
            }
            val out = File(dir, "import_" + System.currentTimeMillis() + "." + ext)
            val input = activity.contentResolver.openInputStream(uri)
            if (input == null) {
                result.error("pick_failed", "Could not read the selected file", null)
                return
            }
            input.use { stream ->
                FileOutputStream(out).use { target ->
                    stream.copyTo(target)
                }
            }
            result.success(out.absolutePath)
        } catch (e: Exception) {
            result.error("pick_failed", e.message ?: "Could not read the selected file", null)
        }
    }

    private fun displayName(uri: Uri): String? {
        return try {
            val cursor = activity.contentResolver.query(uri, null, null, null, null)
            if (cursor == null) {
                uri.lastPathSegment
            } else {
                cursor.use { c ->
                    val index = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (index >= 0 && c.moveToFirst()) c.getString(index) else uri.lastPathSegment
                }
            }
        } catch (e: Exception) {
            null
        }
    }
}
