# Integración SoundTeam + FreeShow

## Objetivo
SoundTeam conserva repertorio, tonos, acordes, setlists y permisos por organización/sede. FreeShow continúa siendo el motor de diapositivas y de salida a videobeam/monitores.

## Arquitectura
- SoundTeam (web/PWA) presenta el panel de proyección.
- Un cliente REST local envía comandos a FreeShow.
- FreeShow REST usa por defecto `http://127.0.0.1:5506`; WebSocket usa `5505`.
- La contraseña de la API, si se configura, se usa únicamente desde el dispositivo operador. Nunca se guarda en tablas compartidas de Supabase.
- No exponer los puertos de FreeShow a Internet.

## Fases
1. Conexión y diagnóstico: comprobar API, contraseña, proyectos, shows y estado de salida.
2. Control remoto: siguiente/anterior, selección de proyecto, show y diapositiva.
3. Preparación de culto: convertir el setlist de SoundTeam en proyecto/orden de FreeShow, evitando duplicados.
4. Sincronización musical: mapear letra, secciones y acordes; validar transposición/Nashville antes de habilitar envío automático.
5. Pruebas de seguridad y producción: aislamiento por organización/sede, permisos, reconexión y errores de red.

## Configuración en FreeShow
1. Abrir FreeShow en el Mac que controla las pantallas.
2. Entrar a Settings > Connections.
3. Activar la API / REST (y WebSocket si se utiliza).
4. Configurar una contraseña de API.
5. Mantener el servicio accesible solo desde el equipo/red local.

## Prueba inicial
Con FreeShow abierto y REST habilitado, SoundTeam probará la conexión a `http://127.0.0.1:5506`. Si SoundTeam se abre en otro dispositivo, `127.0.0.1` apunta a ese dispositivo, no al Mac; en ese caso se requiere configurar la IP local del Mac y validar permisos de red/CORS del navegador o usar un pequeño puente local.

## Límites conocidos
La API permite controlar proyectos, shows, diapositivas, grupos y consultar la salida. La creación/importación de shows se debe validar con el formato real de las letras y los grupos de FreeShow. La transposición de FreeShow no sustituye la transposición musical de SoundTeam hasta verificar cómo están representados los acordes en cada show.
