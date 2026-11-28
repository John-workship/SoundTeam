# Auditoría de frontend para multiiglesia

Fecha: 2026-11-28  
Rama: `saas-multiiglesia`  
Archivo revisado: `App.js`  
SHA revisado: `24268067a744af182a01fad410490a6f595dafe6`

## Alcance y seguridad

Esta revisión fue de lectura. No se modificó `App.js`, no se ejecutó SQL de escritura, no se cambiaron políticas, no se desplegó y no se activaron pagos.

## Hallazgos del frontend

### 1. El inicio de sesión supone un solo perfil por usuario

En `verificarSesionActiva()`:

- Se ejecuta `claim_soundteam_profile()`.
- Después se consulta `integrantes` por `user_id` con `maybeSingle()`.
- Se carga un solo `sede_id` y un solo `rol_acceso` en el estado global.

Esto no soporta todavía que una misma cuenta pertenezca a más de una organización, o tenga perfiles distintos en organizaciones diferentes. El flujo nuevo debe consultar las membresías del usuario, presentar selector de organización cuando corresponda y cargar el perfil/rol dentro de la organización activa.

### 2. No existe estado de organización activa

El estado actual maneja `sedeIdSeleccionada`, pero no `organizacionActiva` ni una lista de organizaciones/membresías. El aislamiento no debe depender únicamente del filtro de sede.

Estado futuro previsto:

- `organizacionesDisponibles`: organizaciones a las que el usuario pertenece.
- `organizacionActivaId`: organización seleccionada y validada.
- `membresiaActiva`: rol y permisos del usuario dentro de esa organización.
- `sedesDisponibles`: sedes pertenecientes exclusivamente a la organización activa.

La organización activa debe validarse desde Supabase; no basta con confiar en un ID guardado en el cliente.

### 3. Catálogo de sedes fijo en el código

`SEDES_DISPONIBLES` contiene únicamente `general`, `norte`, `sur` y `occidente`. Esto impide que cada iglesia defina sus propias sedes y conserva una suposición institucional en el frontend.

La lista debe venir de la tabla `sedes`, filtrada por `organizacion_id`. Los identificadores de sede deben conservar compatibilidad durante la migración.

### 4. Consultas directas que requieren filtro de organización

Se identificaron 20 puntos de acceso Supabase en `App.js`. Los principales son:

- Perfil: consulta de `integrantes` por `user_id`.
- Integrantes: RPC de visibilidad y operaciones INSERT/UPDATE/DELETE.
- Servicios: SELECT por `sede_id`, operaciones INSERT/UPDATE/DELETE y RPC de asignaciones.
- Repertorio: SELECT/INSERT/UPDATE/DELETE por `sede_id`.
- Chat: SELECT/carga, INSERT, UPDATE y DELETE por `servicio_id`.
- RPC: `claim_soundteam_profile`, `soundteam_actualizar_perfil`, `postularse_servicio`, `retirar_postulacion_servicio`, `soundteam_actualizar_servicio_asignado` y `soundteam_actualizar_orden_bloques`.

No se debe confiar solo en filtros del cliente. RLS, RPC y triggers deben verificar la organización propietaria del registro y la membresía activa en el servidor.

### 5. Chat

El chat se vincula por `servicio_id`, lo cual es una buena base para heredar la organización desde el servicio. Sin embargo, las políticas y la función de autorización deben verificar que el usuario pertenece a la misma organización del servicio, además de los permisos actuales por sede/participación.

### 6. Componentes que deben mantenerse

La adaptación debe preservar el comportamiento actual de:

- Inicio, eventos, equipo y repertorio.
- Proyección y setlists.
- Asignaciones y postulaciones musicales.
- Chat por servicio.
- Perfiles, avatares y contraseñas temporales.
- Temas y experiencia móvil.

No se debe reescribir `App.js` completo. Se recomienda extraer el acceso a datos y el contexto de organización gradualmente, manteniendo las pantallas y funciones existentes.

## Hallazgos adicionales de base de datos

Consulta de solo lectura realizada sobre el proyecto actual:

- 1 mensaje existente; 0 mensajes sin servicio y 0 referencias a servicios inexistentes.
- 0 registros con `sede_id` nulo en `integrantes`, `servicios` y `repertorio`.
- 19 funciones públicas en el inventario; varias son SECURITY DEFINER y autorizan por sede.
- Las políticas RLS actuales de integrantes, servicios, repertorio y mensajes llaman helpers basados en sede.
- Triggers existentes: protección de integrantes y bloqueo de cambios en servicios bajo contraseña temporal.
- El cron diario llama `soundteam_mantener_servicios_meses()`; la función recorre sedes fijas y elimina servicios anteriores al mes actual.

La automatización de servicios debe migrarse para iterar por sedes registradas en cada organización, sin crear sedes fijas para todos los clientes y sin borrar servicios de otras organizaciones.

## Orden de implementación propuesto

1. Definir y probar el modelo de organizaciones, sedes y membresías en una base de staging/restauración.
2. Añadir contexto de organización activa al frontend sin quitar todavía el flujo actual.
3. Migrar helpers, RLS, RPC y triggers para validar organización + sede + membresía.
4. Adaptar el cron y la creación de servicios para cada organización.
5. Adaptar chat, repertorio, integrantes, perfiles y avatares.
6. Probar dos organizaciones con nombres, usuarios, sedes, repertorios, servicios y chats distintos.
7. Verificar que ningún usuario de la organización A pueda leer, modificar, borrar ni descubrir datos de la organización B.
8. Solo después de aprobar todas las pruebas, preparar un plan de despliegue y reversión.

## Decisiones que se mantienen fuera de alcance

- No se crean planes, pruebas comerciales, suscripciones, facturación ni cobros.
- No se integra ninguna pasarela de pago.
- No se modifica producción ni la base de datos de producción durante esta fase.
- No se publica el nombre de ninguna iglesia como cliente sin autorización expresa.
