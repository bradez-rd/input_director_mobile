# Input Director Mobile

Cliente Android no oficial para controlar equipos con Input Director mediante su protocolo UDP en una red local. Incluye panel táctil, teclado, descubrimiento de equipos y un modo receptor para controlar la tablet desde un Director.

## Requisitos

- Flutter 3.47 o posterior y Dart 3.13 o posterior.
- Android SDK y Java 17 para compilar la APK.
- Input Director instalado en el equipo Windows. La app y el equipo deben compartir una red local de confianza.
- Permisos de superposición y accesibilidad en Android para el control de la tablet. Root es opcional; se utiliza solo cuando está disponible.

El modo receptor está apagado inicialmente. Para recibir entrada, vincula primero el equipo Windows desde **Sistemas**, verifica su dirección y activa **Modo receptor** en **Ajustes y protocolo**. Los equipos no vinculados no pueden iniciar una sesión de control. Usa la lista de equipos autorizados de Input Director; no habilites el acceso desde cualquier equipo.

## Desarrollo

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

`test/local_handshake_test.dart` se omite sin `--dart-define=INPUT_DIRECTOR_TEST_HOST=<host>` porque contacta un equipo real de la red local. `test/live_mouse_probe.dart` envía movimientos reales y debe ejecutarse solo manualmente. La compilación de Android requiere el wrapper incluido en `android/gradle/wrapper`.

## Configuración

1. Autoriza el nombre del cliente en Input Director, en **Client Systems**.
2. Configura el firewall del equipo Windows para permitir el puerto UDP que uses con Input Director.
3. En la app, añade la dirección del equipo en **Sistemas** y conecta. El estado conectado aparece después de recibir una respuesta del equipo.
4. Para controlar Android desde Windows, activa los permisos de accesibilidad y superposición en Android y después habilita el modo receptor.

El protocolo implementado aquí transmite paquetes sin cifrar y la vinculación por dirección/GUID no constituye autenticación criptográfica. Utilízalo únicamente en una red local de confianza. Véanse los [contratos del protocolo](docs/INPUT_DIRECTOR_API_CONTRACTS.md) y las [notas de procedencia y uso personal](docs/PROVENANCE_AND_USE.md).
