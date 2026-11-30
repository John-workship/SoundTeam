# Contrato unificado de actor y autorización por perfil

Fecha: 2026-11-28
Rama: `saas-multiiglesia`
Estado: especificación obligatoria para revisar los drafts; no implementada.

## 1. Identidad de una operación

Toda operación protegida tiene dos identidades distintas:

- **Cuenta autenticada:** `auth.uid()`. Se obtiene exclusivamente del contexto Auth del servidor.
- **Perfil actor:** `p_actor_integrante_id bigint`. Identifica la membresía/perfil concreto que la persona eligió para actuar.

La cuenta prueba quién inició sesión; el perfil actor determina con qué autoridad de organización/sede/servicio actúa. Ningún rol, email, organización, sede o UUID de usuario enviado por el cliente sustituye esas validaciones.

El tipo `bigint` del perfil corresponde al esquema observado de `public.integrantes.id`. El tenant es UUID en el modelo SaaS. Las operaciones que actúan sobre un servicio derivan organización y sede desde la fila del servicio, no desde parámetros de cliente.

## 2. Validación común obligatoria

Cada wrapper público debe, dentro de la misma transacción que realiza la mutación:

1. Exigir `auth.uid()` no nulo.
2. Exigir `public.soundteam_acceso_habilitado()`.
3. Cargar y bloquear el recurso objetivo cuando la operación requiera serialización.
4. Derivar organización y sede desde el recurso.
5. Validar que el perfil actor:
   - pertenece a la organización derivada;
   - tiene membresía activa para la misma organización y perfil;
   - está vinculado a `auth.uid()`;
   - pertenece a una organización activa;
   - no está suspendido y cumple las reglas de sede.
6. Evaluar el permiso del rol de esa membresía concreta y el alcance del recurso.
7. Ejecutar la mutación y guardar actor + cuenta en la misma transacción.

No se permite buscar «alguna membresía admin» de `auth.uid()`, sumar roles de perfiles, ni elegir un perfil único automáticamente. Un actor nulo, ambiguo, inactivo o ajeno siempre falla cerrado.

## 3. Auditoría mínima

Para cada mutación de negocio que requiera trazabilidad, conservar ambos campos:

- `actor_integrante_id bigint NOT NULL`: perfil concreto que autorizó la operación.
- `creado_por uuid NOT NULL` (o equivalente): cuenta Auth que ejecutó la operación, derivada del servidor.

Los dos deben ser consistentes: el perfil actor debe estar vinculado a la cuenta Auth actual en la organización del recurso. Una FK tenant-aware garantiza pertenencia al tenant, pero **no** demuestra por sí sola que el perfil pertenece a `auth.uid()`; esa comprobación corresponde al wrapper.

Para cambios posteriores, usar columnas explícitas `actualizado_por` + `actor_actualizador_integrante_id` y timestamp, o una tabla de auditoría append-only si se necesita historial completo. No sobrescribir el único dato de creación para simular historial.

## 4. Aplicación por dominio

### Invitaciones

- Crear: firma propuesta `soundteam_crear_invitacion_v2(p_actor_integrante_id bigint, p_integrante_id bigint, p_email text)`.
- Revocar: firma propuesta `soundteam_revocar_invitacion_v2(p_actor_integrante_id bigint, p_invitacion_id uuid)`.
- La organización se deriva del perfil objetivo al crear y de la invitación bloqueada al revocar.
- Validar al actor exacto como propietario/admin activo; líder y miembro no reciben ese permiso por defecto.
- Guardar `created_by = auth.uid()` y `created_by_integrante_id = p_actor_integrante_id`; en revocación, guardar ambos equivalentes.
- El bypass de admin de plataforma no forma parte de estas rutas. Soporte de plataforma, si se diseña, será una RPC distinta, con alcance mínimo y auditoría separada.
- Aceptar invitación no necesita un perfil actor preexistente: el destinatario aún no tiene membresía. El actor es el usuario Auth que acepta; la invitación y perfil destino quedan como referencia del recurso. Se debe exigir email Auth confirmado y coincidente.
- Después del UPDATE de `integrantes.user_id`, exigir `ROW_COUNT = 1` antes de insertar membresía o consumir token.
- Corregir constraints para que los pares de auditoría de aceptación/revocación estén ambos NULL o ambos NOT NULL según estado.

### Asignaciones musicales

- `actor_integrante_id` identifica quién asigna o retira; `creado_por` identifica la cuenta.
- La FK compuesta tenant-aware evita referencias cruzadas, pero el wrapper también valida que actor pertenece a Auth y tiene permiso de gestionar ese servicio.
- La auto-postulación debe usar el perfil objetivo como actor solo cuando la operación es realmente propia; no debe permitir que el cliente asigne a terceros mediante esa ruta.
- Para retirar a otra persona, actor y objetivo son parámetros separados y ambos se validan contra el servicio.
- Los cupos y puestos exclusivos se protegen con lock y constraints, no solo con comprobaciones previas.

### Chat, setlist, repertorio y servicios

- Todas las mutaciones reciben el perfil actor explícito.
- El tenant/sede se deriva del mensaje, servicio o recurso existente.
- La autoría histórica de mensajes no se reescribe. Para mensajes nuevos, guardar perfil autor y cuenta Auth; edición/eliminación propia compara ambos.
- Permisos de setlist y orden se evalúan por actor y asignación efectiva al servicio, no por catálogo de roles musicales.

## 5. Diferencia entre helpers y wrappers

- Los helpers de `private` son internos y no reciben grants de `anon` ni `authenticated`.
- Cada wrapper público expuesto por PostgREST valida el actor y el recurso; no delega la decisión a un booleano calculado por el frontend.
- `SECURITY DEFINER` no implica confianza automática: owner, search_path vacío, referencias calificadas, ACL efectiva, exposición PostgREST y privilegios heredados deben auditarse.
- Los wrappers deben ser pequeños, con firmas versionadas `_v2`; no reemplazar RPC legacy hasta migración coordinada de clientes y pruebas.

## 6. Invariantes de regresión

1. Una cuenta con perfil admin y perfil miembro no puede usar el ID del perfil miembro para ejecutar una acción admin.
2. Un perfil de otra organización o sede no autoriza la operación aunque la cuenta tenga otro perfil válido.
3. Un perfil suspendido, una organización suspendida o una contraseña temporal pendiente bloquean la operación.
4. El actor guardado pertenece a la misma cuenta Auth y al tenant del recurso.
5. El cliente no puede falsificar `creado_por`, rol, tenant ni sede.
6. Crear/revocar invitaciones no admite autorización por membresía alternativa ni por admin de plataforma.
7. Las mutaciones concurrentes preservan unicidad y cupos.
8. Ningún helper interno queda ejecutable por roles API.

## 7. Gates antes de editar los drafts SQL

- Baseline local reproducible y exacto.
- Tipos, constraints, índices, triggers y owners confirmados contra ese baseline.
- Contratos de invitaciones, asignaciones, chat y servicios alineados con este documento.
- Revisión de ACL efectiva, schema USAGE, exposición PostgREST y grants por defecto.
- Pruebas SQL de permisos negativos, tenant cruzado, perfil múltiple, trigger y concurrencia.
- Revisión estática final y rollback probado en Supabase local desechable.

Este documento no autoriza ni ejecuta SQL. No modifica producción, Supabase remoto, Auth, Storage, RLS, cron, frontend ni despliegues.
