# Contrato frontend de selección explícita de organización y perfil

## Objetivo

Sustituir el supuesto legacy de un perfil por Auth user. Una cuenta puede tener varios perfiles en una o más organizaciones. Ninguna operación de negocio puede inferir qué perfil debe actuar.

## Inicio de sesión

1. Autenticar con Supabase Auth.
2. Aplicar el bloqueo de contraseña temporal antes de mostrar datos.
3. Llamar `soundteam_listar_mis_perfiles_v2()`.
4. Mostrar todos los perfiles activos devueltos, agrupados por organización y sede.
5. Exigir que el usuario seleccione una tarjeta de perfil. No seleccionar automáticamente ni siquiera cuando exista una sola.
6. Guardar en estado de sesión el par exacto `organizacion_id` + `integrante_id`, y el contrato visible de rol/sede.
7. Cargar servicios, equipo, repertorio y chat únicamente después de la selección.

## Contrato de datos

La RPC de descubrimiento devuelve únicamente:
- `organizacion_id`, `organizacion_nombre`, `organizacion_slug`
- `integrante_id`, `perfil_nombre`, `sede_id`
- `roles_musicales`, `rol_organizacion`, `membresia_id`

No devuelve email, Auth UUID, PIN, token ni contraseña temporal.

La autoridad procede de `rol_organizacion` y de las comprobaciones servidor-side; `rol_acceso` legado y los booleanos calculados en React no autorizan operaciones.

## Contexto activo de sesión

Mantener un único objeto de contexto seleccionado:
- organización activa
- perfil actor activo
- sede del perfil
- rol de membresía
- roles musicales

No combinar permisos de perfiles diferentes. Un usuario que tenga perfil admin y perfil miembro debe actuar como miembro cuando seleccione el segundo.

## Cambio de perfil

Al cambiar de perfil:
1. invalidar servicios, equipo, repertorio, asignaciones y chat cargados;
2. cerrar el chat abierto y detener suscripciones Realtime;
3. reemplazar el contexto completo;
4. volver a cargar todos los recursos pasando el nuevo actor explícito;
5. no conservar privilegios ni datos del perfil anterior.

## Operaciones

Cada RPC de negocio debe recibir el ID del perfil actor explícito y validar la pertenencia al Auth user dentro de la organización. El cliente no envía como autoridad:
- `rol_acceso` o `rol_organizacion` calculados localmente;
- `user_id`, autor, email o PIN;
- una sede diferente de la sede autorizada;
- un objetivo identificado sólo por nombre.

El servidor deriva identidad, tenant, sede, autoría y auditoría.

## Migración del frontend legacy

- Retirar `claim_soundteam_profile()` como mecanismo automático de vinculación.
- Retirar la consulta `integrantes.eq(user_id).maybeSingle()`.
- Sustituir el acceso directo a tablas por RPCs de lectura/mutación versionadas.
- Sustituir `esAdmin`, `esAdminOLider` y flags similares por capacidades de presentación derivadas del perfil activo; el backend vuelve a comprobar cada permiso.
- No habilitar la pantalla de selección hasta que el flujo de invitación/aceptación y las RPC v2 estén disponibles.

## Criterios de aceptación

- Un usuario con varios perfiles ve todos y debe elegir uno.
- Perfil miembro no hereda capacidades de perfil admin del mismo Auth user.
- Cambio de perfil limpia el estado y no filtra datos del perfil anterior.
- Perfil suspendido/organización suspendida desaparece del listado y todas las RPC lo rechazan.
- Usuario sin perfiles activos ve un mensaje de acceso pendiente y no se vincula por email automáticamente.
