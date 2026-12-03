package com.inputdirector.mobile

import android.util.Log
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.concurrent.thread

/**
 * Emisor UDP nativo en Kotlin para transiciones por bordes de pantalla.
 * Al ejecutarse directamente dentro del ForegroundService de Android:
 * 1. No depende del ciclo de vida de la Activity (funciona con apps externas en primer plano).
 * 2. No se bloquea cuando Flutter pausa el event loop en segundo plano.
 * 3. Notifica a Input Director en Windows en menos de 1 milisegundo para liberar el cursor inmediatamente.
 */
object DirectUdpTransitionSender {
    private const val TAG = "DirectUdpSender"

    var directorIp: String = ""
    var directorPort: Int = 31234
    var clientSystemIndex: Int = 0

    private var sequence = 1
    private val clientGuid = byteArrayOf(
        0x54.toByte(), 0x5e.toByte(), 0xd4.toByte(), 0xfa.toByte(),
        0x1b.toByte(), 0x28.toByte(), 0x43.toByte(), 0x4f.toByte(),
        0xa5.toByte(), 0xad.toByte(), 0x2b.toByte(), 0xd6.toByte(),
        0xc5.toByte(), 0xc0.toByte(), 0xc1.toByte(), 0x85.toByte()
    )

    fun sendEdgeTransition(edge: Int, positionFraction: Float) {
        val targetIp = directorIp
        if (targetIp.isBlank()) return
        val targetPort = directorPort
        val sysIndex = clientSystemIndex

        thread(isDaemon = true, name = "DirectEdgeSender") {
            try {
                val buffer = ByteBuffer.allocate(140).order(ByteOrder.LITTLE_ENDIAN)
                buffer.putInt(0x12217)
                buffer.putInt(0xd43b8f03.toInt())
                buffer.putInt(0x12217)
                buffer.putInt(140) // 0x0c: Tamaño cabecera
                buffer.putInt(0x1b) // 0x10: Versión
                buffer.putInt(7)    // 0x14: Tipo 7 (Edge Transition)
                buffer.putInt(140)  // 0x18: Longitud total
                buffer.putInt(sequence++) // 0x1c: Secuencia

                // 0x20..0x30: GUID del cliente registrado
                buffer.put(clientGuid)

                // Se completa con la dirección real de la interfaz utilizada.
                buffer.put(byteArrayOf(0, 0, 0, 0))

                buffer.putInt(31234) // 0x34: Puerto local
                buffer.putInt(140)   // 0x38: Tamaño de cabecera
                buffer.putInt(0)     // 0x3c: Sin cifrado

                buffer.position(0x44)
                buffer.putInt(sysIndex)          // 0x44: Índice del cliente en el Director
                buffer.putShort(0)               // 0x48: Monitor index (0)
                buffer.putShort(0)
                val normCoord = (positionFraction * 65535f).toInt().coerceIn(0, 65535)
                buffer.putInt(normCoord)         // 0x4c: Coordenada relativa en el borde
                buffer.putInt(edge)              // 0x50: Dirección (1=Izq, 2=Der, 4=Arr, 8=Abj)
                buffer.putInt(0)                 // 0x54

                val bytes = buffer.array()
                val targetAddr = InetAddress.getByName(targetIp)

                DatagramSocket().use { socket ->
                    socket.connect(targetAddr, targetPort)
                    val localAddress = socket.localAddress.address
                    if (localAddress.size == 4) {
                        System.arraycopy(localAddress, 0, bytes, 0x30, 4)
                    }
                    socket.disconnect()
                    val packet = DatagramPacket(bytes, bytes.size, targetAddr, targetPort)
                    socket.send(packet)
                    if (targetPort != 31234) {
                        val packetDefault = DatagramPacket(bytes, bytes.size, targetAddr, 31234)
                        socket.send(packetDefault)
                    }
                }
                Log.i(TAG, "Notificación Tipo 7 emitida a $targetIp:31234 (borde $edge, coord $normCoord, sistema $sysIndex)")
            } catch (e: Exception) {
                Log.e(TAG, "Error emitiendo Tipo 7 a $targetIp: ${e.message}")
            }
        }
    }
}

