# Contrato RPC v2 — organización y perfil explícitos

Estado: diseño para revisión; no implementado. No reemplaza RPC actuales ni cambia App.js.

## Decisión de arquitectura

La cuenta Auth puede tener varios perfiles dentro de una misma organización y en varias organizaciones. Por eso, el perfil no se puede resolver con `auth.uid() + organizacion_id` esperando una sola fila.

Toda operación musical debe recibir el perfil concreto que el usuario eligió. El servidor debe validar ese perfil contra la membresía activa; nunca confiar en el ID como prueba por sí solo.

## Validación central

La futura función interna debe comprobar, en una sola consulta:

1. `auth.uid()` existe.
2. `soundteam_acceso_habilitado()` permite operar (contraseña temporal ya cambiada).
3. La organización está activa.
4. Existe exactamente la membresía `(organizacion_id, integrante_id, auth_user_id = auth.uid(), estado = 'activo')`.
5. El integrante pertenece a la misma organización.
6. Para un servicio, el servicio pertenece a esa organización y el integrante a la sede del servicio cuando la operación lo requiera.

La función no debe escoger filas, usar `LIMIT 1`, `MIN(id)` ni buscar por email.

## Contratos de RPC versionadas

No cambiar las firmas antiguas todavía. App.js actualmente invoca las RPC antiguas sin `p_integrante_id`; reemplazarlas ahora rompería producción/piloto al desplegar el frontend.

| RPC nueva propuesta | Parámetros adicionales/clave | Regla |
|---|---|---|
| `soundteam_postularse_servicio_v2` | `p_servicio_id, p_integrante_id, p_rol` | El perfil debe pertenecer a la organización y sede del servicio; asignación se escribe solo tras validar el perfil |
| `soundteam_retirar_postulacion_servicio_v2` | `p_servicio_id, p_actor_integrante_id, p_rol, p_objetivo_integrante_id` | Actor debe poder gestionar esa sede; objetivo se resuelve por ID y su nombre debe coincidir con la asignación JSON actual |
| `soundteam_actualizar_orden_bloques_v2` | `p_servicio_id, p_integrante_id, p_orden` | Autorizar admin/líder de sede, voz principal o instrumentista del perfil seleccionado |
| `soundteam_actualizar_servicio_asignado_v2` | `p_servicio_id, p_integrante_id, p_observaciones, p_setlist` | Solo voz principal/instrumentista autorizado en el servicio; validar que setlist sea array y limitar tamaño |
| `soundteam_actualizar_perfil_v2` | `p_integrante_id, p_nombre, p_avatar_url` | Actualiza solo el perfil seleccionado; conserva la validación de ruta privada del avatar |
| `soundteam_listar_integrantes_visibilidad_v2` | `p_organizacion_id, p_integrante_id` | Solo lista integrantes de esa organización y aplica visibilidad según el perfil seleccionado |

Los nombres son contratos propuestos, no funciones existentes.

## Chat y lectura

Las policies RLS no reciben parámetros de UI. No se debe intentar hacer que una variable local de React sea una autorización de RLS.

- Las consultas normales deben filtrar por `organizacion_id` y quedar protegidas por policies tenant-aware.
- Las operaciones de chat que dependan del perfil activo deben pasar por RPC versionada con `p_servicio_id` y `p_integrante_id`.
- La política de lectura de mensajes debe derivar el tenant desde el servicio y comprobar membresía/participación según la regla final de producto; nunca aceptar un `organizacion_id` arbitrario del cliente.
- Se debe revisar INSERT/UPDATE/DELETE de mensajes por separado, conservando autoría y permisos actuales.

## Organización del código SQL

- Helpers de autorización privilegiados: esquema no expuesto `private`, no `public`.
- No conceder `USAGE` del esquema privado ni `EXECUTE` de helpers internos a `anon` o `authenticated`.
- RPC de negocio expuestas: `SECURITY INVOKER` cuando RLS/privilegios basten; si una operación necesita `SECURITY DEFINER`, debe ser mínima, validar `auth.uid()`, validar cada parámetro y tener ACL explícita.
- Toda función `SECURITY DEFINER` debe fijar `search_path = ''` y usar nombres totalmente cualificados.
- No conceder EXECUTE a `PUBLIC` por defecto; revocar explícitamente de `PUBLIC` y `anon`, conceder solo a `authenticated` cuando sea una operación intencional para el usuario.
- No usar `service_role` desde App.js.

## Cambios necesarios en App.js (fase posterior)

La auditoría actual encontró llamadas sin perfil explícito:
- `claim_soundteam_profile()` en el inicio de sesión.
- `soundteam_listar_integrantes_visibilidad()` al cargar datos.
- `soundteam_actualizar_perfil(p_nombre,p_avatar_url)`.
- `postularse_servicio(p_servicio_id,p_rol)`.
- `retirar_postulacion_servicio(p_servicio_id,p_rol,p_integrante)`.
- `soundteam_actualizar_servicio_asignado(p_servicio_id,p_observaciones,p_setlist)`.
- `soundteam_actualizar_orden_bloques(p_servicio_id,p_orden)`.

Antes de invocar RPC v2, la app debe tener selector de organización/perfil y estado explícito `organizacionActiva` + `integranteActivoId`. La selección debe limpiarse al cerrar sesión o cambiar de organización/perfil. No implementar selector en esta entrega: primero terminar el contrato de seguridad y las pruebas.

## Bloqueadores del diseño actual

1. `soundteam_tenant_perfil_usuario(p_organizacion_id)` no sirve para el requisito de múltiples perfiles y queda obsoleto para RPC de negocio.
2. Los borradores de RPC actuales no reciben perfil seleccionado; no deben aplicarse.
3. La tabla de membresías y el helper de validación deben coincidir en nombres y restricciones con la migración foundation antes de compilar.
4. Las asignaciones actuales guardan nombres en JSON. Para retirar una asignación con seguridad, el objetivo debe identificarse por ID y validarse que el nombre almacenado sea inequívoco dentro de la organización/sede. A futuro, normalizar asignaciones con FK a integrante.
5. `claim_soundteam_profile()` debe dejar de reclamar perfiles por email; el vínculo ocurre solo al aceptar invitación válida.

## Compatibilidad y despliegue

- Mantener las RPC antiguas mientras el frontend siga llamándolas.
- Crear y probar RPC v2 en una base desechable.
- Cambiar frontend y backend de forma coordinada solo cuando exista staging.
- No desplegar a Vercel ni tocar producción hasta aprobación expresa.
- No agregar planes, cobros, suscripciones ni integraciones de pago.
