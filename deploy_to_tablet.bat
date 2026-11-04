@echo off
setlocal

title Input Director Mobile - Compilar e Instalar en Tablet

set "PROJECT_DIR=%~dp0"
cd /d "%PROJECT_DIR%"

echo =====================================================================
echo    INPUT DIRECTOR MOBILE - COMPILACION E INSTALACION EN TABLET
echo =====================================================================
echo Dispositivo objetivo: Samsung Galaxy Tab A7 [SM-T505] - Android 12
echo Host SSH: admin [10.0.0.16:8022]
echo Carpeta del proyecto: %PROJECT_DIR%
echo =====================================================================
echo(

if "%1"=="--skip-build" goto check_apk
if "%1"=="-s" goto check_apk

echo [1/6] Compilando APK en modo Release...
call flutter build apk --release
if errorlevel 1 (
    echo(
    echo [ERROR] La compilacion con Flutter fallo.
    goto error
)
echo [OK] Compilacion completada con exito.
echo(

:check_apk
set "APK_PATH=%PROJECT_DIR%build\app\outputs\flutter-apk\app-release.apk"
if not exist "%APK_PATH%" (
    echo [ERROR] No se encontro el APK en: %APK_PATH%
    goto error
)

echo [2/6] Verificando conexion SSH con la tableta...
ssh -o ConnectTimeout=6 admin "echo [SSH_CONNECTED]" >nul 2>&1
if errorlevel 1 (
    echo(
    echo [ERROR] No se pudo conectar a la tableta.
    echo Si aparece Connection refused, abre Termux en la tableta y ejecuta: sshd
    goto error
)
echo [OK] Conexion SSH establecida con la tableta.
echo(

echo [3/6] Transfiriendo APK a la tableta via SCP...
ssh admin "mkdir -p ~/tmp_install"
if errorlevel 1 (
    echo [ERROR] No se pudo crear la carpeta temporal en la tableta.
    goto error
)

scp "%APK_PATH%" admin:~/tmp_install/app-release.apk
if errorlevel 1 (
    echo [ERROR] La transferencia SCP del APK fallo.
    goto error
)
echo [OK] Transferencia completada.
echo(

echo [4/6] Instalando actualizacion con root...
ssh admin "su -c 'mkdir -p /data/local/tmp/app_install_id && cp /data/data/com.termux/files/home/tmp_install/app-release.apk /data/local/tmp/app_install_id/app-release.apk && chmod 644 /data/local/tmp/app_install_id/app-release.apk && /system/bin/pm install -r /data/local/tmp/app_install_id/app-release.apk'"
if errorlevel 1 (
    echo(
    echo [ERROR] La instalacion con /system/bin/pm fallo.
    goto error
)
echo [OK] Instalacion completada exitosamente.
echo(

echo [4b/6] Restaurando el servicio de Accesibilidad para entrada remota...
ssh admin "su -c 'cmd -w settings put secure accessibility_enabled 0 && cmd -w settings put secure enabled_accessibility_services com.inputdirector.mobile/com.inputdirector.mobile.AndroidInputAccessibilityService && cmd -w settings put secure accessibility_enabled 1'"
if errorlevel 1 (
    echo [ERROR] No se pudo restaurar el servicio de Accesibilidad.
    goto error
)
echo [OK] Accesibilidad restaurada para clics, scroll y teclado.
echo(

echo [5/6] Verificando paquete instalado y limpiando temporales...
ssh admin "su -c '/system/bin/pm path com.inputdirector.mobile && dumpsys package com.inputdirector.mobile'" | findstr /R "package: versionCode versionName lastUpdateTime"
ssh admin "rm -rf ~/tmp_install && su -c 'rm -rf /data/local/tmp/app_install_id'"
echo [OK] Archivos temporales eliminados correctamente.
echo(

echo [6/6] Reiniciando Input Director Mobile en la tableta...
ssh admin "su -c 'am force-stop com.inputdirector.mobile && am start -n com.inputdirector.mobile/.MainActivity'"
echo(
echo =====================================================================
echo    PROCESO FINALIZADO CON EXITO
echo =====================================================================
goto end

:error
echo(
echo =====================================================================
echo    [FALLO] El proceso no se completo.
echo =====================================================================
exit /b 1

:end
exit /b 0
