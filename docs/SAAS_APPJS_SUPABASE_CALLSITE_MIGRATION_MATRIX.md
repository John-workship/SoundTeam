# Inventario de llamadas Supabase en App.js — 29 de noviembre de 2026

## Resultado

La rama saas-multiiglesia conserva el frontend legacy: el login resuelve un único perfil y casi todas las operaciones de negocio consultan o modifican tablas directamente. El cambio multiperfil debe ser un corte coordinado, no un selector visual aislado.

## Matriz de migración

| Área | Callsite actual | Operación | Sustitución requerida |
|---|---:|---|---|
| Login | 313 | claim_soundteam_profile() | Retirar claim por correo; listar perfiles v2 y seleccionar uno explícitamente. |
| Login | 320–324 | SELECT integrantes por user_id + maybeSingle() | soundteam_listar_mis_perfiles_v2(); UI selector si hay más de uno. |
| Avatar | 341, 1226, 1253 | Signed URL / upload bucket avatars | Mantener privado; validar path por perfil y pertenencia. No exponer URL pública. |
| Servicios | 427 | SELECT servicios por sede_id | RPC de lectura tenant-scoped y perfil actor seleccionado. |
| Servicios chat | 454–456 | SELECT de servicios sin filtro | RPC limitada a servicios visibles en la organización/perfil seleccionado. |
| Repertorio | 1017 | SELECT repertorio por sede | RPC tenant-scoped de lectura. |
| Chat | 1073–1077 | SELECT mensajes por servicio | RPC o RLS con autorización del servicio y tenant; conservar orden temporal. |
| Repertorio | 1371–1405 | SELECT de títulos + INSERT masivo | RPC transaccional de importación; normalización/deduplicación server-side por organización+sede. |
| Chat | 1426–1429 | UPDATE mensaje por id/servicio | RPC de edición que verifica autor y permiso de moderación por separado. |
| Chat | 1433–1444 | INSERT mensaje con autor, user_id y sede desde cliente | RPC que deriva autor/Auth/tenant/sede del perfil y servicio; cliente solo envía texto/servicio. |
| Chat | 1450–1461 | DELETE historial por servicio | RPC de moderación; líder/admin de la sede, auditoría y confirmación. |
| Repertorio | 1481–1495 | INSERT/UPDATE directo | RPC create/update con actor explícito y sede derivada. |
| Repertorio | 1526–1534 | DELETE por canción/sede | RPC delete por ID con autorización tenant-aware. |
| Asignaciones | 1635–1638 | postularse_servicio() | soundteam_postularse_servicio_v2(servicio_id, integrante_id, rol). |
| Asignaciones | 1657–1661 | Retiro por nombre | soundteam_retirar_asignacion_servicio_v2 con actor y objetivo por ID. |
| Setlist | 2792–2796 | RPC legacy sin actor | soundteam_actualizar_setlist_servicio_v2 con actor explícito. |
| Servicio | 2803–2808 | UPDATE directo de título/cupos/setlist | Separar RPC de metadatos para gestores y RPC setlist/orden para músicos asignados. |
| Servicio | 2816 | INSERT directo | soundteam_crear_servicio_v2. |
| Orden | 2820–2823 | RPC legacy sin actor | soundteam_actualizar_orden_bloques_servicio_v2. |
| Servicio | 2901 | DELETE directo | RPC manager-only con tenant, actor explícito y política de retención/relaciones. |
| Equipo | 3234–3238 | UPDATE/INSERT directo de integrantes | RPC de gestión de perfiles; líder no puede cambiar rol/Auth/tenant/sede. Alta no crea Auth user ni invita automáticamente. |
| Equipo | 3284–3285 | DELETE directo de integrante | RPC de baja/suspensión; preservar asignaciones, historial y auditoría. |

Realtime:
- Canal de proyección en líneas 952 y 1705. Revisar filtros/authorization; no asumir que el nombre del canal es una frontera de seguridad.
- Mensajes deben filtrar por organización y servicio, y aplicar autorización también en cambios Realtime.

## Hallazgos funcionales que condicionan la migración

1. La creación de servicio actual guarda fecha como texto ISO YYYY-MM-DD, sede_id como clave de texto, setlist JSON y campos JSON de asignación.
2. La UI crea múltiples servicios para una misma fecha; no debe añadirse una unicidad global por fecha+sede.
3. La UI permite a líderes y admins editar título/cupos; músicos con asignación efectiva editan setlist/orden. La autorización real debe ser servidor-side.
4. El cliente construye autor, user_id, sede y hora para chat; estos valores son falsificables y deben derivarse en servidor. La hora de presentación puede mantenerse como dato derivado.
5. El chat actual deja borrar todo el historial con DELETE directo; el reemplazo debe ser una operación de moderación explícita.
6. Importación de canciones hace una lectura previa y luego INSERT en lote, por lo que tiene una carrera de duplicados. La RPC debe normalizar/deduplicar dentro de una transacción.
7. Gestión de integrantes permite crear perfiles con rol según UI, pero el backend debe imponer que un líder solo cree miembros de su sede y no pueda otorgar admin/líder ni vincular Auth IDs.
8. El borrado físico de servicios/integrantes puede afectar historial; se debe decidir baja lógica y reglas FK antes de habilitarlo.

## Estado de implementación backend (30 de noviembre de 2026)

Ya existen drafts v2 y pruebas PostgreSQL 17 desechables para: descubrimiento/validación de perfil, lecturas de servicios y repertorio, lectura de equipo y lectura/envío/edición/limpieza del chat. Los runs #93 y #94 pasaron ambos jobs (build web/controles estáticos y pruebas tenant authorization).

Siguen pendientes: selector de perfil y estado activo en App.js; mutaciones v2 de repertorio, equipo y baja; revisión Storage/Realtime; y sustitución coordinada de todos los callsites legacy. Ninguno de estos drafts está aplicado en Supabase remoto.

## Decisión de integración

No se editó App.js en esta fase. La sustitución debe realizarse después de:
- validar fundación y RPC contra baseline PostgreSQL;
- cerrar policies/grants y pruebas negativas entre organizaciones;
- implementar RPC de lectura y operaciones pendientes de chat, repertorio, integrantes y borrado;
- establecer actor seleccionado en estado de sesión y pasar el ID explícito a cada mutación;
- validar Storage privado y Realtime;
- ejecutar build web y regresión funcional.

Este inventario es estático, basado en el App.js de la rama indicada. No se hicieron cambios en producción ni en Supabase remoto.


## Nuevas operaciones backend validadas — 30 de noviembre de 2026

| Área | RPC v2 | Alcance |
|---|---|---|
| Repertorio | `soundteam_guardar_cancion_v2` | Crear por gestor/músico asignado; editar sólo gestor; tenant/sede derivados. |
| Repertorio | `soundteam_importar_repertorio_v2` | Lote transaccional con deduplicación de títulos. |
| Repertorio | `soundteam_eliminar_cancion_v2` | Gestor, misma organización y sede. |
| Equipo | `soundteam_guardar_integrante_v2` | Crear perfil miembro no vinculado o editar perfil dentro del alcance permitido. |
| Membresía | `soundteam_asignar_rol_membresia_v2` | Sólo propietario/admin; sólo propietario concede admin de organización. |
| Invitaciones | `soundteam_crear_invitacion_v2` / `soundteam_revocar_invitacion_v2` | Admin de sede limitado a perfiles de su misma sede. |

El rol `admin_sede` está validado en CI: puede gestionar su sede, no cruzar a otra y no puede asignar roles. El miembro conserva lectura de su propia sede.

GitHub Actions run #109 aprobó repertorio/equipo y run #121 aprobó rol admin_sede + permisos de lectura/escritura por sede. Ambos jobs de cada run quedaron SUCCESS.

Estas RPC todavía no están instaladas en Supabase remoto. App.js sigue sin migrar y conserva callsites legacy directos. La eliminación de integrantes sigue bloqueada hasta implementar baja lógica y preservar historial; no se debe conservar el DELETE físico actual.


## Estado actual de App.js — 30 de noviembre de 2026

La implementación anterior descrita en la matriz era el inventario inicial. En la rama `saas-multiiglesia` ya se sustituyeron los callsites de negocio por RPC v2:

| Área | Estado actual |
|---|---|
| Login / perfil | `soundteam_listar_mis_perfiles_v2`, selección explícita, cambio de perfil y aceptación de invitación |
| Equipo | Lectura v2, guardar perfil v2, asignación de rol v2, invitación v2 y suspensión lógica auditada |
| Servicios | Lectura, creación, edición de metadatos, setlist y orden por RPC v2 |
| Asignaciones | Postulación y retiro por ID con RPC v2 |
| Repertorio | Lectura, guardar, importar y eliminar por RPC v2 |
| Chat | Lectura, envío, edición propia y limpieza auditada por RPC v2 |
| Perfil/avatar | RPC personal por perfil seleccionado; Storage privado con paths aislados por organización/perfil |
| Claves temporales | Edge Function usa RPC de autorización por organización/actor/objetivo; no depende de perfil único por Auth UID |

Auditoría estática de App.js: no quedan consultas DML directas a `integrantes`, `servicios`, `repertorio` o `mensajes`. El único `.from()` de App.js es el bucket privado `avatars`. Las eliminaciones físicas directas fueron retiradas.

Pendiente: archivado lógico de servicios, revocación visible de invitaciones pendientes, Realtime/proyección y corte RLS/grants. No aplicar producción hasta cerrar esos puntos.


## Retención e invitaciones — actualización 30 de noviembre de 2026

La eliminación física de integrantes y servicios está retirada del frontend. En su lugar:
- integrantes: suspensión de membresía, auditoría y conservación de historial;
- servicios: archivo lógico, ocultación de listas activas y conservación de setlist/asignaciones;
- invitaciones: generar/renovar token y revocar por perfil desde el directorio.

Las acciones requieren el perfil y organización activos. El servidor vuelve a validar el alcance de propietario/admin/admin_sede; el cliente no decide el permiso final.

Las funciones de archivo y revocación se incorporaron al runner de PostgreSQL desechable. Run #162, que contiene el último bloque, está pendiente.


## Auditoría de callsites — actualización 30 de noviembre de 2026

Auditoría actual de App.js:
- Ningún `.from()` apunta a `integrantes`, `servicios`, `repertorio` o `mensajes`.
- El único `.from()` restante es el bucket privado `avatars`.
- Todas las mutaciones de negocio usan RPC v2 con organización y actor; la autorización sensible de claves temporales se invoca desde la Edge Function con `service_role`.
- La rama incorpora suspensión lógica auditada de integrantes, archivo lógico de servicios y revocación de invitaciones por perfil.
- El corte RLS fail-closed está en draft y se prueba con `authenticated`; no está aplicado remotamente.

CI #185 pasó ambos jobs; #186 valida el último ajuste de privilegios.
