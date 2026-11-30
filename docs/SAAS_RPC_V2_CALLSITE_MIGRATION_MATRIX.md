# Matriz de migración de callsites a RPC y contexto SaaS v2

Fecha: 2026-11-28
Estado: diseño estático basado en `SAAS_CODEBASE_TENANT_INVENTORY.md`; validar líneas y firmas con baseline local antes de implementar.

## Regla de contexto

La app mantiene `organizacion_id` y `integrante_id` seleccionados como contexto de interfaz. No son credenciales. Cada RPC valida en servidor el perfil seleccionado contra `auth.uid()`, estado, organización y recurso. Cuando el recurso identifica la organización (por ejemplo `servicio_id` o `mensaje_id`), el servidor deriva el tenant desde ese recurso y compara el perfil explícito. No confiar en el tenant enviado por cliente.

## RPC y lecturas de identidad

| Callsite actual | Contrato de destino | Datos de contexto | Restricción |
|---|---|---|---|
| `soundteam_listar_integrantes_visibilidad` | `soundteam_listar_integrantes_v2(p_integrante_id, p_sede_id_opcional)` | Perfil actor explícito; sede derivada/validada | No sumar membresías ni filtrar solo por nombre de sede |
| `claim_soundteam_profile` | Retirar del flujo; sustituir por `soundteam_listar_mis_perfiles_v2()` + invitación | Auth derivado server-side | Prohibido vincular por coincidencia de correo |
| SELECT `integrantes` por `user_id` + `maybeSingle()` | `soundteam_listar_mis_perfiles_v2()` | Solo Auth | Debe devolver cero, uno o varios perfiles; nunca asumir único |
| `soundteam_actualizar_perfil` | `soundteam_actualizar_perfil_v2(p_integrante_id, p_campos_permitidos)` | Actor explícito | Lista blanca de columnas; nunca user_id, PIN, rol privilegiado, tenant o sede por payload general |

## Servicios y asignaciones

| Callsite actual | Contrato de destino | Validación |
|---|---|---|
| SELECT/INSERT/UPDATE/DELETE `servicios` | RPC v2 por acción; no un CRUD genérico | Perfil, tenant, sede, rol y estado del servicio; cambios estructurales solo admin/líder |
| `postularse_servicio` | `soundteam_postularse_servicio_v2(p_servicio_id, p_integrante_id, p_rol)` | Perfil activo en tenant/sede del servicio; rol permitido; lock servicio; cupo/puesto |
| `retirar_postulacion_servicio` | `soundteam_retirar_asignacion_servicio_v2(p_servicio_id, p_actor_integrante_id, p_objetivo_integrante_id, p_rol)` | Autorretiro o administración explícita; objetivo por ID; no nombre |
| JSON `voces`/`instrumentos` | Lectura de compatibilidad solamente durante transición | No escribir dos fuentes; backfill auditado a tabla normalizada |
| `soundteam_actualizar_servicio_asignado` | `soundteam_actualizar_servicio_asignado_v2(...)` | Perfil asignado y permiso explícito para ese servicio |
| `soundteam_actualizar_orden_bloques` | `soundteam_actualizar_orden_bloques_v2(...)` | Mismo control de servicio y perfil; validar estructura del orden |

## Repertorio

Las operaciones directas actuales de SELECT/INSERT/UPDATE/DELETE deben pasar por RLS tenant-aware o RPC v2 según la complejidad de la mutación.

- Lectura: membresía activa y alcance de sede/catálogo permitido.
- Crear/editar/eliminar: administrador/líder autorizado dentro de la organización y sede correspondiente.
- La canción no se identifica por título; usar ID de fila y validar tenant.
- No aceptar `organizacion_id` ni `sede_id` de payload como prueba de autorización.
- El mismo título puede existir en Alfa y Beta sin colisión.

## Chat

| Callsite actual | Contrato de destino | Validación |
|---|---|---|
| SELECT `mensajes` por servicio | `soundteam_listar_mensajes_v2(p_servicio_id, p_integrante_id)` o RLS equivalente | Participación y perfil exacto |
| INSERT mensaje | `soundteam_publicar_mensaje_v2(p_servicio_id, p_integrante_id, p_contenido)` | Autor se deriva del perfil validado; límites de contenido |
| UPDATE mensaje | `soundteam_editar_mensaje_v2(p_mensaje_id, p_integrante_id, p_contenido)` | Autoría exacta del perfil original; ventana/estado si se define |
| DELETE mensaje | `soundteam_borrar_mensaje_v2(p_mensaje_id, p_integrante_id)` | Propio o moderador autorizado; separar ambas rutas |

La pertenencia a una iglesia o sede no equivale automáticamente a participación en todos sus chats. El servicio determina la audiencia.

## Storage

- Mantener bucket `avatars` privado y el namespace actual por UUID Auth mientras se valida compatibilidad.
- El UUID Auth identifica propietario de archivo, no el perfil musical activo.
- Al cambiar perfil no cambiar la carpeta Auth ni revelar archivos de otro usuario.
- Logos de organización son otro dominio de permisos y no deben almacenarse dentro de la ruta personal de avatar.
- Prohibido volver público el bucket como atajo.

## Controles de cliente al cambiar perfil

Al seleccionar otro perfil/organización:
1. invalidar consultas, suscripciones y cachés del perfil anterior;
2. cerrar o volver a suscribir el chat al servicio autorizado;
3. limpiar selección de servicio/canción si no pertenece al tenant nuevo;
4. volver a cargar servicios, repertorio, integrantes y asignaciones;
5. enviar el nuevo `p_integrante_id` en cada operación que actúe como perfil;
6. mostrar error cerrado si el backend devuelve perfil suspendido/no autorizado;
7. no reutilizar permisos calculados en memoria.

## Política para escrituras directas

No migrar todos los accesos directos a RPC por estética. Primero clasificarlos:
- Lecturas sencillas: pueden permanecer directas si RLS expresa la regla completa y las pruebas negativas lo demuestran.
- Escrituras simples: solo permanecerán directas si policy/trigger valida actor, perfil exacto, tenant y campos mutables.
- Operaciones transaccionales (invitaciones, asignaciones, cupos, cambios coordinados, chat con auditoría): RPC dedicada.
- Si no se puede demostrar la autorización con RLS/trigger, denegar acceso directo y usar RPC.

## Gates

- Ningún callsite viejo se elimina antes de que su reemplazo pase pruebas locales.
- No activar selector con backend legacy.
- No retirar `claim_soundteam_profile()` antes de tener invitación y listado de perfiles operativos.
- No desplegar frontend y backend en ventanas separadas que creen incompatibilidad.
- No modificar App.js hasta baseline local y contratos SQL probados.
