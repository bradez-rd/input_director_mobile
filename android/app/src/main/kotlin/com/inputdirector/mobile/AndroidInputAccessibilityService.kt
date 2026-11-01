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
    }

    private val mainHandler = Handler(Looper.getMainLooper())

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
    fun clickAt(x: Float, y: Float, onComplete: ((Boolean) -> Unit)? = null) {
        val path = Path()
        path.moveTo(x, y)
        path.lineTo(x, y)

        val stroke = GestureDescription.StrokeDescription(path, 0, 50)
        val gesture = GestureDescription.Builder().addStroke(stroke).build()

        dispatchGesture(gesture, object : GestureResultCallback() {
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
    fun doubleClickAt(x: Float, y: Float, onComplete: ((Boolean) -> Unit)? = null) {
        clickAt(x, y) { firstSuccess ->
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
    fun longPressAt(x: Float, y: Float, onComplete: ((Boolean) -> Unit)? = null) {
        val path = Path()
        path.moveTo(x, y)
        path.lineTo(x, y)

        val stroke = GestureDescription.StrokeDescription(path, 0, 650)
        val gesture = GestureDescription.Builder().addStroke(stroke).build()

        dispatchGesture(gesture, object : GestureResultCallback() {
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
    fun scroll(startX: Float, startY: Float, deltaX: Float, deltaY: Float, onComplete: ((Boolean) -> Unit)? = null) {
        val path = Path()
        path.moveTo(startX, startY)
        val endX = (startX + deltaX).coerceAtLeast(10f)
        val endY = (startY + deltaY).coerceAtLeast(10f)
        path.lineTo(endX, endY)

        val stroke = GestureDescription.StrokeDescription(path, 0, 220)
        val gesture = GestureDescription.Builder().addStroke(stroke).build()

        dispatchGesture(gesture, object : GestureResultCallback() {
            override fun onCompleted(gestureDescription: GestureDescription?) {
                onComplete?.invoke(true)
            }

            override fun onCancelled(gestureDescription: GestureDescription?) {
                onComplete?.invoke(false)
            }
        }, mainHandler)
    }

    /**
     * Inyección de Arrastrar y Soltar (Drag and Drop)
     */
    fun drag(startX: Float, startY: Float, endX: Float, endY: Float, durationMs: Long = 400, onComplete: ((Boolean) -> Unit)? = null) {
        val path = Path()
        path.moveTo(startX, startY)
        path.lineTo(endX, endY)

        val stroke = GestureDescription.StrokeDescription(path, 0, durationMs)
        val gesture = GestureDescription.Builder().addStroke(stroke).build()

        dispatchGesture(gesture, object : GestureResultCallback() {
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
            arguments.putCharSequence(
                AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE,
                text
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
     * Ejecuta una acción global de Android (Atrás, Inicio, Tareas Recientes, Notificaciones)
     */
    fun triggerGlobalAction(action: Int): Boolean {
        return performGlobalAction(action)
    }
}
