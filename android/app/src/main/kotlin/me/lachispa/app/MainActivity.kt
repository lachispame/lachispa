package me.lachispa.app

import android.app.PendingIntent
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.nfc.NfcAdapter
import android.nfc.cardemulation.CardEmulation
import android.os.Build
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val HCE_CHANNEL = "me.lachispa.app/hce"
        private const val TAG = "LightningHce"
    }

    private var hceForegroundActive: Boolean = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, HCE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isNfcHceSupported" -> {
                        val supported = packageManager.hasSystemFeature(
                            PackageManager.FEATURE_NFC_HOST_CARD_EMULATION
                        )
                        result.success(supported)
                    }
                    "isNfcEnabled" -> {
                        val adapter = NfcAdapter.getDefaultAdapter(this)
                        result.success(adapter?.isEnabled == true)
                    }
                    "startNfcHce" -> {
                        val content = call.argument<String>("content")
                        if (content.isNullOrBlank()) {
                            result.success(false)
                        } else {
                            val ok = LightningHceService.setPayload(content)
                            if (ok) {
                                hceForegroundActive = true
                                applyHceForegroundMode()
                            }
                            result.success(ok)
                        }
                    }
                    "stopNfcHce" -> {
                        hceForegroundActive = false
                        LightningHceService.clearPayload()
                        releaseHceForegroundMode()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun applyHceForegroundMode() {
        try {
            val adapter = NfcAdapter.getDefaultAdapter(this) ?: return
            val cardEmulation = CardEmulation.getInstance(adapter)
            val preferred = cardEmulation.setPreferredService(
                this,
                ComponentName(this, LightningHceService::class.java)
            )
            Log.d(TAG, "setPreferredService=$preferred")

            // Capture any incidental NFC tag discovery while emulating HCE so
            // other installed NFC apps cannot steal foreground focus on tap.
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                PendingIntent.FLAG_MUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val intent = Intent(this, javaClass).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
            val pendingIntent = PendingIntent.getActivity(this, 0, intent, flags)
            adapter.enableForegroundDispatch(this, pendingIntent, null, null)
        } catch (e: Exception) {
            Log.d(TAG, "applyHceForegroundMode error: ${e.javaClass.simpleName}")
        }
    }

    private fun releaseHceForegroundMode() {
        try {
            val adapter = NfcAdapter.getDefaultAdapter(this) ?: return
            try {
                adapter.disableForegroundDispatch(this)
            } catch (_: Exception) {
                // Ignore if not enabled.
            }
            try {
                val cardEmulation = CardEmulation.getInstance(adapter)
                cardEmulation.unsetPreferredService(this)
            } catch (_: Exception) {
                // Ignore if already unset.
            }
        } catch (_: Exception) {
            // Ignore during lifecycle transitions.
        }
    }

    override fun onNewIntent(intent: Intent) {
        if (hceForegroundActive && (
                intent.action == NfcAdapter.ACTION_NDEF_DISCOVERED ||
                    intent.action == NfcAdapter.ACTION_TECH_DISCOVERED ||
                    intent.action == NfcAdapter.ACTION_TAG_DISCOVERED
                )
        ) {
            Log.d(TAG, "Suppressed foreground NFC tag intent while HCE active")
            return
        }
        super.onNewIntent(intent)
    }

    override fun onResume() {
        super.onResume()
        if (hceForegroundActive) {
            applyHceForegroundMode()
        }
    }

    override fun onPause() {
        releaseHceForegroundMode()
        super.onPause()
    }

    override fun onDestroy() {
        hceForegroundActive = false
        LightningHceService.clearPayload()
        releaseHceForegroundMode()
        super.onDestroy()
    }
}
