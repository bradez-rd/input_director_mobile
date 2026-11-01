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
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

class VirtualOverlayService : Service() {

    companion object {
        const val CHANNEL_ID = "virtual_mouse_overlay_channel"
        const val NOTIFICATION_ID = 2001

        var instance: VirtualOverlayService? = null
            private set

        val isRunning: Boolean
            get() = instance != null

        fun updatePosition(dx: Float, dy: Float, sensitivity: Float = 1.0f) {
            instance?.movePointer(dx * sensitivity, dy * sensitivity)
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
    }

    private lateinit var windowManager: WindowManager
    private var cursorView: VirtualCursorView? = null
    private var floatingPillView: LinearLayout? = null

    private var pointerX = 300f
    private var pointerY = 500f
    private var screenWidth = 1080
    private var screenHeight = 2400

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
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager

        val displayMetrics = resources.displayMetrics
        screenWidth = displayMetrics.widthPixels
        screenHeight = displayMetrics.heightPixels
        pointerX = (screenWidth / 2).toFloat()
        pointerY = (screenHeight / 2).toFloat()

        createNotificationChannel()
        startForeground(NOTIFICATION_ID, buildForegroundNotification())

        setupVirtualCursor()
        setupFloatingControlPill()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Control Flotante y Mouse Virtual",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Mantiene activo el cursor y panel de control flotante sobre aplicaciones externas."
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
            .setContentTitle("Input Director: Mouse Virtual Activo")
            .setContentText("Superposición y cursor interactivo en pantalla")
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

    private fun setupFloatingControlPill() {
        floatingPillView = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setBackgroundColor(Color.parseColor("#E6121722"))
            setPadding(16, 10, 16, 10)
            gravity = Gravity.CENTER_VERTICAL
            elevation = 12f
        }

        val title = TextView(this).apply {
            text = "ID Mouse"
            setTextColor(Color.parseColor("#58A6FF"))
            textSize = 12f
            setPadding(0, 0, 14, 0)
        }
        floatingPillView?.addView(title)

        // Botón Clic Izquierdo Flotante
        val leftClickBtn = Button(this).apply {
            text = "Clic"
            textSize = 11f
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.parseColor("#21262D"))
            setOnClickListener { triggerClick(false) }
        }
        floatingPillView?.addView(leftClickBtn)

        // Botón Clic Derecho
        val rightClickBtn = Button(this).apply {
            text = "Menú"
            textSize = 11f
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.parseColor("#21262D"))
            setOnClickListener { triggerClick(true) }
        }
        floatingPillView?.addView(rightClickBtn)

        // Botón Centrar
        val centerBtn = Button(this).apply {
            text = "Centrar"
            textSize = 11f
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.parseColor("#21262D"))
            setOnClickListener {
                setPointer((screenWidth / 2).toFloat(), (screenHeight / 2).toFloat())
            }
        }
        floatingPillView?.addView(centerBtn)

        // Botón Cerrar
        val closeBtn = Button(this).apply {
            text = "✕"
            textSize = 12f
            setTextColor(Color.parseColor("#F85149"))
            setBackgroundColor(Color.parseColor("#21262D"))
            setOnClickListener { stopSelf() }
        }
        floatingPillView?.addView(closeBtn)

        val pillParams = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else
                @Suppress("DEPRECATION")
                WindowManager.LayoutParams.TYPE_PHONE,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = 80
            y = 120
        }

        // Permitir arrastrar el panel flotante
        floatingPillView?.setOnTouchListener(object : View.OnTouchListener {
            private var initialX = 0
            private var initialY = 0
            private var initialTouchX = 0f
            private var initialTouchY = 0f

            override fun onTouch(v: View?, event: MotionEvent?): Boolean {
                when (event?.action) {
                    MotionEvent.ACTION_DOWN -> {
                        initialX = pillParams.x
                        initialY = pillParams.y
                        initialTouchX = event.rawX
                        initialTouchY = event.rawY
                        return false // Permitir que los botones internos reciban clics
                    }
                    MotionEvent.ACTION_MOVE -> {
                        val dx = (event.rawX - initialTouchX).toInt()
                        val dy = (event.rawY - initialTouchY).toInt()
                        if (Math.abs(dx) > 6 || Math.abs(dy) > 6) {
                            pillParams.x = initialX + dx
                            pillParams.y = initialY + dy
                            try {
                                windowManager.updateViewLayout(floatingPillView, pillParams)
                            } catch (_: Exception) {}
                            return true
                        }
                    }
                }
                return false
            }
        })

        try {
            windowManager.addView(floatingPillView, pillParams)
        } catch (_: Exception) {}
    }

    fun movePointer(dx: Float, dy: Float) {
        pointerX = (pointerX + dx).coerceIn(0f, screenWidth.toFloat())
        pointerY = (pointerY + dy).coerceIn(0f, screenHeight.toFloat())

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

    fun setPointer(x: Float, y: Float) {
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
        val service = AndroidInputAccessibilityService.instance
        if (service != null) {
            if (isRightClick) {
                service.longPressAt(pointerX, pointerY)
            } else {
                service.clickAt(pointerX, pointerY)
            }
            cursorView?.animateClick()
        }
    }

    fun triggerDoubleClick() {
        val service = AndroidInputAccessibilityService.instance
        if (service != null) {
            service.doubleClickAt(pointerX, pointerY)
            cursorView?.animateClick()
        }
    }

    fun triggerScroll(deltaX: Float, deltaY: Float) {
        val service = AndroidInputAccessibilityService.instance
        service?.scroll(pointerX, pointerY, deltaX, deltaY)
    }

    override fun onDestroy() {
        try {
            if (cursorView != null && cursorView?.isAttachedToWindow == true) {
                windowManager.removeView(cursorView)
            }
            if (floatingPillView != null && floatingPillView?.isAttachedToWindow == true) {
                windowManager.removeView(floatingPillView)
            }
        } catch (_: Exception) {}

        cursorView = null
        floatingPillView = null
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
