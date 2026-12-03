package com.inputdirector.mobile

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.Build
import android.provider.Settings
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity(), VirtualOverlayService.EdgeTransitionListener {

    private val CHANNEL = "com.inputdirector.mobile/virtual_display"
    private var virtualDisplayHelper: VirtualDisplayHelper? = null
    private var methodChannel: MethodChannel? = null
    private var multicastLock: WifiManager.MulticastLock? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        acquireMulticastLock()
        virtualDisplayHelper = VirtualDisplayHelper(this)
        VirtualOverlayService.edgeTransitionListener = this

        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel = channel

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                // 1. Detección de Pantallas
                "getDisplayInfo" -> {
                    try {
                        val info = DisplayDetectionHelper.getDisplayInfo(this)
                        result.success(info)
                    } catch (e: Exception) {
                        result.error("DISPLAY_ERROR", e.message, null)
                    }
                }
                "getAllDisplays" -> {
                    try {
                        val displays = DisplayDetectionHelper.getAllDisplays(this)
                        result.success(displays)
                    } catch (e: Exception) {
                        result.error("DISPLAYS_ERROR", e.message, null)
                    }
                }

                // 2. Permisos
                "checkOverlayPermission" -> {
                    val canDraw = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        Settings.canDrawOverlays(this)
                    } else {
                        true
                    }
                    result.success(canDraw)
                }
                "requestOverlayPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        val intent = Intent(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:$packageName")
                        )
                        startActivity(intent)
                    }
                    result.success(true)
                }
                "checkAccessibilityPermission" -> {
                    result.success(isAccessibilityServiceEnabled())
                }
                "requestAccessibilityPermission" -> {
                    val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                    startActivity(intent)
                    result.success(true)
                }

                // 3. Control del Servicio de Superposición (Overlay)
                "startOverlayService" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    val intent = Intent(this, VirtualOverlayService::class.java)
                    ContextCompat.startForegroundService(this, intent)
                    result.success(true)
                }
                "stopOverlayService" -> {
                    VirtualOverlayService.hideCursor()
                    val intent = Intent(this, VirtualOverlayService::class.java)
                    stopService(intent)
                    result.success(true)
                }
                "hideCursor" -> {
                    VirtualOverlayService.hideCursor()
                    result.success(true)
                }
                "setDirectorEndpoint" -> {
                    val ip = call.argument<String>("ip") ?: ""
                    val port = call.argument<Int>("port") ?: 31234
                    val sysIndex = call.argument<Int>("systemIndex") ?: 0
                    if (ip.isNotEmpty()) {
                        DirectUdpTransitionSender.directorIp = ip
                        DirectUdpTransitionSender.directorPort = port
                        DirectUdpTransitionSender.clientSystemIndex = sysIndex
                    }
                    result.success(true)
                }
                "isOverlayRunning" -> {
                    result.success(VirtualOverlayService.isRunning)
                }
                "isAccessibilityRunning" -> {
                    result.success(AndroidInputAccessibilityService.isRunning)
                }
                "getReceiverMode" -> {
                    result.success(
                        getSharedPreferences("input_director_mobile", Context.MODE_PRIVATE)
                            .getBoolean("receiver_mode", false)
                    )
                }
                "setReceiverMode" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    getSharedPreferences("input_director_mobile", Context.MODE_PRIVATE)
                        .edit()
                        .putBoolean("receiver_mode", enabled)
                        .apply()
                    result.success(true)
                }

                // 4. Mouse Virtual sobre Aplicaciones Externas
                "updateMousePosition" -> {
                    val dx = (call.argument<Double>("dx") ?: 0.0).toFloat()
                    val dy = (call.argument<Double>("dy") ?: 0.0).toFloat()
                    val sensitivity = (call.argument<Double>("sensitivity") ?: 1.0).toFloat()
                    if (!VirtualOverlayService.isRunning &&
                        (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this))) {
                        ContextCompat.startForegroundService(
                            this,
                            Intent(this, VirtualOverlayService::class.java)
                        )
                    }
                    VirtualOverlayService.updatePosition(dx, dy, sensitivity)
                    result.success(true)
                }
                "setMousePosition" -> {
                    val x = (call.argument<Double>("x") ?: 0.0).toFloat()
                    val y = (call.argument<Double>("y") ?: 0.0).toFloat()
                    VirtualOverlayService.setAbsolutePosition(x, y)
                    result.success(true)
                }
                "mouseClick" -> {
                    val isRight = call.argument<Boolean>("isRightClick") ?: false
                    VirtualOverlayService.performClick(isRight)
                    result.success(true)
                }
                "mouseDoubleClick" -> {
                    VirtualOverlayService.performDoubleClick()
                    result.success(true)
                }
                "mouseScroll" -> {
                    val dx = (call.argument<Double>("dx") ?: 0.0).toFloat()
                    val dy = (call.argument<Double>("dy") ?: 0.0).toFloat()
                    VirtualOverlayService.performScroll(dx, dy)
                    result.success(true)
                }

                // 5. Inyección de Texto y Acciones Globales
                "injectText" -> {
                    val text = call.argument<String>("text") ?: ""
                    val accessibility = AndroidInputAccessibilityService.instance
                    val handled = accessibility?.injectText(text) ?: false
                    if (!handled) {
                        RootInputManager.text(text)
                    }
                    result.success(true)
                }
                "injectVirtualKey" -> {
                    val virtualKey = call.argument<Int>("virtualKey") ?: 0
                    val scanCode = call.argument<Int>("scanCode") ?: 0
                    val keyUp = call.argument<Boolean>("keyUp") ?: false
                    val accessibility = AndroidInputAccessibilityService.instance
                    val handled = accessibility?.injectVirtualKey(virtualKey, scanCode, keyUp) ?: false
                    if (!handled && !keyUp) {
                        val androidCode = AndroidInputAccessibilityService.windowsVirtualKeyToAndroid(virtualKey)
                        if (androidCode != null) {
                            RootInputManager.keyEvent(androidCode)
                        }
                    }
                    result.success(true)
                }
                "performGlobalAction" -> {
                    val actionName = call.argument<String>("action") ?: "back"
                    val accessibility = AndroidInputAccessibilityService.instance
                    if (accessibility != null) {
                        val actionCode = when (actionName) {
                            "back" -> AccessibilityService.GLOBAL_ACTION_BACK
                            "home" -> AccessibilityService.GLOBAL_ACTION_HOME
                            "recents" -> AccessibilityService.GLOBAL_ACTION_RECENTS
                            "notifications" -> AccessibilityService.GLOBAL_ACTION_NOTIFICATIONS
                            else -> AccessibilityService.GLOBAL_ACTION_BACK
                        }
                        val ok = accessibility.triggerGlobalAction(actionCode)
                        result.success(ok)
                    } else {
                        // Fallback por root
                        when (actionName) {
                            "back" -> RootInputManager.keyEvent(4)
                            "home" -> RootInputManager.keyEvent(3)
                            "recents" -> RootInputManager.keyEvent(187)
                            "notifications" -> RootInputManager.execute("cmd statusbar expand-notifications")
                        }
                        result.success(true)
                    }
                }

                // 6. VirtualDisplay y Presentación
                "createVirtualDisplay" -> {
                    val width = call.argument<Int>("width") ?: 1280
                    val height = call.argument<Int>("height") ?: 720
                    val dpi = call.argument<Int>("dpi") ?: 240
                    val name = call.argument<String>("name") ?: "IDVirtualScreen"
                    val res = virtualDisplayHelper?.createPrivateVirtualDisplay(name, width, height, dpi)
                    result.success(res)
                }
                "showPresentation" -> {
                    val displayId = call.argument<Int>("displayId") ?: 0
                    val title = call.argument<String>("title") ?: "Pantalla Secundaria"
                    val ok = virtualDisplayHelper?.showPresentationOnDisplay(displayId, title) ?: false
                    result.success(ok)
                }
                "dismissPresentation" -> {
                    virtualDisplayHelper?.dismissPresentation()
                    result.success(true)
                }
                "releaseVirtualDisplay" -> {
                    virtualDisplayHelper?.releaseVirtualDisplay()
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onEdgeTransition(edge: Int, positionFraction: Float) {
        runOnUiThread {
            methodChannel?.invokeMethod(
                "onEdgeTransition",
                mapOf("edge" to edge, "position" to positionFraction.toDouble())
            )
        }
    }

    private fun isAccessibilityServiceEnabled(): Boolean {
        val expectedServiceName = "$packageName/${AndroidInputAccessibilityService::class.java.canonicalName}"
        val enabledServices = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        ) ?: return false

        val colonSplitter = enabledServices.split(":")
        for (service in colonSplitter) {
            if (service.equals(expectedServiceName, ignoreCase = true) ||
                service.contains(AndroidInputAccessibilityService::class.java.simpleName)
            ) {
                return true
            }
        }
        return AndroidInputAccessibilityService.isRunning
    }

    private fun acquireMulticastLock() {
        try {
            val wifiManager = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
            multicastLock = wifiManager?.createMulticastLock("InputDirectorMulticastLock")?.apply {
                setReferenceCounted(true)
                acquire()
            }
        } catch (_: Exception) {}
    }

    override fun onDestroy() {
        try {
            if (multicastLock?.isHeld == true) {
                multicastLock?.release()
            }
        } catch (_: Exception) {}
        multicastLock = null
        VirtualOverlayService.edgeTransitionListener = null
        virtualDisplayHelper?.releaseVirtualDisplay()
        super.onDestroy()
    }
}
