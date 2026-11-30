# Contrato RPC v2 — asignaciones por perfil e ID

Fecha: 2026-11-28  
Rama: `saas-multiiglesia`  
Estado: contrato de implementación. No creado en PostgreSQL.

## Convenciones comunes

- Todas las RPC requieren sesión Auth y `soundteam_acceso_habilitado()`.
- El tenant se deriva desde `servicios.id`; el cliente no decide la organización del servicio.
- `p_integrante_id` identifica el perfil seleccionado. El servidor valida membresía activa exacta para `auth.uid()` y organización del servicio.
- Se valida que el perfil pertenezca a la sede del servicio.
- Los roles se obtienen de la membresía y del perfil en base de datos, nunca de un parámetro `p_rol_acceso` enviado por el cliente.
- Se usan IDs de integrantes en las asignaciones; nombres solo para presentación.
- Toda RPC pública tiene ACL mínima y no expone helpers privados.
- No se cambia ninguna RPC legacy hasta migrar frontend en un corte coordinado.

## Firmas propuestas

### `soundteam_postularse_servicio_v2(p_servicio_id bigint, p_integrante_id bigint, p_rol text)`

- Solo admite los seis roles musicales definidos en el catálogo.
- El perfil debe tener ese rol musical.
- Bloquea la fila de servicio `FOR UPDATE`.
- Para voz principal e instrumentos, el índice único parcial garantiza un único ocupante.
- Para coros, cuenta filas activas bajo el lock y valida `cupos_coros`.
- Inserta `servicio_asignaciones` con `creado_por=auth.uid()`.
- Un segundo intento del mismo perfil/rol se rechaza como duplicado.

### `soundteam_retirar_asignacion_servicio_v2(p_servicio_id bigint, p_actor_integrante_id bigint, p_objetivo_integrante_id bigint, p_rol text)`

- El actor debe ser propietario/admin o líder autorizado de la sede, según membresía del perfil actor.
- El objetivo debe tener asignación exacta en el servicio y rol solicitado.
- No se permite borrar una asignación de otro tenant ni un perfil que no pertenezca a la sede.
- El cliente no envía un nombre para identificar al objetivo.

### `soundteam_listar_asignaciones_servicio_v2(p_servicio_id bigint, p_integrante_id bigint)`

- Valida membresía del perfil y permiso de lectura del servicio.
- Devuelve IDs, rol y nombre visible del integrante; no devuelve correo, PIN ni datos Auth.
- El perfil debe tener acceso al servicio según matriz de producto: gestión de sede o participación efectiva.
- La lectura se protege también por RLS; no es suficiente con ocultar datos en App.js.

### `soundteam_puede_editar_setlist_v2(p_servicio_id bigint, p_integrante_id bigint)`

La lógica debe residir dentro de la RPC que modifica el setlist; no usar un booleano de UI como autorización.

Permiso positivo si:
1. propietario/admin activo de esa organización;
2. líder activo de la sede del servicio;
3. voz principal asignada a ese servicio;
4. integrante con asignación efectiva a un rol instrumental permitido para editar.

Tener `piano`, `guitarra`, `bajo` o `bateria` en `roles_musicales` sin estar asignado al servicio no concede permiso.

### `soundteam_actualizar_servicio_asignado_v2(p_servicio_id bigint, p_integrante_id bigint, p_observaciones text, p_setlist jsonb)`

- Revalida el permiso anterior dentro de la misma transacción.
- Valida que `p_setlist` sea array JSON.
- Impone límite de tamaño y de elementos una vez definido el máximo de producto.
- Actualiza solo el servicio derivado del tenant validado.
- No acepta cambiar organización, sede, fecha, cupos o asignaciones desde esta RPC.

### `soundteam_actualizar_orden_bloques_v2(p_servicio_id bigint, p_integrante_id bigint, p_orden text)`

- Reutiliza exactamente la regla de edición de setlist.
- Solo acepta `lenta-rapida` o `rapida-lenta`.
- No confía en que el perfil tenga algún instrumento; verifica asignación real.

## Chat: permisos separados

No implementar una sola función genérica como permiso total. Separar:
- lectura de mensajes del servicio;
- publicación de mensaje por perfil participante o gestor;
- edición de mensaje propio por autor y perfil;
- eliminación de mensaje propio;
- moderación/eliminación ajena por administrador/líder con alcance de sede.

Cada operación valida que el mensaje pertenece al servicio, el servicio al tenant y el perfil actor a la cuenta Auth. No aceptar `organizacion_id` enviado por cliente como autoridad. La autorización de editar/borrar debe verificar `mensajes.user_id` o el nuevo identificador de perfil autor, según el esquema final; preservar autoría histórica.

## Concurrencia y errores

- Postulación y retiro bloquean el servicio para serializar cupos y ocupación.
- Constraints son la última barrera para puestos exclusivos y duplicados.
- Errores de constraint se traducen a mensajes claros, sin filtrar SQL ni nombres internos.
- No realizar dos llamadas separadas para validar permiso y mutar: ambas acciones deben estar en la misma RPC/transacción.
- No sumar permisos de varios perfiles de la cuenta. Solo cuenta el perfil pasado y validado.

## Regresión obligatoria

- Un usuario con perfil líder y perfil miembro: el perfil miembro no hereda permisos de líder.
- Un instrumentista no asignado al servicio no edita setlist ni orden.
- Un perfil con rol musical distinto no puede postularse a un puesto que no tiene.
- Dos postulaciones simultáneas al mismo puesto: solo una tiene éxito.
- Dos postulaciones simultáneas a último cupo de coros: solo una tiene éxito.
- Retiro requiere actor autorizado y objetivo exacto.
- IDs de otro tenant o sede se rechazan aunque sean conocidos.
- El participante puede leer chat, pero no editar mensajes ajenos.
- Cambiar el perfil activo no conserva permisos del perfil anterior.

## Dependencias

1. Baseline local completo.
2. Modelo tenant y FK compuestas aplicadas en base local.
3. Tabla de asignaciones aplicada en local.
4. Helpers privados de validación perfil/tenant/sede.
5. Policies RLS y grants revisados.
6. Pruebas de concurrencia y regresión.
7. Adaptación frontend y cambio coordinado.

No aplicar en producción ni staging. No tocar las RPC legacy hasta completar todo el orden.
