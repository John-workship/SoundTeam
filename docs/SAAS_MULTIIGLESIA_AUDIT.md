# SoundTeam SaaS multiiglesia — auditoría y diseño inicial

**Estado:** diseño técnico; no aplicar a Supabase ni desplegar todavía.  
**Rama:** `saas-multiiglesia`  
**Proyecto Supabase revisado:** `menaeypgdctjvvubckfh`

## 1. Hallazgos confirmados

### Tablas activas de SoundTeam
- `integrantes`: perfiles de músicos, `sede_id`, `rol_acceso`, `roles_musicales`, `email`, `user_id`.
- `servicios`: programación, asignaciones, setlist y datos de servicio.
- `repertorio`: canciones, tono, BPM, letra, compás y sede.
- `mensajes`: chat ligado a `servicio_id`.
- `soundteam_claves_temporales`: control de contraseñas temporales.
- Storage `avatars`: políticas actuales por carpeta del usuario.

### Tablas adicionales/legadas
También existen `Integrantes` (con I mayúscula), `usuarios`, `teams`, `team_members`, `events`, `songs`, `setlists` y `assignments`. No se deben borrar ni migrar automáticamente: primero hay que demostrar si están en uso y qué aplicación las utiliza.

### Volumen actual observado
- `integrantes`: 4 en `general`, 1 en `norte`.
- `servicios`: 69 en cada una de `general`, `norte`, `sur`, `occidente`; 1 en `principal`.
- `repertorio`: 38 en `general`, 2 en `principal`.
- `mensajes`: 1 en `general`.

La sede `principal` requiere revisión explícita; no asumir que equivale a `general` ni modificarla por defecto.

## 2. Riesgos de arquitectura actuales

1. Las políticas RLS de `integrantes`, `servicios`, `repertorio` y `mensajes` autorizan principalmente por `sede_id`. No existe aislamiento por organización.
2. `soundteam_es_admin_global()` identifica al administrador de plataforma mediante UUID y correo codificados en la función. La identidad de plataforma debe salir de esta regla rígida y separarse de los roles de cada iglesia.
3. `claim_soundteam_profile()` vincula perfiles por correo y el cliente actual consulta un único perfil con `maybeSingle()`. Esto impide representar de forma limpia a un usuario que participa en más de una iglesia.
4. Las funciones RPC y triggers consultan `sede_id` sin contexto de organización. No basta con añadir una columna a las tablas: deben cambiar también las funciones, RLS, triggers, procesos programados y Storage.
5. `soundteam_mantener_servicios_meses()` genera servicios para cuatro sedes codificadas y elimina servicios antiguos. Para SaaS debe generar por organización y respetar la retención de datos; no se debe reutilizar sin rediseño.
6. Los mensajes heredan el contexto de seguridad del servicio relacionado. El acceso debe comprobar organización y servicio, no solo el ID del servicio y la sede.
7. El bucket `avatars` usa rutas ligadas al usuario. Se debe conservar la compatibilidad de las rutas existentes al introducir organización, sin hacer públicos los archivos.


### Restricciones e índices que condicionan el multiiglesia
- `integrantes_email_key` impone email único global.
- `integrantes_user_id_unique` impone un solo perfil por usuario autenticado.
- `idx_integrantes_sede`, `idx_servicios_sede`, `idx_servicios_sede_fecha` y `idx_repertorio_sede` indexan sede sin organización.
- Para multiiglesia habrá que sustituir la unicidad global por reglas compuestas (por ejemplo, organización + correo, según el flujo de invitación) y permitir varias membresías por usuario. No eliminar esos índices hasta tener el modelo y las consultas nuevas listos.

### Triggers, Storage y automatización
- Trigger `soundteam_proteger_integrantes` controla altas y cambios de perfiles.
- Trigger `soundteam_bloquear_servicio_clave_temporal` bloquea operaciones mientras haya contraseña temporal.
- `avatars` tiene cuatro policies owner-only sobre `storage.objects`; la ruta actual empieza por el UUID del usuario.
- Job activo `soundteam-generar-servicios` ejecuta diariamente `soundteam_mantener_servicios_meses()` a las 05:00 UTC. Su función elimina servicios anteriores al mes actual y genera martes, jueves, sábados y domingos para cuatro sedes codificadas. Es una dependencia crítica que debe cambiarse antes de permitir organizaciones nuevas.

## 3. Modelo objetivo propuesto

- `organizaciones`: entidad cliente (iglesia), nombre, slug, estado y fechas.
- `sedes`: sedes pertenecientes a una organización; cada sede tiene ID propio y clave/etiqueta legible.
- `organizacion_miembros`: membresía de `auth.users` a una organización, con rol dentro de esa organización y estado. Un usuario puede tener varias membresías.
- `integrantes`: conserva el perfil musical; se relaciona con organización y sede. No usar el email como identidad primaria.
- `servicios` y `repertorio`: incorporan `organizacion_id`; la sede queda dentro de la organización.
- `mensajes`: su organización debe validarse contra el servicio referenciado; una columna redundante solo se agrega si se garantiza con FK/trigger.
- `administradores_plataforma` (o mecanismo equivalente protegido): separado de propietarios, administradores y líderes de iglesia.
- `suscripciones` y `planes`: etapa posterior; no mezclar cobros con la primera migración de aislamiento.

### Principios de permisos
- Toda consulta y mutación de datos de cliente debe quedar limitada a la organización activa del usuario.
- Un líder administra únicamente las sedes autorizadas dentro de su organización.
- Los permisos musicales actuales (voz principal e instrumentistas) se conservan, pero se validan dentro de la misma organización y sede.
- El administrador de plataforma no obtiene acceso implícito a contenido musical salvo una operación de soporte explícita y auditada.
- Ninguna política debe confiar en un `organizacion_id` enviado libremente por el cliente; debe comprobar membresía en base de datos.
- Los datos de una iglesia nunca deben aparecer a otra, aunque ambas tengan una sede llamada `general`.

## 4. Migración compatible propuesta (no ejecutada)

1. Crear organización inicial para los datos actuales de SoundTeam y registrar sus sedes, sin cambiar los nombres existentes.
2. Añadir columnas nuevas inicialmente nullable y respaldar el estado previo.
3. Asignar a cada registro actual la organización inicial; verificar conteos y registros sin sede.
4. Crear membresías que reflejen los perfiles vinculados actuales. Resolver manualmente perfiles duplicados o usuarios con más de una membresía.
5. Actualizar funciones RPC, triggers, procesos programados, policies RLS y Storage para validar organización.
6. Adaptar login para cargar membresías y seleccionar organización/perfil; retirar la suposición de `maybeSingle()` solo cuando el cliente soporte selección de contexto.
7. Ejecutar pruebas negativas con dos organizaciones ficticias: lecturas, escrituras, RPC, chat, repertorio, servicios, archivos y cambios de sede.
8. Solo después de validar, hacer obligatorias las columnas tenant, aplicar índices/constraints y habilitar onboarding de nuevas iglesias.

## 5. Reglas de seguridad y continuidad

- No eliminar ni renombrar tablas/columnas actuales durante la primera fase.
- No cambiar IDs existentes ni reescribir JSON de setlists/asignaciones salvo migración explícita y probada.
- No modificar datos ni políticas en producción desde esta fase de diseño.
- No desplegar esta rama a producción.
- Backups y privacidad deben estar disponibles para todos los planes.
- Antes de una migración real: backup verificable, script reversible cuando sea posible, conteos antes/después y plan de rollback.

## 6. Próximas verificaciones pendientes

- Inventario de triggers por tabla y dependencias.
- Inventario de índices, constraints y secuencias.
- Confirmar políticas de Storage y estructura del bucket `avatars`.
- Revisar jobs `pg_cron` y funciones programadas.
- Revisar el código de login y cada consulta Supabase para identificar dónde se asume una sola sede/perfil.
- Verificar si las tablas legadas están referenciadas por alguna app o función.

**Conclusión:** la primera entrega técnica debe ser una migración de aislamiento por organización compatible con la aplicación actual, no una reescritura ni una activación prematura de planes y pagos.


## 7. Dependencias confirmadas en el cliente (App.js)

Revisado el archivo de la rama `saas-multiiglesia` (3.671 líneas):

- Estado global de contexto: `sedeIdSeleccionada` inicia en `general`; todavía no existe estado de organización activa.
- Login: ejecuta `claim_soundteam_profile()`, consulta `integrantes` por `user_id` y termina en `maybeSingle()`. Luego establece una sola sede y rol.
- Cargas principales: `servicios` y `repertorio` filtran por `sede_id`; los chats cargan servicios y mensajes por `servicio_id`.
- Operaciones de escritura: altas/ediciones/borrados directos de integrantes, servicios, repertorio y mensajes, además de RPC para asignaciones, setlist y orden de bloques.
- Storage: subida y URL firmada de avatar usan el bucket `avatars`.

### Implicación para la adaptación
La migración de cliente debe introducir contexto `organizacionActiva` y membresías disponibles. Todas las consultas directas deberán filtrar por organización además de sede cuando corresponda; las RPC deberán recibir o resolver el contexto desde una membresía verificada en servidor. El cliente no puede decidir el tenant por un ID libre.

No conviene cambiar todas las consultas en un solo commit: primero se adapta el modelo y el flujo de selección, luego se migran lecturas, después escrituras y finalmente los permisos avanzados, probando cada grupo.
