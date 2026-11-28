# Contrato de identidad SaaS — listado de organizaciones y perfiles

Fecha: 2026-11-28  
Rama: `saas-multiiglesia`  
Estado: contrato de diseño; no implementado ni ejecutado.

## Objetivo

Permitir que una cuenta autenticada consulte las organizaciones y perfiles que realmente tiene asignados y elija un contexto de trabajo. La selección es estado de interfaz, no una concesión de permisos. Cada operación posterior debe volver a validar el perfil exacto en el servidor.

## RPC pública propuesta

`soundteam_listar_mis_perfiles_v2()`

- Sin parámetros. No acepta `auth_user_id`, organización ni rol desde el cliente.
- Requiere `auth.uid()` no nulo.
- Requiere `soundteam_acceso_habilitado()`; si hay contraseña temporal pendiente, rechaza la operación.
- Consulta membresías donde `organizacion_miembros.auth_user_id = auth.uid()` y `estado = 'activo'`.
- Solo incluye organizaciones con `organizaciones.estado = 'activa'`.
- Solo incluye perfiles cuyo `integrantes.id` y `organizacion_id` coincidan con la membresía.
- No selecciona un perfil automáticamente.
- No agrega permisos de varios perfiles.
- No devuelve invitaciones pendientes ni perfiles suspendidos como si fueran accesibles.
- Orden estable por nombre de organización, sede, nombre de perfil e ID.
- Devuelve cero filas si no hay membresías activas; la UI muestra el flujo de invitación/contacto, no crea acceso por sí misma.

## Campos de salida

| Campo | Fuente | Uso |
|---|---|---|
| `organizacion_id` | `organizaciones.id` | Contexto tenant que el cliente debe conservar |
| `organizacion_nombre` | `organizaciones.nombre` | Etiqueta visible |
| `organizacion_slug` | `organizaciones.slug` | Identificador legible; no es autorización |
| `integrante_id` | `integrantes.id` | Perfil seleccionado y argumento requerido por RPC |
| `perfil_nombre` | `integrantes.nombre` | Etiqueta visible |
| `sede_id` | `integrantes.sede_id` | Alcance del perfil |
| `roles_musicales` | `integrantes.roles_musicales` | Funciones musicales visibles |
| `rol_organizacion` | `organizacion_miembros.rol` | Rol autorizado del perfil |
| `membresia_id` | `organizacion_miembros.id` | Identificador diagnóstico; no sustituye validación |

No devolver correo, Auth UUID, PIN, tokens, campos de contraseña temporal ni metadatos internos.

## Modelo de autorización

La unidad de autorización es la tupla:

`(auth.uid(), organizacion_id, integrante_id, estado_membresia)`

Una operación de negocio que dependa del perfil debe recibir `p_integrante_id`. La organización se deriva del recurso cuando sea posible; si la RPC también recibe `p_organizacion_id`, debe comprobar que coincide con la organización del perfil y del recurso.

La interfaz puede guardar `organizacion_id` e `integrante_id` como contexto activo, pero no puede enviar `rol` como prueba de autoridad. El servidor obtiene el rol desde la membresía.

## Seguridad de implementación

- La consulta interna debe estar en un helper privado o dentro de la RPC pública mínima.
- Si se usa `SECURITY DEFINER`, fijar `search_path = ''`, cualificar todos los objetos y fijar propietario confiable.
- Revocar EXECUTE a PUBLIC y anon; conceder solo a authenticated.
- No conceder USAGE del esquema `private` a roles API.
- La función debe validar `soundteam_acceso_habilitado()`.
- La función no debe devolver perfiles de otras cuentas aunque el cliente modifique parámetros: no hay parámetros de identidad.
- No usar `LIMIT 1`, `MIN(integrante_id)`, ni `maybeSingle()`.
- No permitir que administradores de una iglesia consulten automáticamente perfiles de otras iglesias.
- Un administrador de plataforma no recibe membresía de negocio por el solo hecho de ser administrador de plataforma.

## Selección y cambio de contexto en frontend

1. Después de autenticación, consultar la RPC.
2. Si devuelve una fila, seleccionarla como contexto inicial solo si la UX deja claro qué organización/perfil se usará; si devuelve varias, mostrar selector.
3. Si devuelve cero, mostrar estado sin perfiles e instrucciones de invitación.
4. Al cambiar perfil, limpiar datos y cachés de organización/sede/servicio/chat anteriores.
5. Recargar todos los datos bajo el nuevo contexto.
6. Todas las mutaciones usan el `integrante_id` seleccionado.
7. Ante cualquier error de autorización, invalidar contexto y volver a cargar la lista.

La selección no se guarda como una autoridad en JWT ni se confía en un valor localStorage. El servidor valida cada llamada.

## Casos de prueba

- Cuenta con un perfil en una organización: una fila.
- Cuenta con dos perfiles en la misma organización: dos filas.
- Cuenta con perfiles en dos organizaciones: filas de ambas.
- Membresía suspendida: no aparece.
- Organización suspendida: no aparece.
- Perfil con `organizacion_id` distinto al de la membresía: no aparece y genera alerta de integridad.
- Cuenta A envía una consulta manipulada: no puede listar perfiles de B porque no hay parámetros de usuario.
- Contraseña temporal pendiente: RPC denegada.
- Cambio de perfil: la siguiente RPC solo autoriza el `integrante_id` seleccionado.

## No incluido

No crea una sesión privilegiada, no cambia roles, no acepta invitaciones, no crea usuarios, no modifica membresías y no añade pagos ni planes. La aceptación de invitaciones será un flujo separado, con token de un solo uso.

## Estado

Contrato de diseño para implementar después de validar el baseline local y el modelo de helpers privados. No se creó la RPC ni se ejecutó SQL.
