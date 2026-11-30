# Contrato de corte RLS para SoundTeam SaaS

## Estado

Este documento define el corte de seguridad pendiente. No es una migración ejecutable. No se han cambiado políticas remotas ni privilegios de producción.

## Hallazgo del esquema actual

Las políticas activas de `integrantes`, `servicios`, `repertorio` y `mensajes` siguen usando funciones legacy basadas principalmente en `sede_id`, `soundteam_es_admin_global()`, `soundteam_pertenece_a_sede()` y permisos globales de líder/administrador.

Ese modelo no demuestra pertenencia a una organización: una clave de sede como `norte` puede repetirse en distintas organizaciones. Por tanto, las políticas legacy no pueden considerarse aislamiento SaaS entre tenants.

Además, el cliente actual conserva operaciones directas de lectura/escritura contra esas tablas. Revocar DML o sustituir las políticas antes de migrar esos callsites rompería funciones de la aplicación.

## Reglas no negociables

1. Toda operación de negocio recibe `organizacion_id` y el ID exacto del perfil actor seleccionado.
2. El servidor comprueba que el perfil pertenece al Auth user, tiene membresía activa en esa organización y está habilitado por el control de contraseña temporal.
3. Nunca se combinan los permisos de varios perfiles del mismo usuario. El perfil actor de cada operación es explícito.
4. Los roles de plataforma no conceden permisos ordinarios sobre recursos de una iglesia.
5. Las tablas de negocio no reciben DML directo del navegador cuando la operación requiere validación de actor, tenant, sede, estado o auditoría.
6. Los mensajes derivan autor, Auth UID, hora y sede desde el servidor; nunca se confían esos campos del payload.
7. Los canales Realtime no son una frontera de seguridad: la autorización se deriva del servicio y de la membresía validada.
8. Ninguna política antigua se elimina hasta que la RPC sustituta, el frontend y las pruebas negativas estén listos.

## Sustitución por dominio

| Dominio | Sustitución obligatoria antes del corte |
|---|---|
| Perfiles / equipo | RPC de lectura por organización y sede; alta/edición/baja con actor y objetivo explícitos; elevación de rol sólo por admin autorizado |
| Servicios | RPC v2 de lectura y creación/edición; borrado físico reemplazado por archivo/retención |
| Asignaciones | RPC v2 por IDs; no identificar objetivos por nombre |
| Setlist | RPC v2; músico asignado o gestor del servicio |
| Repertorio | RPC transaccional para importar y CRUD; evita duplicados por carrera |
| Chat | RPC de lectura/envío/edición/borrado; identidad y autoría derivadas en servidor |
| Avatares | bucket privado y ruta vinculada a organización/perfil; validar antes de firmar o subir |
| Realtime | validar membresía/actor contra el recurso padre; no confiar en el nombre del canal |

## Secuencia segura de liberación

1. Confirmar backfill completo: cero filas sin organización, cero sedes huérfanas, cero mensajes sin relación de tenant explicada.
2. Validar todas las claves compuestas y constraints en una copia desechable con datos sintéticos.
3. Completar RPC de lectura y mutación para todos los callsites de `App.js`; eliminar escrituras directas.
4. Probar cada RPC como rol `authenticated` no privilegiado, no como postgres/superuser.
5. Probar explícitamente usuario multi-perfil: perfil miembro no puede tomar prestados permisos de perfil admin/líder.
6. Ejecutar el corte en una única migración revisada: crear políticas tenant-aware, revocar DML directo no permitido, retirar políticas legacy y validar ACL.
7. Probar aislamiento entre dos organizaciones, acceso a sedes cruzadas, mensajes, Storage y Realtime.
8. Sólo después de aprobación explícita, aplicar en Supabase y desplegar frontend compatible.

## Casos negativos mínimos

- Auth user Beta intenta leer/insertar/actualizar/borrar filas Alpha.
- Usuario con perfil admin y perfil miembro selecciona el perfil miembro e intenta administrar.
- Líder Norte intenta gestionar servicio Sur.
- Perfil suspendido o organización suspendida intenta leer y mutar.
- Cliente altera `organizacion_id`, `sede_id`, `user_id`, `autor`, rol o fecha en payload.
- Miembro no asignado intenta editar setlist o ver asignaciones privadas.
- Canal Realtime válido por nombre pero no autorizado por el recurso padre.
- Usuario intenta acceder a una ruta de Storage de otro tenant.

## Bloqueo actual

La fundación, helpers, invitaciones, claves relacionales, asignaciones y RPC v2 seleccionadas se prueban en PostgreSQL desechable. Todavía faltan las RPC completas de lectura/chat/repertorio/equipo, integración App.js y el corte RLS. No declarar SaaS listo ni activar múltiples organizaciones hasta cerrar esos puntos.


## Estado de implementación — 30 de noviembre de 2026

La secuencia de frontend/RPC ya está completada en la rama `saas-multiiglesia` para los dominios de equipo, servicios, asignaciones, setlist, repertorio, chat, perfil/avatar, invitaciones y claves temporales. App.js no realiza DML directo sobre las tablas de negocio; su acceso directo restante es al bucket privado `avatars`.

Existe ahora un draft único de corte fail-closed: `supabase/drafts/migrations/20261130080000_rls_tenant_cutover_draft.sql`. Revoca políticas/grants legacy, fuerza RLS y deja las operaciones de negocio tras RPC v2. La prueba automatizada con `authenticated` confirma que las RPC siguen funcionando y el acceso directo a tablas queda denegado.

El run #185 aprobó build web y pruebas PostgreSQL. El run #186 valida un ajuste final de grants y está en curso.

## Realtime y Storage

- Los nuevos avatares usan paths `auth_uid/organizacion_id/integrante_id/...`; las políticas privadas existentes siguen comprobando que la primera carpeta sea el Auth UID.
- La proyección usa un canal Broadcast con UUID aleatorio como enlace portador: quien recibe el enlace puede ver la proyección. El canal se cierra al cambiar perfil o cerrar sesión. No se usa como autorización para consultas de negocio.
- El chat de servicio usa RPC, no un canal Realtime abierto. La autorización del chat se valida en servidor.
- Antes de producción falta validar estas políticas en el proyecto remoto y revisar la lista permitida de Redirect URLs de Auth.

## Restricciones de liberación

No aplicar el draft remoto, no hacer merge ni desplegar hasta que el usuario autorice expresamente. Antes de ese paso se requiere respaldo/export de esquema y datos, verificación del backfill tenant, plan de rollback de políticas/grants y smoke tests como `authenticated` contra el proyecto de staging/producción.


## Resultado de validación y estado de Vercel — 30 de noviembre de 2026

El run #186 aprobó build web y pruebas PostgreSQL con el corte RLS fail-closed. La matriz de migración frontend y los contratos de RPC están actualizados.

Los deployments con rama `saas-multiiglesia` aparecen como previews (`target: null`). El deployment de producción más reciente consultado pertenece a `soundteam-2.0`, commit `fadab11c`; la rama SaaS no se ha promovido.

La secuencia pendiente ya no es migrar App.js: es validar backfill, Storage/Realtime y rollback en el proyecto remoto, y después aplicar Supabase + merge + producción sólo con autorización explícita.


## Normalización de sede legacy

Decisión confirmada: la sede histórica `principal` se fusiona en `general`. La migración `20261130090000_legacy_principal_site_normalization_draft.sql` mueve las referencias de integrantes, servicios, repertorio y mensajes sin cambiar IDs ni contenido, y elimina la clave `principal` redundante.

El test de regresión crea registros legacy en la base desechable, repite la migración y comprueba preservación y destino. La migración no se ha aplicado al proyecto remoto.


## Datos reales a migrar

La auditoría remota read-only encontró exactamente tres registros con sede `principal`: un servicio (ID `1794287940865`, 2026-11-03) y dos canciones (IDs `1794289757882`, `1794289766081`). No hay integrantes ni mensajes con esa clave. El mapeo aprobado cambia sólo la clave de sede a `general`; IDs y contenido se conservan.

La regresión automatizada de CI inserta filas legacy, ejecuta la normalización dos veces y verifica que los registros permanezcan en `general` y que la clave `principal` desaparezca. Run #197 pasó build y pruebas PostgreSQL. No se han tocado datos remotos.


## Estado de la unificación de datos legacy

La normalización puntual se aplicó en Supabase remoto con una transacción y quedó verificada. Se movieron únicamente el servicio ID `1794287940865` y las canciones IDs `1794289757882`, `1794289766081` de `principal` a `general`. Sus IDs y contenido permanecen intactos.

No había integrantes ni mensajes en `principal`. La consulta posterior confirmó cero referencias legacy y dos servicios conservados en `general` para el 3 de noviembre de 2026.

La migración SaaS completa, RLS, merge y despliegue siguen pendientes de autorización separada.
