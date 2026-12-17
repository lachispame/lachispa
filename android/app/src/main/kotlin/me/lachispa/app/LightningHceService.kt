package me.lachispa.app

import android.nfc.NdefMessage
import android.nfc.NdefRecord
import android.nfc.cardemulation.HostApduService
import android.os.Bundle

/**
 * NFC Forum Type 4 Tag (Mapping Version 2.0) Host Card Emulation service for
 * broadcasting a Lightning URI (`lightning:lnbc...` or `lightning:lnurl...`).
 *
 * Payload state is kept strictly in memory via the companion object so nothing
 * is persisted to disk and no payload is logged.
 */
class LightningHceService : HostApduService() {

    private enum class SelectedFile {
        NONE,
        CC,
        NDEF,
    }

    private var selectedFile: SelectedFile = SelectedFile.NONE

    override fun processCommandApdu(commandApdu: ByteArray?, extras: Bundle?): ByteArray {
        val apdu = commandApdu ?: return SW_WRONG_LENGTH
        val activeNdefFile = ndefFileBytes ?: return SW_FILE_NOT_FOUND

        if (apdu.size < 4) {
            return SW_WRONG_LENGTH
        }

        // 1. SELECT NDEF Tag Application by AID (D2760000850101), with or without trailing Le
        if (isSelectNdefApplication(apdu)) {
            selectedFile = SelectedFile.NONE
            return SW_OK
        }

        // 2. SELECT File by 2-byte File Identifier (E103 = CC, E104 = NDEF)
        if (isSelectFile(apdu)) {
            val fileIdHi = apdu[5]
            val fileIdLo = apdu[6]
            return when {
                fileIdHi == CC_FILE_ID[0] && fileIdLo == CC_FILE_ID[1] -> {
                    selectedFile = SelectedFile.CC
                    SW_OK
                }
                fileIdHi == NDEF_FILE_ID[0] && fileIdLo == NDEF_FILE_ID[1] -> {
                    selectedFile = SelectedFile.NDEF
                    SW_OK
                }
                else -> {
                    selectedFile = SelectedFile.NONE
                    SW_FILE_NOT_FOUND
                }
            }
        }

        // 3. READ BINARY (00 B0 P1 P2 Le)
        if (apdu[0] == CLA_DEFAULT && apdu[1] == INS_READ_BINARY && apdu.size >= 5) {
            val source = when (selectedFile) {
                SelectedFile.CC -> CC_FILE
                SelectedFile.NDEF -> activeNdefFile
                SelectedFile.NONE -> return SW_COMMAND_NOT_ALLOWED
            }

            val offset = ((apdu[2].toInt() and 0xFF) shl 8) or (apdu[3].toInt() and 0xFF)
            val leRaw = apdu[4].toInt() and 0xFF
            // Per ISO/IEC 7816-4, Le = 0x00 requests 256 bytes.
            val requestedLen = if (leRaw == 0) 256 else leRaw

            if (offset >= source.size) {
                return SW_WRONG_P1_P2
            }

            val end = minOf(offset + requestedLen, source.size)
            val chunkLen = end - offset
            val response = ByteArray(chunkLen + 2)
            System.arraycopy(source, offset, response, 0, chunkLen)
            response[chunkLen] = SW_OK[0]
            response[chunkLen + 1] = SW_OK[1]
            return response
        }

        return SW_INS_NOT_SUPPORTED
    }

    override fun onDeactivated(reason: Int) {
        selectedFile = SelectedFile.NONE
    }

    private fun isSelectNdefApplication(apdu: ByteArray): Boolean {
        if (apdu.size < 5 + NDEF_AID.size) return false
        if (apdu[0] != CLA_DEFAULT || apdu[1] != INS_SELECT || apdu[2] != 0x04.toByte() || apdu[3] != 0x00.toByte()) {
            return false
        }
        val lc = apdu[4].toInt() and 0xFF
        if (lc != NDEF_AID.size) return false
        for (i in NDEF_AID.indices) {
            if (apdu[5 + i] != NDEF_AID[i]) return false
        }
        return true
    }

    private fun isSelectFile(apdu: ByteArray): Boolean {
        if (apdu.size < 7) return false
        return apdu[0] == CLA_DEFAULT &&
            apdu[1] == INS_SELECT &&
            apdu[2] == 0x00.toByte() &&
            apdu[3] == 0x0C.toByte() &&
            apdu[4] == 0x02.toByte()
    }

    companion object {
        private const val CLA_DEFAULT: Byte = 0x00
        private const val INS_SELECT: Byte = 0xA4.toByte()
        private const val INS_READ_BINARY: Byte = 0xB0.toByte()

        private const val MAX_NDEF_FILE_SIZE = 0x7FFF // 32767 bytes

        private val NDEF_AID = byteArrayOf(
            0xD2.toByte(), 0x76, 0x00, 0x00, 0x85.toByte(), 0x01, 0x01
        )
        private val CC_FILE_ID = byteArrayOf(0xE1.toByte(), 0x03)
        private val NDEF_FILE_ID = byteArrayOf(0xE1.toByte(), 0x04)

        // Capability Container (NFC Forum Type 4 Tag v2.0, 15 bytes):
        // CCLEN=15, Version=2.0, MLe=246, MLc=246, NDEF File Control TLV (ID=E104, MaxSize=32767, Read=00, Write=FF)
        private val CC_FILE = byteArrayOf(
            0x00, 0x0F,
            0x20,
            0x00, 0xF6.toByte(),
            0x00, 0xF6.toByte(),
            0x04, 0x06,
            0xE1.toByte(), 0x04,
            0x7F, 0xFF.toByte(),
            0x00,
            0xFF.toByte(),
        )

        private val SW_OK = byteArrayOf(0x90.toByte(), 0x00)
        private val SW_WRONG_LENGTH = byteArrayOf(0x67, 0x00)
        private val SW_COMMAND_NOT_ALLOWED = byteArrayOf(0x69, 0x86.toByte())
        private val SW_FILE_NOT_FOUND = byteArrayOf(0x6A, 0x82.toByte())
        private val SW_WRONG_P1_P2 = byteArrayOf(0x6B, 0x00)
        private val SW_INS_NOT_SUPPORTED = byteArrayOf(0x6D, 0x00)

        @Volatile
        private var ndefFileBytes: ByteArray? = null

        fun setPayload(content: String): Boolean {
            val trimmed = content.trim()
            if (trimmed.isEmpty()) return false

            val lower = trimmed.lowercase()
            val record = if (
                lower.startsWith("lightning:") ||
                lower.startsWith("http://") ||
                lower.startsWith("https://")
            ) {
                NdefRecord.createUri(trimmed)
            } else {
                NdefRecord.createTextRecord("en", trimmed)
            }

            val messageBytes = NdefMessage(arrayOf(record)).toByteArray()
            if (messageBytes.size + 2 > MAX_NDEF_FILE_SIZE) {
                return false
            }

            val ndefFile = ByteArray(messageBytes.size + 2)
            ndefFile[0] = ((messageBytes.size shr 8) and 0xFF).toByte()
            ndefFile[1] = (messageBytes.size and 0xFF).toByte()
            System.arraycopy(messageBytes, 0, ndefFile, 2, messageBytes.size)

            ndefFileBytes = ndefFile
            return true
        }

        fun clearPayload() {
            ndefFileBytes = null
        }
    }
}
