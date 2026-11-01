package com.inputdirector.mobile

import android.app.Presentation
import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.ImageReader
import android.os.Bundle
import android.view.Display
import android.view.Gravity
import android.widget.LinearLayout
import android.widget.TextView

/**
 * Gestor de Pantallas Virtuales y Presentaciones en Android.
 *
 * NOTA TÉCNICA Y LIMITACIONES DEL SANDBOX DE ANDROID:
 * 1. `DisplayManager.createVirtualDisplay()`: Permite a una aplicación crear un display virtual
 *    privado con un Surface o ImageReader de respaldo.
 * 2. `Presentation`: Permite a la aplicación anfitriona proyectar una jerarquía de vistas propia
 *    en dicho display virtual o en un display externo (HDMI / Chromecast).
 * 3. En Android estándar (sin root ni permisos privileged de sistema como CAPTURE_VIDEO_OUTPUT),
 *    las aplicaciones externas del sistema NO se renderizan automáticamente dentro de un VirtualDisplay
 *    privado de terceros, a menos que el usuario active el "Modo Escritorio" en Opciones de Desarrollador
 *    o mediante comando ADB:
 *    `adb shell settings put global force_desktop_mode_on_external_displays 1`
 * 4. Por tanto, la experiencia óptima y real en Android consiste en:
 *    a) Registrar la pantalla del dispositivo Android en la cuadrícula de Input Director.
 *    b) Superponer el cursor visual y permitir el control táctil sobre cualquier app externa
 *       vía AccessibilityService (`dispatchGesture`).
 *    c) Proporcionar un lienzo de pantalla de presentación interactivo.
 */
class VirtualDisplayHelper(private val context: Context) {

    private val displayManager = context.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager
    private var virtualDisplay: VirtualDisplay? = null
    private var imageReader: ImageReader? = null
    private var activePresentation: SecondaryScreenPresentation? = null

    val isVirtualDisplayActive: Boolean
        get() = virtualDisplay != null

    /**
     * Crea un VirtualDisplay privado respaldado por un ImageReader
     */
    fun createPrivateVirtualDisplay(
        name: String = "InputDirectorVirtualDisplay",
        width: Int = 1280,
        height: Int = 720,
        dpi: Int = 240
    ): Map<String, Any> {
        releaseVirtualDisplay()

        try {
            imageReader = ImageReader.newInstance(width, height, PixelFormat.RGBA_8888, 2)
            virtualDisplay = displayManager.createVirtualDisplay(
                name,
                width,
                height,
                dpi,
                imageReader?.surface,
                DisplayManager.VIRTUAL_DISPLAY_FLAG_PRESENTATION
            )

            val display = virtualDisplay?.display
            return mapOf(
                "success" to (display != null),
                "displayId" to (display?.displayId ?: -1),
                "name" to (display?.name ?: name),
                "width" to width,
                "height" to height,
                "dpi" to dpi,
                "isPresentation" to true,
                "note" to "VirtualDisplay creado con bandera FLAG_PRESENTATION."
            )
        } catch (e: Exception) {
            return mapOf(
                "success" to false,
                "error" to (e.message ?: "Error desconocido al crear VirtualDisplay")
            )
        }
    }

    /**
     * Proyecta una interfaz de presentación en un display secundario (físico o virtual)
     */
    fun showPresentationOnDisplay(displayId: Int, titleText: String): Boolean {
        val display = displayManager.getDisplay(displayId) ?: return false
        try {
            activePresentation?.dismiss()
            activePresentation = SecondaryScreenPresentation(context, display, titleText)
            activePresentation?.show()
            return true
        } catch (e: Exception) {
            return false
        }
    }

    fun dismissPresentation() {
        activePresentation?.dismiss()
        activePresentation = null
    }

    fun releaseVirtualDisplay() {
        dismissPresentation()
        virtualDisplay?.release()
        virtualDisplay = null
        imageReader?.close()
        imageReader = null
    }
}

/**
 * Presentación que renderiza una interfaz interactiva en pantallas secundarias
 */
class SecondaryScreenPresentation(
    context: Context,
    display: Display,
    private val title: String
) : Presentation(context, display) {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val layout = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.parseColor("#0D1117"))
            gravity = Gravity.CENTER
            setPadding(32, 32, 32, 32)
        }

        val header = TextView(context).apply {
            text = "Input Director · Pantalla Secundaria"
            setTextColor(Color.parseColor("#58A6FF"))
            textSize = 20f
            gravity = Gravity.CENTER
        }
        layout.addView(header)

        val subtext = TextView(context).apply {
            text = title
            setTextColor(Color.parseColor("#8B949E"))
            textSize = 14f
            gravity = Gravity.CENTER
            setPadding(0, 16, 0, 0)
        }
        layout.addView(subtext)

        setContentView(layout)
    }
}
