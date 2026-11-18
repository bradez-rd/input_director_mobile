package com.inputdirector.mobile

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.os.Build
import android.os.IBinder
import android.view.Gravity
import android.view.View
import android.view.WindowManager

class VirtualOverlayService : Service() {

    interface EdgeTransitionListener {
        fun onEdgeTransition(edge: Int, positionFraction: Float)
    }

    companion object {
        const val CHANNEL_ID = "virtual_mouse_overlay_channel"
        const val NOTIFICATION_ID = 2001

        var instance: VirtualOverlayService? = null
            private set

        var edgeTransitionListener: EdgeTransitionListener? = null

        val isRunning: Boolean
            get() = instance != null

        private var pendingMoveX = 0f
        private var pendingMoveY = 0f

        fun updatePosition(dx: Float, dy: Float, sensitivity: Float = 1.0f) {
            val moveX = dx * sensitivity
            val moveY = dy * sensitivity
            val service = instance
            if (service == null) {
                pendingMoveX += moveX
                pendingMoveY += moveY
            } else {
                service.movePointer(moveX, moveY)
            }
        }

        fun setAbsolutePosition(x: Float, y: Float) {
            instance?.setPointer(x, y)
        }

        fun performClick(isRightClick: Boolean = false) {
            instance?.triggerClick(isRightClick)
        }

        fun performDoubleClick() {
            instance?.triggerDoubleClick()
        }

        fun performScroll(deltaX: Float, deltaY: Float) {
            instance?.triggerScroll(deltaX, deltaY)
        }

        fun showCursor() {
            instance?.ensureCursorVisible()
        }

        fun hideCursor() {
            val service = instance ?: return
            service.isCursorHiddenForTransition = true
            service.cursorView?.post {
                service.cursorView?.visibility = View.GONE
            }
        }
    }

    private lateinit var windowManager: WindowManager
    private var cursorView: VirtualCursorView? = null

    private var pointerX = 300f
    private var pointerY = 500f
    private var screenWidth = 1200
    private var screenHeight = 2000

    private var lastEdgeTransitionTime = 0L
    private var isCursorHiddenForTransition = false
    private var isLayoutUpdatePending = false

    private val cursorParams = WindowManager.LayoutParams(
        WindowManager.LayoutParams.WRAP_CONTENT,
        WindowManager.LayoutParams.WRAP_CONTENT,
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        else
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE,
        WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
        PixelFormat.TRANSLUCENT
    ).apply {
        gravity = Gravity.TOP or Gravity.START
        x = pointerX.toInt()
        y = pointerY.toInt()
        alpha = 0.79f // Mantener por debajo de 0.80 para Android 12 untrusted touch filter
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager

        updateScreenDimensions()
        pointerX = (screenWidth / 2).toFloat()
        pointerY = (screenHeight / 2).toFloat()

        createNotificationChannel()
        startForeground(NOTIFICATION_ID, buildForegroundNotification())

        setupVirtualCursor()
        if (pendingMoveX != 0f || pendingMoveY != 0f) {
            movePointer(pendingMoveX, pendingMoveY)
            pendingMoveX = 0f
            pendingMoveY = 0f
        }
    }

    private fun updateScreenDimensions() {
        val displayMetrics = resources.displayMetrics
        screenWidth = displayMetrics.widthPixels
        screenHeight = displayMetrics.heightPixels
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Control Flotante y Mouse Virtual",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Mantiene activo el cursor interactivo en pantalla."
            }
            val nm = getSystemService(NotificationManager::class.java)
            nm.createNotificationChannel(channel)
        }
    }

    private fun buildForegroundNotification(): Notification {
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
        val pendingIntent = PendingIntent.getActivity(
            this, 0, launchIntent,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        return builder
            .setContentTitle("Input Director: Mouse Virtual")
            .setContentText("Cursor interactivo activo")
            .setSmallIcon(android.R.drawable.ic_menu_compass)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .build()
    }

    private fun setupVirtualCursor() {
        cursorView = VirtualCursorView(this)
        cursorParams.x = pointerX.toInt()
        cursorParams.y = pointerY.toInt()
        try {
            windowManager.addView(cursorView, cursorParams)
        } catch (_: Exception) {}
    }

    fun ensureCursorVisible() {
        isCursorHiddenForTransition = false
        cursorView?.post {
            cursorView?.visibility = View.VISIBLE
        }
    }

    fun movePointer(dx: Float, dy: Float) {
        if (isCursorHiddenForTransition) {
            isCursorHiddenForTransition = false
            cursorView?.post {
                cursorView?.visibility = View.VISIBLE
            }
        }

        updateScreenDimensions()

        val targetX = pointerX + dx
        val targetY = pointerY + dy

        // Detección precisa de Transición por Bordes (Screen Edge Transitions)
        // Edge: 1 = Izquierda, 2 = Derecha, 4 = Arriba, 8 = Abajo
        if ((targetX <= 0f || pointerX <= 2f) && dx < 0f) {
            triggerEdgeTransition(1, (pointerY / screenHeight).coerceIn(0f, 1f))
            return
        } else if ((targetX >= screenWidth.toFloat() || pointerX >= screenWidth - 2f) && dx > 0f) {
            triggerEdgeTransition(2, (pointerY / screenHeight).coerceIn(0f, 1f))
            return
        } else if ((targetY <= 0f || pointerY <= 2f) && dy < 0f) {
            triggerEdgeTransition(4, (pointerX / screenWidth).coerceIn(0f, 1f))
            return
        } else if ((targetY >= screenHeight.toFloat() || pointerY >= screenHeight - 2f) && dy > 0f) {
            triggerEdgeTransition(8, (pointerX / screenWidth).coerceIn(0f, 1f))
            return
        }

        pointerX = targetX.coerceIn(0f, screenWidth.toFloat())
        pointerY = targetY.coerceIn(0f, screenHeight.toFloat())

        cursorParams.x = pointerX.toInt()
        cursorParams.y = pointerY.toInt()

        if (!isLayoutUpdatePending) {
            isLayoutUpdatePending = true
            cursorView?.post {
                isLayoutUpdatePending = false
                try {
                    if (cursorView?.isAttachedToWindow == true) {
                        if (cursorView?.visibility != View.VISIBLE) {
                            cursorView?.visibility = View.VISIBLE
                        }
                        windowManager.updateViewLayout(cursorView, cursorParams)
                    }
                } catch (_: Exception) {}
            }
        }
    }

    private fun triggerEdgeTransition(edge: Int, positionFraction: Float) {
        lastEdgeTransitionTime = System.currentTimeMillis()
        isCursorHiddenForTransition = true

        // Reubicar cursor en el centro para evitar que quede atrapado en el borde al reingresar
        pointerX = (screenWidth / 2).toFloat()
        pointerY = (screenHeight / 2).toFloat()
        cursorParams.x = pointerX.toInt()
        cursorParams.y = pointerY.toInt()

        cursorView?.post {
            cursorView?.visibility = View.GONE
        }

        // Emisión nativa inmediata por UDP en Kotlin hacia el Director (<= 1 ms)
        DirectUdpTransitionSender.sendEdgeTransition(edge, positionFraction)

        // Notificación al listener de Flutter si la Activity está en primer plano
        edgeTransitionListener?.onEdgeTransition(edge, positionFraction)
    }

    fun setPointer(x: Float, y: Float) {
        ensureCursorVisible()
        updateScreenDimensions()
        pointerX = x.coerceIn(0f, screenWidth.toFloat())
        pointerY = y.coerceIn(0f, screenHeight.toFloat())

        cursorParams.x = pointerX.toInt()
        cursorParams.y = pointerY.toInt()

        cursorView?.post {
            try {
                if (cursorView?.isAttachedToWindow == true) {
                    windowManager.updateViewLayout(cursorView, cursorParams)
                }
            } catch (_: Exception) {}
        }
    }

    fun triggerClick(isRightClick: Boolean) {
        cursorView?.animateClick()

        // 1. Inyección instantánea mediante Root Shell (prioritaria, <5ms)
        if (RootInputManager.isAvailable) {
            if (isRightClick) {
                RootInputManager.longPress(pointerX, pointerY)
            } else {
                RootInputManager.tap(pointerX, pointerY)
            }
            return
        }

        // 2. Respaldo por Accesibilidad si el dispositivo no tuviese root activo
        val service = AndroidInputAccessibilityService.instance
        if (isRightClick) {
            service?.longPressAt(pointerX, pointerY)
        } else {
            service?.clickAt(pointerX, pointerY)
        }
    }

    fun triggerDoubleClick() {
        cursorView?.animateClick()

        if (RootInputManager.isAvailable) {
            RootInputManager.doubleTap(pointerX, pointerY)
            return
        }

        AndroidInputAccessibilityService.instance?.doubleClickAt(pointerX, pointerY)
    }

    fun triggerScroll(deltaX: Float, deltaY: Float) {
        val endX = (pointerX + deltaX).coerceIn(0f, screenWidth.toFloat())
        val endY = (pointerY + deltaY).coerceIn(0f, screenHeight.toFloat())

        if (RootInputManager.isAvailable) {
            RootInputManager.swipe(pointerX, pointerY, endX, endY, 180)
            return
        }

        AndroidInputAccessibilityService.instance?.scroll(pointerX, pointerY, deltaX, deltaY)
    }

    override fun onDestroy() {
        try {
            cursorView?.visibility = View.GONE
            if (cursorView != null && cursorView?.isAttachedToWindow == true) {
                windowManager.removeView(cursorView)
            }
        } catch (_: Exception) {}

        cursorView = null
        instance = null
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}

/**
 * Vista ligera dibujada para el puntero de ratón virtual con flecha y sombra
 */
class VirtualCursorView(context: Context) : View(context) {

    private val arrowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.WHITE
        style = Paint.Style.FILL
    }

    private val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.BLACK
        style = Paint.Style.STROKE
        strokeWidth = 3f
        strokeJoin = Paint.Join.ROUND
    }

    private val pulsePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.parseColor("#8058A6FF")
        style = Paint.Style.FILL
    }

    private var isClicked = false
    private val arrowPath = Path()

    init {
        // Silueta clásica de cursor de ratón
        arrowPath.moveTo(0f, 0f)
        arrowPath.lineTo(0f, 42f)
        arrowPath.lineTo(11f, 32f)
        arrowPath.lineTo(19f, 48f)
        arrowPath.lineTo(26f, 44f)
        arrowPath.lineTo(18f, 29f)
        arrowPath.lineTo(30f, 29f)
        arrowPath.close()
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        setMeasuredDimension(56, 56)
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        if (isClicked) {
            canvas.drawCircle(8f, 8f, 18f, pulsePaint)
        }
        canvas.drawPath(arrowPath, borderPaint)
        canvas.drawPath(arrowPath, arrowPaint)
    }

    fun animateClick() {
        isClicked = true
        invalidate()
        postDelayed({
            isClicked = false
            invalidate()
        }, 140)
    }
}
