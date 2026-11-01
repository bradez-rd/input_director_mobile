# Input Director Mobile — UDP nativo

Aplicación Flutter que se comunica directamente con el protocolo UDP binario
de Input Director en el puerto `31234`. No incluye puente HTTP/WebSocket,
Node.js, PowerShell ni `IDCmd`.

## Capacidades

- Movimiento relativo de ratón, clics y rueda.
- Teclado virtual, texto Unicode y atajos de teclado.
- Conexión directa por IP/hostname y nombre de cliente autorizado.

## Configuración

1. En Input Director, autoriza el nombre configurado en la app (por defecto,
   `TABLET-ID`).
2. Permite tráfico UDP entrante y saliente por el puerto `31234` en el firewall
   del PC Director.
3. En la pestaña **Red UDP**, indica la IP del PC, el puerto y el nombre del
   cliente; conecta.

El protocolo nativo no expone operaciones administrativas de `IDCmd`, por lo
que la aplicación no intenta cambiar perfiles, foco o modo espejo.

## Verificación

```powershell
flutter analyze
flutter test
flutter build apk --debug
```
