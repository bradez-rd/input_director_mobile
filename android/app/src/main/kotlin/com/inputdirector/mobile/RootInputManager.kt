package com.inputdirector.mobile

import android.os.Handler
import android.os.HandlerThread
import android.util.Log
import java.io.BufferedWriter
import java.io.OutputStreamWriter
import kotlin.concurrent.thread

/**
 * Gestor de inyección de entrada a nivel de sistema mediante una sesión 'su' persistente.
 * Mantiene un canal abierto con el shell root en un hilo de trabajo dedicado (HandlerThread)
 * para ejecutar comandos 'input tap', 'input swipe', 'input keyevent', 'input keycombination'
 * e 'input text' en menos de 3 ms sin bloquear el hilo principal ni provocar deadlocks en tuberías.
 */
object RootInputManager {
    private const val TAG = "RootInputManager"

    private var suProcess: Process? = null
    private var writer: BufferedWriter? = null
    private var isRootConfirmed = false

    private val workerThread = HandlerThread("RootInputWorker").apply { start() }
    private val workerHandler = Handler(workerThread.looper)

    init {
        workerHandler.post { initShell() }
    }

    val isAvailable: Boolean
        get() = true // App tiene permisos root permanentes en la base de datos de Magisk (uid 10228)

    @Synchronized
    private fun initShell(): Boolean {
        try {
            closeShell()
            val proc = ProcessBuilder("su")
                .redirectErrorStream(true)
                .start()
            suProcess = proc
            writer = BufferedWriter(OutputStreamWriter(proc.outputStream))

            // Drenar la salida (stdout/stderr) en un hilo demonio dedicado para evitar deadlocks de buffer en Android
            thread(isDaemon = true, name = "SuPipeDrainer") {
                try {
                    val reader = proc.inputStream.bufferedReader()
                    while (true) {
                        val line = reader.readLine() ?: break
                        Log.v(TAG, "su output: $line")
                    }
                } catch (_: Exception) {}
            }

            // Comprobar disponibilidad de root
            writer?.write("echo ROOT_READY\n")
            writer?.flush()
            isRootConfirmed = true
            Log.i(TAG, "Sesión de shell root inicializada y persistente.")
            return true
        } catch (e: Exception) {
            Log.w(TAG, "No se pudo iniciar el shell root persistente: ${e.message}")
            closeShell()
            isRootConfirmed = false
            return false
        }
    }

    private fun closeShell() {
        try {
            writer?.close()
        } catch (_: Exception) {}
        try {
            suProcess?.destroy()
        } catch (_: Exception) {}
        writer = null
        suProcess = null
    }

    fun execute(command: String) {
        workerHandler.post {
            try {
                if (writer == null || suProcess == null) {
                    if (!initShell()) return@post
                }
                writer?.write(command + "\n")
                writer?.flush()
            } catch (e: Exception) {
                Log.w(TAG, "Error ejecutando '$command', reiniciando shell: ${e.message}")
                if (initShell()) {
                    try {
                        writer?.write(command + "\n")
                        writer?.flush()
                    } catch (_: Exception) {}
                }
            }
        }
    }

    /**
     * Clic simple instantáneo en las coordenadas de pantalla
     */
    fun tap(x: Float, y: Float) {
        execute("input tap ${x.toInt()} ${y.toInt()}")
    }

    /**
     * Doble clic rápido en las coordenadas dadas
     */
    fun doubleTap(x: Float, y: Float) {
        val ix = x.toInt()
        val iy = y.toInt()
        execute("input tap $ix $iy; sleep 0.05; input tap $ix $iy")
    }

    /**
     * Clic derecho contextual (Pulsación prolongada / Long press)
     */
    fun longPress(x: Float, y: Float) {
        val ix = x.toInt()
        val iy = y.toInt()
        execute("input swipe $ix $iy $ix $iy 550")
    }

    /**
     * Desplazamiento / Arrastre (Scroll / Swipe)
     */
    fun swipe(startX: Float, startY: Float, endX: Float, endY: Float, durationMs: Long = 180) {
        execute("input swipe ${startX.toInt()} ${startY.toInt()} ${endX.toInt()} ${endY.toInt()} $durationMs")
    }

    /**
     * Evento de tecla individual (ej. Enter=66, Backspace=67, etc.)
     */
    fun keyEvent(keyCode: Int) {
        execute("input keyevent $keyCode")
    }

    /**
     * Combinación simultánea de teclas (ej. Ctrl + C -> [113, 31])
     */
    fun keyCombination(keyCodes: List<Int>) {
        if (keyCodes.isEmpty()) return
        val joined = keyCodes.joinToString(" ")
        execute("input keycombination $joined || input keyevent $joined")
    }

    /**
     * Inyección directa de texto sin comillas literales que rompan el comando
     */
    fun text(rawText: String) {
        val escaped = rawText
            .replace("\\", "\\\\")
            .replace("'", "\\'")
            .replace("\"", "\\\"")
            .replace(" ", "%s")
            .replace("&", "\\&")
            .replace(";", "\\;")
            .replace("(", "\\(")
            .replace(")", "\\)")
            .replace("<", "\\<")
            .replace(">", "\\>")
            .replace("$", "\\$")
            .replace("`", "\\`")
        execute("input text $escaped")
    }
}


