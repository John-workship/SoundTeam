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
