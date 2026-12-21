package app.keyvault.keyvault

import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbDeviceConnection
import android.hardware.usb.UsbEndpoint
import android.hardware.usb.UsbInterface
import android.hardware.usb.UsbManager
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.nfc.tech.IsoDep
import android.os.Build
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference

/**
 * Raw CTAP2 transport. Rust builds the CBOR commands. This class only
 * moves bytes over NFC ISO-DEP or USB HID usage page 0xF1D0.
 */
class HardwareKeyBridge(private val activity: Activity) {
    private val usbAction = "app.keyvault.USB_PERMISSION"
    @Volatile private var cancelled = false
    private var isoDep: IsoDep? = null
    private var usbConnection: UsbDeviceConnection? = null
    private var usbInterface: UsbInterface? = null
    private var usbIn: UsbEndpoint? = null
    private var usbOut: UsbEndpoint? = null
    private var cid: ByteArray = byteArrayOf(
        0xff.toByte(),
        0xff.toByte(),
        0xff.toByte(),
        0xff.toByte(),
    )

    fun status(): Map<String, Any> {
        val nfc = NfcAdapter.getDefaultAdapter(activity)
        val usb = activity.getSystemService(Context.USB_SERVICE) as UsbManager
        return mapOf(
            "nfcPresent" to (nfc != null),
            "nfcEnabled" to (nfc?.isEnabled == true),
            "usbPresent" to usb.deviceList.values.any { isFido(it) },
        )
    }

    fun cancel() {
        cancelled = true
        close()
    }

    fun transceive(transport: String, command: ByteArray, timeoutMs: Long): ByteArray {
        cancelled = false
        return if (transport == "usb") {
            transceiveUsb(command, timeoutMs)
        } else {
            transceiveNfc(command, timeoutMs)
        }
    }

    private fun transceiveNfc(command: ByteArray, timeoutMs: Long): ByteArray {
        val adapter = NfcAdapter.getDefaultAdapter(activity)
            ?: throw HardwareKeyException("hardware_unsupported")
        if (!adapter.isEnabled) {
            throw HardwareKeyException("hardware_nfc_disabled")
        }
        val dep = isoDep ?: waitForNfc(adapter, timeoutMs)
        isoDep = dep
        if (!dep.isConnected) {
            dep.connect()
        }
        dep.timeout = timeoutMs.toInt().coerceAtLeast(1000)
        val selected = dep.transceive(
            byteArrayOf(
                0x00,
                0xA4.toByte(),
                0x04,
                0x00,
                0x08,
                0xA0.toByte(),
                0x00,
                0x00,
                0x06,
                0x47,
                0x2F,
                0x00,
                0x01,
                0x00,
            ),
        )
        if (!swOk(selected)) {
            throw HardwareKeyException("hardware_unsupported")
        }
        return nfcCtap(dep, command)
    }

    private fun waitForNfc(adapter: NfcAdapter, timeoutMs: Long): IsoDep {
        val latch = CountDownLatch(1)
        val found = AtomicReference<IsoDep>()
        activity.runOnUiThread {
            adapter.enableReaderMode(
                activity,
                { tag: Tag ->
                    val dep = IsoDep.get(tag)
                    if (dep != null) {
                        found.set(dep)
                        latch.countDown()
                    }
                },
                NfcAdapter.FLAG_READER_NFC_A or
                    NfcAdapter.FLAG_READER_NFC_B or
                    NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK,
                null,
            )
        }
        val ok = latch.await(timeoutMs, TimeUnit.MILLISECONDS)
        activity.runOnUiThread { adapter.disableReaderMode(activity) }
        if (cancelled) {
            throw HardwareKeyException("hardware_cancelled")
        }
        if (!ok) {
            throw HardwareKeyException("hardware_cancelled")
        }
        return found.get() ?: throw HardwareKeyException("hardware_unsupported")
    }

    private fun nfcCtap(dep: IsoDep, command: ByteArray): ByteArray {
        val out = ArrayList<Byte>()
        var offset = 0
        while (offset < command.size) {
            val chunk = minOf(240, command.size - offset)
            val more = offset + chunk < command.size
            val apdu = ByteArray(5 + chunk + 1)
            apdu[0] = if (more) 0x90.toByte() else 0x80.toByte()
            apdu[1] = 0x10
            apdu[2] = 0x00
            apdu[3] = 0x00
            apdu[4] = chunk.toByte()
            System.arraycopy(command, offset, apdu, 5, chunk)
            apdu[apdu.lastIndex] = 0x00
            var response = dep.transceive(apdu)
            while (response.size >= 2 && response[response.size - 2] == 0x61.toByte()) {
                val get = byteArrayOf(0x00, 0xC0.toByte(), 0x00, 0x00, response.last())
                val next = dep.transceive(get)
                response = response.copyOf(response.size - 2) + next
            }
            if (!swOk(response)) {
                throw HardwareKeyException("hardware_unsupported")
            }
            for (i in 0 until response.size - 2) {
                out.add(response[i])
            }
            offset += chunk
        }
        return out.toByteArray()
    }

    private fun transceiveUsb(command: ByteArray, timeoutMs: Long): ByteArray {
        if (usbConnection == null) {
            openUsb(timeoutMs)
        }
        if (cid.contentEquals(byteArrayOf(0xff.toByte(), 0xff.toByte(), 0xff.toByte(), 0xff.toByte()))) {
            initUsb(timeoutMs)
        }
        writeHid(0x90, command, timeoutMs)
        return readHid(0x90, timeoutMs)
    }

    private fun openUsb(timeoutMs: Long) {
        val manager = activity.getSystemService(Context.USB_SERVICE) as UsbManager
        val device = manager.deviceList.values.firstOrNull { isFido(it) }
            ?: throw HardwareKeyException("hardware_unsupported")
        if (!manager.hasPermission(device)) {
            requestUsbPermission(manager, device, timeoutMs)
        }
        if (!manager.hasPermission(device)) {
            throw HardwareKeyException("hardware_usb_denied")
        }
        val intf = fidoInterface(device) ?: throw HardwareKeyException("hardware_unsupported")
        val connection = manager.openDevice(device)
            ?: throw HardwareKeyException("hardware_usb_denied")
        if (!connection.claimInterface(intf, true)) {
            connection.close()
            throw HardwareKeyException("hardware_usb_denied")
        }
        usbConnection = connection
        usbInterface = intf
        for (i in 0 until intf.endpointCount) {
            val endpoint = intf.getEndpoint(i)
            if (endpoint.direction == UsbConstants.USB_DIR_IN) {
                usbIn = endpoint
            } else {
                usbOut = endpoint
            }
        }
        if (usbIn == null || usbOut == null) {
            close()
            throw HardwareKeyException("hardware_unsupported")
        }
    }

    private fun requestUsbPermission(manager: UsbManager, device: UsbDevice, timeoutMs: Long) {
        val latch = CountDownLatch(1)
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                latch.countDown()
            }
        }
        val flags = if (Build.VERSION.SDK_INT >= 31) {
            PendingIntent.FLAG_MUTABLE
        } else {
            0
        }
        val intent = PendingIntent.getBroadcast(activity, 0, Intent(usbAction), flags)
        if (Build.VERSION.SDK_INT >= 33) {
            activity.registerReceiver(receiver, IntentFilter(usbAction), Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            activity.registerReceiver(receiver, IntentFilter(usbAction))
        }
        manager.requestPermission(device, intent)
        latch.await(timeoutMs, TimeUnit.MILLISECONDS)
        activity.unregisterReceiver(receiver)
        if (cancelled) {
            throw HardwareKeyException("hardware_cancelled")
        }
    }

    private fun initUsb(timeoutMs: Long) {
        val nonce = ByteArray(8)
        java.security.SecureRandom().nextBytes(nonce)
        writeHid(0x86, nonce, timeoutMs, broadcast = true)
        val response = readHid(0x86, timeoutMs, broadcast = true)
        if (response.size < 17 || !response.copyOfRange(0, 8).contentEquals(nonce)) {
            throw HardwareKeyException("hardware_unsupported")
        }
        cid = response.copyOfRange(8, 12)
    }

    private fun writeHid(cmd: Int, payload: ByteArray, timeoutMs: Long, broadcast: Boolean = false) {
        val connection = usbConnection ?: throw HardwareKeyException("hardware_unsupported")
        val endpoint = usbOut ?: throw HardwareKeyException("hardware_unsupported")
        val channel = if (broadcast) {
            byteArrayOf(0xff.toByte(), 0xff.toByte(), 0xff.toByte(), 0xff.toByte())
        } else {
            cid
        }
        var offset = 0
        var seq = 0
        val first = ByteArray(64)
        System.arraycopy(channel, 0, first, 0, 4)
        first[4] = (cmd or 0x80).toByte()
        first[5] = ((payload.size shr 8) and 0xff).toByte()
        first[6] = (payload.size and 0xff).toByte()
        val firstCount = minOf(57, payload.size)
        System.arraycopy(payload, 0, first, 7, firstCount)
        if (connection.bulkTransfer(endpoint, first, 64, timeoutMs.toInt()) < 0) {
            throw HardwareKeyException("hardware_unsupported")
        }
        offset = firstCount
        while (offset < payload.size) {
            val packet = ByteArray(64)
            System.arraycopy(channel, 0, packet, 0, 4)
            packet[4] = seq.toByte()
            val count = minOf(59, payload.size - offset)
            System.arraycopy(payload, offset, packet, 5, count)
            if (connection.bulkTransfer(endpoint, packet, 64, timeoutMs.toInt()) < 0) {
                throw HardwareKeyException("hardware_unsupported")
            }
            offset += count
            seq += 1
        }
    }

    private fun readHid(cmd: Int, timeoutMs: Long, broadcast: Boolean = false): ByteArray {
        val connection = usbConnection ?: throw HardwareKeyException("hardware_unsupported")
        val endpoint = usbIn ?: throw HardwareKeyException("hardware_unsupported")
        val first = ByteArray(64)
        if (connection.bulkTransfer(endpoint, first, 64, timeoutMs.toInt()) < 0) {
            throw HardwareKeyException("hardware_cancelled")
        }
        val length = ((first[5].toInt() and 0xff) shl 8) or (first[6].toInt() and 0xff)
        val out = ByteArray(length)
        val firstCount = minOf(57, length)
        System.arraycopy(first, 7, out, 0, firstCount)
        var offset = firstCount
        while (offset < length) {
            val packet = ByteArray(64)
            if (connection.bulkTransfer(endpoint, packet, 64, timeoutMs.toInt()) < 0) {
                throw HardwareKeyException("hardware_cancelled")
            }
            val count = minOf(59, length - offset)
            System.arraycopy(packet, 5, out, offset, count)
            offset += count
        }
        if (!broadcast && (first[4].toInt() and 0x7f) != (cmd and 0x7f) && first[4] != 0xbb.toByte()) {
            // Keepalive packets use 0xBB. A CTAPHID error is 0xBF.
            if (first[4] == 0xbf.toByte()) {
                throw HardwareKeyException("hardware_unsupported")
            }
        }
        return out
    }

    private fun isFido(device: UsbDevice): Boolean {
        return fidoInterface(device) != null
    }

    private fun fidoInterface(device: UsbDevice): UsbInterface? {
        for (i in 0 until device.interfaceCount) {
            val intf = device.getInterface(i)
            if (intf.interfaceClass == 3 && intf.interfaceSubclass == 0) {
                return intf
            }
        }
        return null
    }

    private fun swOk(response: ByteArray): Boolean {
        return response.size >= 2 &&
            response[response.size - 2] == 0x90.toByte() &&
            response[response.size - 1] == 0x00.toByte()
    }

    private fun close() {
        try {
            isoDep?.close()
        } catch (_: Exception) {
        }
        isoDep = null
        try {
            val intf = usbInterface
            if (intf != null) {
                usbConnection?.releaseInterface(intf)
            }
            usbConnection?.close()
        } catch (_: Exception) {
        }
        usbConnection = null
        usbInterface = null
        usbIn = null
        usbOut = null
        cid = byteArrayOf(0xff.toByte(), 0xff.toByte(), 0xff.toByte(), 0xff.toByte())
    }
}

class HardwareKeyException(val token: String) : Exception(token)
