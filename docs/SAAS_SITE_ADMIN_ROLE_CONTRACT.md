# Contrato de administrador por sede

## Roles de membresía

- `propietario`: control de organización; transferencia de propiedad requiere proceso separado.
- `admin`: administración de toda la organización. Puede delegar roles de sede; sólo propietario puede nombrar otro admin de organización.
- `admin_sede`: administración limitada a la sede del perfil.
- `lider`: gestión musical/operativa limitada a la sede del perfil.
- `miembro`: lectura de recursos de su sede y operaciones musicales expresamente permitidas.

La autoridad proviene de `organizacion_miembros.rol`, nunca de `integrantes.rol_acceso` ni de flags del cliente.

## Permisos de admin_sede

Puede:
- consultar servicios, equipo y repertorio de su sede;
- crear/editar metadatos de servicios de su sede y administrar setlists/asignaciones según los RPC;
- crear y editar perfiles miembros de su sede;
- ver datos de contacto de integrantes de su sede;
- crear/revocar invitaciones de perfiles no vinculados de su misma sede;
- moderar el chat de servicios de su sede.

No puede:
- ver ni administrar otras sedes;
- cambiar roles de membresía;
- nombrar admins, líderes o admins de sede;
- administrar la organización, invitaciones de otra sede o usuarios de plataforma.

## Delegación

`soundteam_asignar_rol_membresia_v2` exige el perfil actor seleccionado:
- propietario/admin pueden asignar `admin_sede`, `lider` o `miembro`;
- sólo propietario puede asignar `admin`;
- ningún actor puede modificar la membresía del propietario;
- la membresía objetivo debe estar activa y pertenecer a la misma organización;
- `admin_sede` y `lider` sólo se asignan a perfiles asociados a una sede activa.

## Cambio de perfil

Toda operación debe enviar `organizacion_id` y `actor_integrante_id`; el servidor comprueba que el perfil pertenece al Auth UID actual. Cambiar perfil obliga a limpiar datos y suscripciones del contexto anterior.

## Estado

La lógica tiene pruebas automatizadas en PostgreSQL 17 desechable (GitHub Actions #121). El SQL es draft y termina en `ROLLBACK`; no está aplicado en Supabase remoto. El frontend App.js todavía debe integrar selección de perfil, presentación del rol y RPCs v2.


## Operaciones de administración de sede — actualización 30 de noviembre de 2026

El frontend SaaS ya presenta y permite asignar `admin_sede` desde propietario/admin. El backend exige membresía activa y limita su alcance a la sede asociada. El administrador de sede puede gestionar equipo e invitaciones de su sede, moderar chat, administrar servicios y suspender miembros de su sede; no puede asignar roles.

La generación de claves temporales ahora pasa organización, perfil actor y perfil objetivo a la Edge Function. Ésta obtiene el Auth UID/email objetivo sólo después de que `soundteam_autorizar_reinicio_clave_v2` autorice el reset. Propietario/admin pueden administrar objetivos permitidos en la organización; admin_sede sólo miembros de su sede. El propietario no puede ser suspendido ni restablecido por este flujo.

La suspensión de integrantes se implementa con `soundteam_suspender_integrante_v2`: cambia `organizacion_miembros.estado` a `suspendido`, crea auditoría y conserva el perfil, asignaciones y mensajes. No es borrado físico. Las pruebas están en PostgreSQL desechable; falta aprobar el run #150 del último commit.


## Suspensión, archivo e invitaciones

- Propietario/admin pueden suspender perfiles de la organización dentro de las restricciones de jerarquía; admin_sede puede suspender miembros de su propia sede. La suspensión cambia el estado de membresía a `suspendido`, crea auditoría y no borra el perfil ni su historial.
- Propietario/admin/admin_sede pueden generar o renovar invitaciones dentro de su alcance. La revocación se hace por perfil, y queda auditada por la RPC de invitaciones.
- Propietario/admin/admin_sede/líder pueden archivar servicios de su sede según el helper de gestión; el servicio se oculta de la lista activa, pero no se elimina ni pierde setlist/asignaciones.
- Las claves temporales se autorizan mediante organización, perfil actor y objetivo. Admin_sede y líder sólo pueden restablecer miembros de su misma sede; propietario/admin aplican las reglas jerárquicas de organización.

Estas operaciones tienen drafts aislados y pruebas automatizadas en PostgreSQL desechable. El run #162, que integra el último bloque de archivo e invitaciones, está pendiente de resultado.
