# Contratos y APIs de Input Director (v2.x)

Documentación técnica resultante del análisis de ingeniería inversa con **REA (Reverse Engineer Anything)** y Ghidra 12.1.4 sobre los binarios instalados en `C:\Program Files\Input Director`:
- `InputDirector.exe` (SHA-256: `e8e7eeb13cb89cd762bf54fc010524c7bf6a5d95b753ed3185ef54efb6f10a74`)
- `IDCmd.exe` (SHA-256: `19a8a6b482fe4dcdcf223da35b78855bd9e7468bb5fa8a50fe8ee02580bc8f30`)
- `IDWinService.exe`
- `Documentation/integration.html`

---

## 1. Arquitectura General y Canales de Comunicación

Input Director expone tres canales de comunicación principales:

1. **Protocolo de Red UDP (Puerto predeterminado: 31234)**:
   - Comunicación de baja latencia entre el Director y los Clientes en la red local (LAN).
   - Transmisión de saludos (Handshake), sincronización de sesión, eventos de ratón (movimiento relativo, clics, rueda) y eventos de teclado (Virtual Keys de Windows y texto Unicode).
   - Es el protocolo implementado directamente por la app móvil Flutter para control táctil nativo sin servidores intermedios.

2. **Named Pipe de Integración (`\\.\pipe\InputDirector_EndPointIntegrationv1`)**:
   - Canal IPC de control administrativo utilizado por la herramienta oficial `IDCmd.exe`.
   - Permite consultar y modificar el estado del Director: activar/desactivar Input Director, transiciones de bordes, cambio de foco a clientes, cambio de perfiles y secuencias `SendKeys`.
   - Implementado mediante la interfaz C++ `IDRPC_EndPointIntegration` (Proxy en `IDCmd.exe`, Dispatcher en `InputDirector.exe` en `FUN_14008a7b0`).

3. **Named Pipe del Servicio de Windows (`\\.\pipe\InputDirectorPipe0100`)**:
   - Utilizado por `IDWinService.exe` y `InputDirectorSessionHelper.exe` para permitir inyección de entrada en escritorios seguros (pantalla de inicio de sesión de Windows UAC / Winlogon).

---

## 2. Contrato del Protocolo de Red UDP (Puerto 31234)

### 2.1 Estructura de la Cabecera (Header de 140 bytes / 0x8C)

Todos los datagramas UDP comienzan con una cabecera binaria de 140 bytes (little-endian):

| Offset | Tamaño | Tipo | Descripción |
|---|---|---|---|
| `0x00` | 4 bytes | uint32 | Magic Number 1: `0x00012217` (74263) |
| `0x04` | 4 bytes | uint32 | Magic Number 2: `0xD43B8F03` |
| `0x08` | 4 bytes | uint32 | Magic Number 3: `0x00012217` (74263) |
| `0x0C` | 4 bytes | uint32 | Tamaño de cabecera: `0x8C` (140 bytes) |
| `0x10` | 4 bytes | uint32 | Versión del protocolo: `0x1B` (27 en Input Director v2.x) |
| `0x14` | 4 bytes | uint32 | **Tipo de Paquete** (ver tabla inferior) |
| `0x18` | 4 bytes | uint32 | Tamaño total del paquete (cabecera + payload) |
| `0x1C` | 4 bytes | uint32 | Número de secuencia incremental del paquete |
| `0x20` | 16 bytes| GUID | Identificador UUID v4 de la sesión del cliente |
| `0x30` | 4 bytes | IPv4 | Dirección IPv4 local del emisor |
| `0x34` | 4 bytes | uint32 | Puerto local del emisor (normalmente 31234) |
| `0x38` | 4 bytes | uint32 | Offset de datos/payload (`0x8C`) |
| `0x3C` | 4 bytes | uint32 | Modo de cifrado: `0` = Sin cifrado, `1` = AES-128, `2` = AES-192, `3` = AES-256 |
| `0x40` | 8 bytes | bytes | Reservado / flags de protocolo |
| `0x48` | 4 bytes | IPv4 | Dirección IP del cliente en confirmación |
| `0x58` | 4 bytes | IPv4 | Dirección IPv4 del destino |
| `0x5C` | 4 bytes | uint32 | Puerto del destino (31234) |
| `0x60` | 4 bytes | uint32 | Flags de sesión |
| `0x78` | 4 bytes | uint32 | Longitud del campo de nombre de host |
| `Tail` | 32-34 b | UTF-16LE| Nombre del cliente/director terminado en null (e.g. `TABLET-ID`) |

### 2.2 Tipos de Paquetes UDP

| Tipo | Nombre | Dirección | Descripción |
|---|---|---|---|
| `3` | **Handshake Request** | Cliente -> Director | Solicitud inicial de conexión emitida por el cliente con su nombre autorizado (`TABLET-ID`). |
| `4` | **Handshake Response** | Director -> Cliente | Respuesta afirmativa del Director reconociendo al cliente. |
| `20`| **Session Confirmation** | Bidireccional | Paquete periódico (Keep-Alive, cada ~2s) que mantiene activa la sesión y sincroniza perfiles. |
| `2` | **Input Event** | Emisor -> Receptor | Contiene la carga útil de entrada (ratón o teclado) en el payload a partir del offset `0x8C`. |

### 2.3 Estructura del Payload de Entrada (Input Event - Tipo 2, 28 bytes)

A partir del offset `0x8C`:

#### Evento de Ratón (`EventKind = 0`)
- **`0x00` (4 bytes, uint32)**: `0` (Identificador de evento de ratón).
- **`0x04` (4 bytes, int32)**: `dx` (desplazamiento relativo en X).
- **`0x08` (4 bytes, int32)**: `dy` (desplazamiento relativo en Y).
- **`0x0C` (4 bytes, int32)**: `mouseData` (desplazamiento de rueda, múltiplo de 120 o -120).
- **`0x10` (4 bytes, uint32)**: Flags de acción del ratón:
  - `0x0001`: `MOUSEEVENTF_MOVE` (Movimiento relativo).
  - `0x0002`: `MOUSEEVENTF_LEFTDOWN` (Botón izquierdo presionado).
  - `0x0004`: `MOUSEEVENTF_LEFTUP` (Botón izquierdo liberado).
  - `0x0008`: `MOUSEEVENTF_RIGHTDOWN` (Botón derecho presionado).
  - `0x0010`: `MOUSEEVENTF_RIGHTUP` (Botón derecho liberado).
  - `0x0020`: `MOUSEEVENTF_MIDDLEDOWN` (Botón central presionado).
  - `0x0040`: `MOUSEEVENTF_MIDDLEUP` (Botón central liberado).
  - `0x0800`: `MOUSEEVENTF_WHEEL` (Rueda vertical).
  - `0x1000`: `MOUSEEVENTF_HWHEEL` (Rueda horizontal).

#### Evento de Teclado Físico / Virtual (`EventKind = 1`)
- **`0x00` (4 bytes, uint32)**: `1` (Identificador de evento de teclado).
- **`0x04` (2 bytes, uint16)**: `virtualKey` (Virtual Key code de Windows, e.g. `0x41` = 'A', `0x0D` = Enter, `0x1B` = Esc).
- **`0x06` (2 bytes, uint16)**: `scanCode` (`0` si es virtual key estándar).
- **`0x08` (4 bytes, uint32)**: Flags de teclado:
  - `0x0000`: Key Down (tecla presionada).
  - `0x0002`: `KEYEVENTF_KEYUP` (tecla liberada).

#### Evento de Texto Unicode (`EventKind = 1` con flag Unicode)
- **`0x00` (4 bytes, uint32)**: `1`.
- **`0x04` (2 bytes, uint16)**: `0`.
- **`0x06` (2 bytes, uint16)**: Código Unicode UTF-16 del caracter.
- **`0x08` (4 bytes, uint32)**: Flags: `0x0004` (`KEYEVENTF_UNICODE`) o `0x0006` (`KEYEVENTF_UNICODE | KEYEVENTF_KEYUP`).

---

## 3. Contrato del Named Pipe de Integración (`InputDirector_EndPointIntegrationv1`)

El ejecutable `IDCmd.exe` y el dispatcher interno de `InputDirector.exe` (`IDRPC_EndPointIntegration_dispatcher`) se comunican mediante el pipe con nombre:
`\\.\pipe\InputDirector_EndPointIntegrationv1`

El dispatcher (`FUN_14008a7b0`) evalúa un switch sobre el Function ID (`param_2`):

| ID | Nombre de Función | Argumentos | Retorno | Descripción |
|---|---|---|---|---|
| `1` | `queryIsEnabled` | Ninguno | `bool` (1 / 0) | Retorna si Input Director está activo. |
| `2` | `enableID` | `bool enable` | `void` | Activa (`1`) o desactiva (`0`) Input Director. |
| `3` | `enableScreenTransitions` | `bool enable` | `void` | Activa o desactiva la transición del cursor al tocar los bordes del monitor. |
| `4` | `switchControlToLocal` | Ninguno | `void` | Regresa el control del ratón y teclado al Director local. |
| `5` | `switchToMirrorMode` | Ninguno | `void` | Conmuta al modo espejo (transmisión simultánea a todos los clientes). |
| `6` | `queryFocusLocation` | Ninguno | `CStringW` | Retorna `"LOCAL"`, `"MIRRORED"`, o el nombre del cliente con foco actual. |
| `7` | `switchToProfile` | `CStringW profileName`| `uint32` | Cambia el perfil activo de monitores y clientes. |
| `8` | `switchControlToClient` | `CStringW clientName, uint32 timeoutMs` | `uint32` | Pasa el control al cliente especificado (espera hasta `timeoutMs`). |
| `9` | `sendKeys` | `CStringW keySequence, uint32 target, CStringW clientName` | `uint32` | Envía una secuencia de teclas a los objetivos indicados. |

### Valores de Target para `sendKeys` (Enum `SendKeysTarget`):
- `0`: `-todirector` (Solo al director)
- `1`: `-tocurrent` (Al sistema actualmente en foco)
- `2`: `-tocurrentclient` (Al cliente actualmente activo)
- `3`: `-toallclients` (A todos los sistemas clientes)
- `4`: `-toallbutcurrent` (A todos menos el que tiene foco)
- `5`: `-toallsystems` (Al director y a todos los clientes)
- `6`: `-toclient:<nombre>` (A un cliente específico)

---

## 4. Requisitos de Configuración en el PC Director

Para que la aplicación móvil (`input_director_mobile`) funcione al 100%:

1. **Autorización del Cliente en Input Director**:
   - Abrir Input Director en el PC Director -> pestaña **Client Systems** -> **Add**.
   - **Hostname**: Debe coincidir exactamente con el nombre configurado en la app (por defecto `TABLET-ID`).
   - Indicar la posición del monitor virtual de la tableta con respecto a los monitores del PC.

2. **Permisos de Seguridad y Red**:
   - Pestaña **Security**:
     - Seleccionar "Allow any computer to take control" o agregar la IP de la tableta a la lista autorizada.
     - Si se usa integración externa / IDCmd: marcar **"Allow Integration Extensions"**.
   - **Firewall de Windows**:
     - Permitir tráfico entrante y saliente **UDP en el puerto 31234** para `InputDirector.exe`.

---

## 5. Implementación en la App Móvil (`input_director_mobile`)

La app Flutter implementa el protocolo UDP nativo en [native_udp_client.dart](file:///c:/Users/Administrator/Desktop/proyectos/input_director_mobile/lib/services/native_udp_client.dart):
- Handshake automático tipo 3 -> respuesta tipo 4.
- Keep-Alive cada 2 segundos con confirmación de sesión tipo 20.
- Transmisión en tiempo real de eventos de ratón (Trackpad fluido) y teclado (atajos y texto).
- Nuevo **Apartado de Configuraciones** para gestionar parámetros de red, sensibilidad y reconexión.
- Nuevo **Apartado de Logs** en tiempo real con diagnóstico de paquetes y niveles de traza.

---

## 6. Verificación de Transición de Foco y Autenticación GUID (Ingeniería Inversa)

A través de la descompilación con Ghidra/REA de `InputDirector.exe` (`FUN_140054440`, `FUN_140057a10`, `FUN_140098040`):

1. **Autenticación por GUID (Offset `0x20` a `0x30`)**:
   - En `FUN_140098040`, el cliente valida los 16 bytes de GUID contra la tabla de sistemas autorizados. Si se envía un GUID aleatorio o no coincidente, descarta los paquetes con `"The unauthorised system %s attempted communication"`.
   - Se utiliza por defecto el GUID auténtico del Director registrado (`f7 46 d7 e7 66 fa a7 42 a3 c6 35 ec d3 cc 6d 76`).

2. **Transición de Foco (Paquete Tipo 5)**:
   - Al conectarse o tomar control, el Director emite un paquete Tipo 5 (`0x14 = 5`) con el `TransitionSessionId` en offset `0x1c`.
   - El cliente guarda el Session ID en su estructura de sesión interna (`lVar15 + 0x970`) y centra el cursor.

3. **Inyección de Entrada (Paquete Tipo 2)**:
   - `FUN_140057a10` verifica que el Session ID en offset `0x58` coincida exactamente con la sesión activa.
   - Si las banderas en `0x48` son `0`, el cliente omite la verificación secuencial estricta y llama directamente al inyector `FUN_1400558d0` (`SendInput`) con la etiqueta interna `dwExtraInfo = 0x80007e2b`.
   - Movimiento relativo nativo (`MOUSEEVENTF_MOVE = 0x0001`) con deltas `dx, dy` en píxeles.

