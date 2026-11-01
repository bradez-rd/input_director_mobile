# Input Director Mobile — UDP nativo

Aplicación Flutter que se comunica directamente con el protocolo UDP binario
de Input Director en el puerto `31234`. No incluye puente HTTP/WebSocket,
Node.js, PowerShell ni `IDCmd`.

## Capacidades

- Movimiento relativo de ratón, clics y rueda con sensibilidad regulable.
- Teclado virtual, texto Unicode y atajos de teclado de Windows.
- Conexión directa por IP/hostname y nombre de cliente autorizado (`TABLET-ID`).
- **Apartado de Configuraciones (`ConfigTab`)**: Ajuste en caliente de IP/host, puerto 31234, nombre autorizado, sensibilidad de cursor y scroll, inversión de desplazamiento, frecuencia de heartbeat UDP y reconexión automática.
- **Apartado de Logs (`LogsTab`)**: Monitor de telemetría de paquetes (enviados/recibidos), filtrado en tiempo real por nivel (Info, Éxito, Advertencia, Error) y búsqueda de texto, copiado con un toque al portapapeles y limpieza de sesión.
- **Documentación de APIs y Contratos**: Consulta el análisis completo de ingeniería inversa en [`docs/INPUT_DIRECTOR_API_CONTRACTS.md`](file:///c:/Users/Administrator/Desktop/proyectos/input_director_mobile/docs/INPUT_DIRECTOR_API_CONTRACTS.md).

## Configuración y Conexión

1. En Input Director (PC Director), autoriza el cliente en la pestaña **Client Systems** -> **Add** con el nombre configurado en la app (por defecto, `TABLET-ID`).
2. En la pestaña **Security** del PC Director, selecciona *Allow any computer to take control* o agrega la IP de la tableta/móvil.
3. Permite tráfico UDP entrante y saliente por el puerto `31234` en el Firewall de Windows para `InputDirector.exe`.
4. En la pestaña **Config** de la app móvil, indica la IP del PC Director y pulsa **Conectar por UDP**.

## Verificación

```powershell
flutter analyze
flutter test
flutter build apk --debug
```
