# Contrato de RPC para chat por servicio

Estado: borrador versionado; validación en PostgreSQL desechable pendiente.

## Frontera de confianza

El cliente envía únicamente organización, servicio, perfil actor seleccionado y texto/ID del mensaje. El servidor deriva Auth UID, nombre del autor, sede, hora y pertenencia tenant. El nombre del canal Realtime no concede acceso.

## RPC

- `soundteam_listar_mensajes_servicio_v2(p_organizacion_id, p_servicio_id, p_actor_integrante_id)`
  - Devuelve ID, autor, texto, hora, created_at, canal, editado y `es_mio`.
  - No devuelve el Auth UUID de otros participantes.
  - Requiere perfil activo del usuario y acceso al servicio dentro de su organización/sede.

- `soundteam_enviar_mensaje_servicio_v2(p_organizacion_id, p_servicio_id, p_actor_integrante_id, p_texto)`
  - Deriva nombre, Auth UID, sede y hora en servidor.
  - Rechaza texto vacío o mayor de 4000 caracteres.

- `soundteam_editar_mensaje_servicio_v2(p_organizacion_id, p_servicio_id, p_actor_integrante_id, p_mensaje_id, p_texto)`
  - Autor puede editar su propio mensaje; administrador/líder autorizado puede moderar.
  - No permite editar mensajes de otro servicio u organización.

- `soundteam_limpiar_chat_servicio_v2(p_organizacion_id, p_servicio_id, p_actor_integrante_id)`
  - Solo administrador/propietario o líder de la sede.
  - Registra actor, servicio, organización, cantidad eliminada y hora en `soundteam_chat_moderacion_audit`.

## Integración frontend pendiente

1. El estado de sesión debe mantener por separado Auth UID y `actorIntegranteId`, además de `organizacionId`.
2. Carga de mensajes usa la RPC de lectura; el UI compara `es_mio`, no `user_id`.
3. Envío/edición/limpieza usan exclusivamente las RPC versionadas.
4. Cambiar perfil limpia mensajes, servicio seleccionado, listas, cachés y suscripciones antes de recargar.
5. El canal Realtime debe filtrar por servicio y organización y su autorización debe validar la sesión/perfil en servidor. No confiar en el nombre del canal.
6. Eliminar acceso directo del cliente a `mensajes` solo en el corte coordinado de RLS, después de migrar todos los callsites.

No se ha aplicado ninguna migración en Supabase remoto ni se ha desplegado a producción.
