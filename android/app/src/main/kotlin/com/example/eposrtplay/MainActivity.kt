package com.example.eposrtplay

import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Hosts the Flutter UI and one small MethodChannel that opens UPI apps.
 *
 * IMPORTANT: this class only OPENS a payment app. The result that comes back
 * (response string, Status extra) is reported by the other app on the device,
 * so it is untrusted: Dart may use it for wording, never to credit a wallet.
 * The wallet is credited only by Cloud Functions after the payment is verified.
 */
class MainActivity : FlutterActivity() {

    companion object {
        private const val CHANNEL = "com.esportplay/upi"
        private const val GOOGLE_PAY_PACKAGE = "com.google.android.apps.nbu.paisa.user"
        private const val REQUEST_UPI = 7421
    }

    /** The Dart call waiting for the payment app to return. One at a time. */
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result -> onMethodCall(call, result) }
    }

    private fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isGooglePayInstalled" -> result.success(isGooglePayInstalled())
            "launchGooglePay" -> launchUpi(call.argument<String>("uri"), googlePayOnly = true, result = result)
            "launchUpiChooser" -> launchUpi(call.argument<String>("uri"), googlePayOnly = false, result = result)
            else -> result.notImplemented()
        }
    }

    private fun isGooglePayInstalled(): Boolean {
        return try {
            val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageInfo(GOOGLE_PAY_PACKAGE, PackageManager.PackageInfoFlags.of(0))
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(GOOGLE_PAY_PACKAGE, 0)
            }
            // A disabled app is installed but cannot be opened.
            info.applicationInfo?.enabled ?: true
        } catch (e: PackageManager.NameNotFoundException) {
            false
        }
    }

    /**
     * Opens a upi://pay link.
     *  - googlePayOnly = true : only Google Pay India (package-pinned intent).
     *  - googlePayOnly = false: Android's chooser, every installed UPI app.
     *
     * Replies with a map: {"status": ...} where status is one of
     * NOT_INSTALLED, CANNOT_OPEN, NO_UPI_APP or RETURNED. On RETURNED the map
     * also carries "resultCode", "response" and "statusExtra" from the app.
     */
    private fun launchUpi(uriString: String?, googlePayOnly: Boolean, result: MethodChannel.Result) {
        if (pendingResult != null) {
            result.error("BUSY", "A payment app is already open.", null)
            return
        }

        val uri: Uri? = try {
            if (uriString.isNullOrBlank()) null else Uri.parse(uriString)
        } catch (e: Exception) {
            null
        }
        // Only ever hand a upi://pay link to another app.
        if (uri == null || uri.scheme != "upi" || uri.host != "pay") {
            result.error("INVALID_URI", "Not a upi://pay link.", null)
            return
        }

        val intent = Intent(Intent.ACTION_VIEW, uri)

        val toStart: Intent
        if (googlePayOnly) {
            if (!isGooglePayInstalled()) {
                result.success(mapOf("status" to "NOT_INSTALLED"))
                return
            }
            intent.setPackage(GOOGLE_PAY_PACKAGE)
            toStart = intent
        } else {
            val handlers = packageManager.queryIntentActivities(intent, 0)
            if (handlers.isEmpty()) {
                result.success(mapOf("status" to "NO_UPI_APP"))
                return
            }
            toStart = Intent.createChooser(intent, "Pay with a UPI app")
        }

        try {
            pendingResult = result
            @Suppress("DEPRECATION")
            startActivityForResult(toStart, REQUEST_UPI)
        } catch (e: ActivityNotFoundException) {
            pendingResult = null
            result.success(mapOf("status" to if (googlePayOnly) "CANNOT_OPEN" else "NO_UPI_APP"))
        } catch (e: SecurityException) {
            pendingResult = null
            result.success(mapOf("status" to if (googlePayOnly) "CANNOT_OPEN" else "NO_UPI_APP"))
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_UPI) return

        val result = pendingResult ?: return
        pendingResult = null
        result.success(
            mapOf(
                "status" to "RETURNED",
                "resultCode" to resultCode,
                "response" to data?.getStringExtra("response"),
                "statusExtra" to data?.getStringExtra("Status"),
            )
        )
    }

    override fun onDestroy() {
        // The Dart side is gone with the engine; drop the reference.
        pendingResult = null
        super.onDestroy()
    }
}