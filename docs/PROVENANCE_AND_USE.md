# Procedencia y uso

Input Director Mobile es un proyecto personal no oficial. Requiere una instalación independiente de Input Director en Windows; no incluye sus ejecutables.

Los archivos de [ingeniería inversa](reverse_engineering/) (`decomp_*.c` y `ev48.json`) y [INPUT_DIRECTOR_API_CONTRACTS.md](INPUT_DIRECTOR_API_CONTRACTS.md) registran análisis del protocolo y de binarios de Input Director. Se conservan como documentación técnica del trabajo. La declaración de uso personal describe la intención del autor y no concede permisos de redistribución sobre material de terceros. Antes de distribuir o reutilizar esos archivos fuera de este contexto, corresponde aclarar los permisos con el titular de Input Director.

El repositorio no contiene una licencia de código abierto para el código propio. Input Director publica sus condiciones de uso en https://inputdirector.com/downloads.html. Este proyecto no está afiliado ni respaldado por su autor.

## Límites de seguridad conocidos

- El protocolo UDP implementado aquí no cifra ni autentica criptográficamente los paquetes.
- El modo receptor exige activación explícita y limita la entrada a direcciones de equipos vinculados, con un GUID observado durante la sesión. Una dirección IP y un GUID se pueden falsificar en una red hostil.
- No se debe exponer el puerto de control a Internet ni habilitar el acceso desde cualquier equipo en Input Director.
- Las exportaciones de configuración del repositorio muestran detalles de un entorno real y se deben revisar antes de cambiar la visibilidad del repositorio.
