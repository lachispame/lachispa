package me.lachispa.app

import android.content.ComponentName
import android.content.pm.PackageManager
import android.nfc.NfcAdapter
import android.nfc.cardemulation.CardEmulation
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val HCE_CHANNEL = "me.lachispa.app/hce"
    }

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
                                setPreferredHceService()
                            }
                            result.success(ok)
                        }
                    }
                    "stopNfcHce" -> {
                        LightningHceService.clearPayload()
                        unsetPreferredHceService()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun setPreferredHceService() {
        try {
            val adapter = NfcAdapter.getDefaultAdapter(this) ?: return
            val cardEmulation = CardEmulation.getInstance(adapter)
            cardEmulation.setPreferredService(
                this,
                ComponentName(this, LightningHceService::class.java)
            )
        } catch (_: Exception) {
            // Best-effort foreground routing preference.
        }
    }

    private fun unsetPreferredHceService() {
        try {
            val adapter = NfcAdapter.getDefaultAdapter(this) ?: return
            val cardEmulation = CardEmulation.getInstance(adapter)
            cardEmulation.unsetPreferredService(this)
        } catch (_: Exception) {
            // Ignore if already unset or activity is pausing.
        }
    }

    override fun onPause() {
        unsetPreferredHceService()
        super.onPause()
    }

    override fun onDestroy() {
        LightningHceService.clearPayload()
        unsetPreferredHceService()
        super.onDestroy()
    }
}
