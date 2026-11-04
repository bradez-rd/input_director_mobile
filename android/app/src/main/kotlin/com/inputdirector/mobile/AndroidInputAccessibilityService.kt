package com.inputdirector.mobile

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.graphics.Path
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

class AndroidInputAccessibilityService : AccessibilityService() {

    companion object {
        var instance: AndroidInputAccessibilityService? = null
            private set

        val isRunning: Boolean
            get() = instance != null

        fun windowsVirtualKeyToAndroid(virtualKey: Int): Int? = when (virtualKey) {
            0x08 -> 67 // Backspace
            0x09 -> 61 // Tab
            0x0d -> 66 // Enter
            0x1b -> 111 // Escape
            0x20 -> 62 // Space
            0x21 -> 92 // Page up
            0x22 -> 93 // Page down
            0x23 -> 123 // End
            0x24 -> 122 // Home
            0x25 -> 21 // Left
            0x26 -> 19 // Up
            0x27 -> 22 // Right
            0x28 -> 20 // Down
            0x2c -> 120 // Print Screen (SYSRQ)
            0x2d -> 124 // Insert
            0x2e -> 112 // Delete
            in 0x30..0x39 -> 7 + virtualKey - 0x30
            in 0x41..0x5a -> 29 + virtualKey - 0x41
            in 0x70..0x7b -> 131 + virtualKey - 0x70
            0x5b -> 117 // Left Meta (Win)
            0x5c -> 118 // Right Meta (Win)
            else -> null
        }
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val heldVirtualKeys = mutableSetOf<Int>()
    private var capsLock = false

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        // Monitoreo pasivo de eventos de ventana
    }

    override fun onInterrupt() {
        // Interrupción del servicio
    }

    override fun onDestroy() {
        if (instance == this) instance = null
        super.onDestroy()
    }

    /**
     * Inyección de clic simple mediante dispatchGesture
     */
    fun clickAt(x: Float, y: Float, onComplete: ((Boolean) -> Unit)? = null): Boolean {
        val path = Path()
        path.moveTo(x, y)
        path.lineTo(x + 1f, y + 1f)

        val stroke = GestureDescription.StrokeDescription(path, 0, 50)
        val gesture = GestureDescription.Builder().addStroke(stroke).build()

        return dispatchGesture(gesture, object : GestureResultCallback() {
            override fun onCompleted(gestureDescription: GestureDescription?) {
                onComplete?.invoke(true)
            }

            override fun onCancelled(gestureDescription: GestureDescription?) {
                onComplete?.invoke(false)
            }
        }, mainHandler)
    }

    /**
     * Inyección de doble clic
     */
    fun doubleClickAt(x: Float, y: Float, onComplete: ((Boolean) -> Unit)? = null): Boolean {
        return clickAt(x, y) { firstSuccess ->
            if (firstSuccess) {
                mainHandler.postDelayed({
                    clickAt(x, y, onComplete)
                }, 80)
            } else {
                onComplete?.invoke(false)
            }
        }
    }

    /**
     * Inyección de pulsación prolongada (Long Press / Clic derecho contextual)
     */
    fun longPressAt(x: Float, y: Float, onComplete: ((Boolean) -> Unit)? = null): Boolean {
        val path = Path()
        path.moveTo(x, y)
        path.lineTo(x + 1f, y + 1f)

        val stroke = GestureDescription.StrokeDescription(path, 0, 650)
        val gesture = GestureDescription.Builder().addStroke(stroke).build()

        return dispatchGesture(gesture, object : GestureResultCallback() {
            override fun onCompleted(gestureDescription: GestureDescription?) {
                onComplete?.invoke(true)
            }

            override fun onCancelled(gestureDescription: GestureDescription?) {
                onComplete?.invoke(false)
            }
        }, mainHandler)
    }

    /**
     * Inyección de desplazamiento (Scroll)
     */
    fun scroll(startX: Float, startY: Float, deltaX: Float, deltaY: Float, onComplete: ((Boolean) -> Unit)? = null): Boolean {
        val path = Path()
        path.moveTo(startX, startY)
        val endX = (startX + deltaX).coerceIn(10f, resources.displayMetrics.widthPixels - 10f)
        val endY = (startY + deltaY).coerceIn(10f, resources.displayMetrics.heightPixels - 10f)
        path.lineTo(endX, endY)

        val stroke = GestureDescription.StrokeDescription(path, 0, 220)
        val gesture = GestureDescription.Builder().addStroke(stroke).build()

        return dispatchGesture(gesture, object : GestureResultCallback() {
            override fun onCompleted(gestureDescription: GestureDescription?) {
                onComplete?.invoke(true)
            }

            override fun onCancelled(gestureDescription: GestureDescription?) {
                onComplete?.invoke(false)
            }
        }, mainHandler)
    }

    /**
     * Inyección de texto en la aplicación externa actualmente activa
     */
    fun injectText(text: String): Boolean {
        val rootNode = rootInActiveWindow ?: return false
        val focusedNode = rootNode.findFocus(AccessibilityNodeInfo.FOCUS_INPUT)

        if (focusedNode != null && focusedNode.isEditable) {
            val arguments = Bundle()
            val currentText = focusedNode.text?.toString().orEmpty()
            val selectionStart = focusedNode.textSelectionStart
                .coerceIn(0, currentText.length)
            val selectionEnd = focusedNode.textSelectionEnd
                .coerceIn(0, currentText.length)
            val start = minOf(selectionStart, selectionEnd)
            val end = maxOf(selectionStart, selectionEnd)
            val updatedText = currentText.substring(0, start) + text +
                currentText.substring(end)
            arguments.putCharSequence(
                AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE,
                updatedText
            )
            val success = focusedNode.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, arguments)
            focusedNode.recycle()
            rootNode.recycle()
            return success
        }

        // Si no admite ACTION_SET_TEXT, intentar pegar mediante portapapeles
        val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        val clip = ClipData.newPlainText("InputDirectorText", text)
        clipboard.setPrimaryClip(clip)

        if (focusedNode != null) {
            val pasteSuccess = focusedNode.performAction(AccessibilityNodeInfo.ACTION_PASTE)
            focusedNode.recycle()
            rootNode.recycle()
            return pasteSuccess
        }

        rootNode.recycle()
        return false
    }

    /**
     * Inyección de teclas virtuales rápida y no bloqueante.
     * Utiliza RootInputManager (sesión su abierta en hilo de trabajo) para ejecución
     * en milisegundos sin congelar la interfaz, y delega a la API de Accesibilidad
     * cuando hay campos de texto editables activos.
     */
    fun injectVirtualKey(virtualKey: Int, scanCode: Int, keyUp: Boolean): Boolean {
        if (virtualKey == 0x14 && !keyUp) capsLock = !capsLock
        if (keyUp) {
            heldVirtualKeys.remove(virtualKey)
            return true
        }
        if (virtualKey in setOf(0x10, 0x11, 0x12, 0x5b)) { // Shift, Ctrl, Alt, Win
            heldVirtualKeys.add(virtualKey)
            return true
        }

        // 1. Manejo de combinaciones con modificadores (ej. Ctrl+C, Ctrl+V, Alt+Tab, Win+D)
        val hasModifiers = heldVirtualKeys.contains(0x11) || heldVirtualKeys.contains(0x12) || heldVirtualKeys.contains(0x5b)
        if (hasModifiers) {
            val keyCodes = mutableListOf<Int>()
            if (heldVirtualKeys.contains(0x11)) keyCodes.add(113) // KEYCODE_CTRL_LEFT
            if (heldVirtualKeys.contains(0x12)) keyCodes.add(57)  // KEYCODE_ALT_LEFT
            if (heldVirtualKeys.contains(0x10)) keyCodes.add(59)  // KEYCODE_SHIFT_LEFT
            if (heldVirtualKeys.contains(0x5b)) keyCodes.add(117) // KEYCODE_META_LEFT
            val targetCode = windowsVirtualKeyToAndroid(virtualKey)
            if (targetCode != null) {
                keyCodes.add(targetCode)
                RootInputManager.keyCombination(keyCodes)
                return true
            }
        }

        // 2. Teclas de edición y navegación
        when (virtualKey) {
            0x08 -> { // Backspace
                if (!deleteFromFocusedField(backward = true)) {
                    RootInputManager.keyEvent(67) // KEYCODE_DEL
                }
                return true
            }
            0x0d -> { // Enter
                if (!injectText("\n")) {
                    RootInputManager.keyEvent(66) // KEYCODE_ENTER
                }
                return true
            }
            0x2e -> { // Delete
                if (!deleteFromFocusedField(backward = false)) {
                    RootInputManager.keyEvent(112) // KEYCODE_FORWARD_DEL
                }
                return true
            }
            0x25 -> { // Arrow Left
                if (!moveFocusedCursor(-1)) {
                    RootInputManager.keyEvent(21) // KEYCODE_DPAD_LEFT
                }
                return true
            }
            0x27 -> { // Arrow Right
                if (!moveFocusedCursor(1)) {
                    RootInputManager.keyEvent(22) // KEYCODE_DPAD_RIGHT
                }
                return true
            }
            0x26 -> { // Arrow Up
                RootInputManager.keyEvent(19) // KEYCODE_DPAD_UP
                return true
            }
            0x28 -> { // Arrow Down
                RootInputManager.keyEvent(20) // KEYCODE_DPAD_DOWN
                return true
            }
            0x24 -> { // Home
                if (!moveFocusedCursor(toEnd = false)) {
                    RootInputManager.keyEvent(122) // KEYCODE_MOVE_HOME
                }
                return true
            }
            0x23 -> { // End
                if (!moveFocusedCursor(toEnd = true)) {
                    RootInputManager.keyEvent(123) // KEYCODE_MOVE_END
                }
                return true
            }
            0x1b -> { // Escape
                RootInputManager.keyEvent(111) // KEYCODE_ESCAPE
                return true
            }
            0x09 -> { // Tab
                RootInputManager.keyEvent(61) // KEYCODE_TAB
                return true
            }
        }

        // 3. Caracteres imprimibles
        printableVirtualKey(virtualKey)?.let { plainText ->
            val text = if (virtualKey in 0x41..0x5a && (heldVirtualKeys.contains(0x10) xor capsLock)) {
                plainText.uppercase()
            } else if (heldVirtualKeys.contains(0x10)) {
                shiftedText(virtualKey) ?: plainText
            } else {
                plainText
            }
            if (injectText(text)) return true
            RootInputManager.text(text)
            return true
        }

        // 4. Mapeo genérico a código Android
        val androidKeyCode = windowsVirtualKeyToAndroid(virtualKey)
        if (androidKeyCode != null) {
            RootInputManager.keyEvent(androidKeyCode)
            return true
        }

        return false
    }

    private fun printableVirtualKey(virtualKey: Int): String? = when (virtualKey) {
        in 0x30..0x39 -> ((virtualKey - 0x30) + '0'.code).toChar().toString()
        in 0x41..0x5a -> ((virtualKey - 0x41) + 'a'.code).toChar().toString()
        0x20 -> " "
        0xba -> ";"
        0xbb -> "="
        0xbc -> ","
        0xbd -> "-"
        0xbe -> "."
        0xbf -> "/"
        0xc0 -> "`"
        0xdb -> "["
        0xdc -> "\\"
        0xdd -> "]"
        0xde -> "'"
        else -> null
    }

    private fun shiftedText(virtualKey: Int): String? = when (virtualKey) {
        0x30 -> ")"
        0x31 -> "!"
        0x32 -> "@"
        0x33 -> "#"
        0x34 -> "$"
        0x35 -> "%"
        0x36 -> "^"
        0x37 -> "&"
        0x38 -> "*"
        0x39 -> "("
        0xba -> ":"
        0xbb -> "+"
        0xbc -> "<"
        0xbd -> "_"
        0xbe -> ">"
        0xbf -> "?"
        0xc0 -> "~"
        0xdb -> "{"
        0xdc -> "|"
        0xdd -> "}"
        0xde -> "\""
        else -> null
    }

    private fun deleteFromFocusedField(backward: Boolean): Boolean {
        val rootNode = rootInActiveWindow ?: return false
        val focusedNode = rootNode.findFocus(AccessibilityNodeInfo.FOCUS_INPUT)
            ?: run {
                rootNode.recycle()
                return false
            }
        val text = focusedNode.text?.toString().orEmpty()
        val selectionStart = focusedNode.textSelectionStart.coerceIn(0, text.length)
        val selectionEnd = focusedNode.textSelectionEnd.coerceIn(0, text.length)
        val start = minOf(selectionStart, selectionEnd)
        val end = maxOf(selectionStart, selectionEnd)
        val removalStart = if (start != end) start else if (backward) (start - 1).coerceAtLeast(0) else start
        val removalEnd = if (start != end) end else if (backward) start else (end + 1).coerceAtMost(text.length)
        if (removalStart == removalEnd) {
            focusedNode.recycle()
            rootNode.recycle()
            return true
        }
        val arguments = Bundle().apply {
            putCharSequence(
                AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE,
                text.removeRange(removalStart, removalEnd)
            )
        }
        val success = focusedNode.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, arguments)
        focusedNode.recycle()
        rootNode.recycle()
        return success
    }

    private fun moveFocusedCursor(delta: Int = 0, toEnd: Boolean? = null): Boolean {
        val rootNode = rootInActiveWindow ?: return false
        val focusedNode = rootNode.findFocus(AccessibilityNodeInfo.FOCUS_INPUT)
            ?: run {
                rootNode.recycle()
                return false
            }
        val length = focusedNode.text?.length ?: 0
        val current = focusedNode.textSelectionEnd.coerceIn(0, length)
        val target = when (toEnd) {
            true -> length
            false -> 0
            null -> (current + delta).coerceIn(0, length)
        }
        val arguments = Bundle().apply {
            putInt(AccessibilityNodeInfo.ACTION_ARGUMENT_SELECTION_START_INT, target)
            putInt(AccessibilityNodeInfo.ACTION_ARGUMENT_SELECTION_END_INT, target)
        }
        val success = focusedNode.performAction(AccessibilityNodeInfo.ACTION_SET_SELECTION, arguments)
        focusedNode.recycle()
        rootNode.recycle()
        return success
    }

    /**
     * Ejecuta una acción global de Android (Atrás, Inicio, Tareas Recientes, Notificaciones)
     */
    fun triggerGlobalAction(action: Int): Boolean {
        return performGlobalAction(action)
    }
}
