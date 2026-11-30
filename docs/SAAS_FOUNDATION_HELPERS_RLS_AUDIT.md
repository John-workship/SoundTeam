# Auditoría de fundación tenant, helpers y brecha RLS

Fecha: 2026-11-28
Rama: `saas-multiiglesia`
Tipo: revisión estática de los borradores existentes. No es prueba PostgreSQL ni aprobación de migración.

## Dictamen

Los drafts todavía no forman un aislamiento SaaS seguro. Hay tres problemas de arquitectura que deben corregirse antes de convertirlos en migraciones:

1. La fundación genérica mezcla DDL multi-tenant con el bootstrap específico de IPUC M3 y backfill de datos reales.
2. Los helpers de autorización agregan permisos de varios perfiles de una misma cuenta y exponen funciones SECURITY DEFINER en `public` a `authenticated`.
3. Las RPC tenant-aware aún resuelven un único perfil automáticamente, usan nombres/JSON para asignaciones y no sustituyen las policies RLS históricas.

No se modificaron los SQL drafts para evitar corregirlos sin baseline local.

## A. Fundación tenant: separar plataforma y bootstrap

Archivo revisado: `20261128150000_saas_tenant_foundation_draft.sql`.

### Hallazgos

- El DDL genérico crea `organizaciones`, `sedes`, `organizacion_miembros` y `administradores_plataforma`, pero en el mismo archivo siembra `IPUC M3`, crea sedes desde datos existentes, asigna todas las filas actuales a ese tenant y crea membresías desde `integrantes.user_id`.
- `ON CONFLICT (slug) DO UPDATE SET nombre = excluded.nombre` puede renombrar silenciosamente una organización preexistente con slug `ipuc-m3`. El comportamiento correcto es detener el bootstrap y requerir reconciliación explícita; jamás modificar el nombre de un tenant preexistente por conflicto.
- El backfill actual asigna todo integrante/servicio/repertorio sin `organizacion_id` al tenant IPUC M3. No hay un gate previo que demuestre que todas esas filas pertenecen realmente a esa iglesia.
- Los mensajes se asignan solo cuando encuentran un servicio padre. Los mensajes huérfanos quedan NULL, lo cual es correcto como fail-closed, pero deben producir un reporte de pendientes.
- La tabla de membresías inicial crea filas solo para `user_id` no nulo, pero no comprueba conflictos previos Auth/perfil/tenant más allá de `ON CONFLICT (organizacion_id, integrante_id) DO NOTHING`. Se necesita diagnóstico explícito; DO NOTHING no puede ocultar una colisión de cuenta o rol.
- Se agrega `organizacion_id` nullable sin definir aún estrategia para tablas históricas, referencias cruzadas, policies y escrituras durante el periodo de transición.

### Diseño requerido

Separar en tres unidades:

1. **Fundación genérica**: solo DDL, constraints iniciales, índices, RLS cerrada, ACL cerrada. No conoce IPUC M3, slugs, usuarios, sedes históricas ni datos.
2. **Bootstrap de tenant piloto**: procedimiento explícito, idempotente solo si el tenant y todas sus relaciones coinciden exactamente; si hay conflicto, aborta sin renombrar ni reasignar.
3. **Backfill de datos**: diagnóstico previo y asignación por lote con manifiesto de conteos, huérfanos, sedes desconocidas y conflictos de membresía. Cada fila debe tener una justificación inequívoca de pertenencia.

No ejecutar bootstrap de piloto hasta revisar y aprobar un manifiesto de clasificación. El piloto no debe convertirse en valor fijo del producto.

## B. Helpers de autorización: permisos agregados y exposición

Archivo revisado: `20261128170000_tenant_authorization_helpers_draft.sql`.

### Hallazgos

- `soundteam_es_miembro_organizacion(p_organizacion_id)` devuelve true si existe cualquier membresía activa del Auth user en esa organización. No recibe perfil actor y no permite demostrar qué perfil se seleccionó.
- `soundteam_puede_ver_sede` y `soundteam_puede_gestionar_sede` usan `EXISTS` sobre todas las membresías de la cuenta. Una cuenta con un perfil miembro y otro perfil admin/líder puede heredar el permiso del otro perfil.
- `soundteam_es_admin_plataforma()` se usa como OR de autorización en helpers ordinarios. El administrador de plataforma obtiene acceso transversal a sedes/servicios/chat. Esto contradice el principio de que soporte de plataforma no debe equivaler a una membresía de iglesia. Si existe soporte excepcional, requiere RPC separada, alcance mínimo, motivo y auditoría.
- Las funciones se crean en `public`, son SECURITY DEFINER y reciben EXECUTE de `authenticated`. Revocar PUBLIC/anon no las vuelve privadas: authenticated sigue pudiendo invocarlas directamente mediante PostgREST.
- El helper de acceso al servicio usa la autorización general de sede, no la asignación efectiva al servicio ni las reglas de participante de chat.
- El draft deja explícitamente las policies fuera de alcance. Por tanto, aunque estos helpers fueran correctos, no implementarían aislamiento RLS por sí solos.

### Corrección arquitectónica

- Los helpers de bajo nivel deben residir en un esquema interno no expuesto por PostgREST y no recibir EXECUTE de roles API.
- Las funciones públicas deben ser wrappers mínimos con firma versionada y perfil actor explícito.
- Cada wrapper debe validar Auth + perfil actor + tenant derivado del recurso + estado + alcance + permiso específico.
- No usar consultas `EXISTS` sobre todas las membresías para decidir autoridad.
- Las funciones de soporte de plataforma deben estar separadas del flujo ordinario de iglesia.
- Mantener RLS habilitada y cerrar privilegios directos de tablas internas; SECURITY DEFINER no debe ser un atajo de autorización.

## C. RPC de reemplazo: todavía no son multiperfil ni por IDs

Archivo revisado: `20261128190000_tenant_rpc_trigger_replacements_draft.sql`.

### Hallazgos

- `soundteam_tenant_perfil_usuario(p_organizacion_id)` rechaza más de un perfil en la organización en lugar de recibir el perfil seleccionado. Esto bloquea el requisito multiperfil y no satisface el contrato unificado.
- `postularse_servicio(p_servicio_id, p_rol)` no recibe perfil actor explícito; resuelve el perfil por organización y modifica JSON por nombre.
- `retirar_postulacion_servicio` recibe nombre de integrante, no ID. La unicidad de nombre dentro de sede es una mitigación temporal, no identidad robusta.
- La función de participante de chat compara nombre del integrante con JSON `voces`/`instrumentos`; un conteo único de nombre no reemplaza una asignación relacional por ID.
- `soundteam_actualizar_orden_bloques` concede permiso si el perfil tiene cualquier rol instrumental en catálogo o es voz principal, sin demostrar asignación efectiva a ese servicio.
- `soundteam_actualizar_servicio_asignado` usa el mismo criterio amplio de catálogo instrumental y no requiere que el actor sea el responsable asignado de ese servicio.
- Las mutaciones no guardan de forma consistente `actor_integrante_id` y Auth user como auditoría conjunta.
- El draft conserva nombres de RPC legacy y no ofrece una transición de firmas coordinada con el cliente.

### Corrección requerida

No promover estas funciones a producción ni tratarlas como v2. La siguiente versión debe:
- recibir `p_actor_integrante_id bigint` en cada mutación ordinaria;
- validar vínculo exacto con `auth.uid()` y tenant del recurso;
- usar IDs de asignación e integrante para postular/retirar/participar;
- comprobar la asignación efectiva al servicio para editar setlist/orden;
- guardar actor perfil + Auth user;
- conservar wrappers legacy únicamente durante una transición probada y sin permitir rutas menos restrictivas.

## D. RLS: brecha de implementación

La revisión de los ocho drafts confirma que no existe migración completa de policies para `integrantes`, `servicios`, `repertorio` y `mensajes`. La matriz RLS es un diseño, no una implementación.

La futura migración debe reemplazar políticas antiguas en una operación controlada; no basta con añadir políticas nuevas, porque PostgreSQL combina policies permisivas con OR. Dejar una policy histórica permisiva puede neutralizar el aislamiento nuevo.

Antes de reemplazar policies:
1. Inventariar nombre, comando, roles, USING y WITH CHECK de cada policy.
2. Construir matriz exacta SELECT/INSERT/UPDATE/DELETE.
3. Verificar grants de tabla y secuencia además de RLS.
4. Preparar el cambio transaccional que retire/reemplace las policies históricas.
5. Probar dos tenants con la misma clave de sede, IDs conocidos, perfiles múltiples, usuarios suspendidos y llamadas RPC directas.
6. Probar regresión de todas las operaciones del producto dentro del tenant.

No usar admin de plataforma como bypass global de RLS para operaciones ordinarias. El acceso de soporte debe diseñarse aparte.

## E. Orden de trabajo actualizado

1. Obtener baseline local fiel del esquema vigente (estructura, funciones, triggers, policies, grants, roles, extensiones y buckets).
2. Separar la fundación genérica del bootstrap piloto y del backfill.
3. Rediseñar helpers internos y wrappers v2 con perfil actor explícito.
4. Terminar asignaciones normalizadas por ID y contrato de chat/setlist.
5. Diseñar y redactar la migración RLS completa, incluyendo grants.
6. Ejecutar primero en Supabase local desechable con fixtures Alfa/Beta.
7. Validar rollback, concurrencia y regresión antes de cualquier propuesta de despliegue.

## Límites

Este documento es una auditoría estática. No se ejecutó SQL, no se creó baseline local, no se cambiaron policies, grants, triggers, Auth, Storage, cron, datos ni frontend. No se tocó Supabase remoto, producción o Vercel. Sin pagos ni servicios nuevos.
