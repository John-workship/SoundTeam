# Auditoría de SECURITY DEFINER, propietarios y ACL — SaaS multiiglesia

Fecha: 2026-11-28
Rama: `saas-multiiglesia`
Estado: análisis estático de los borradores y evidencia de catálogo ya documentada. No certifica ACL efectiva en PostgreSQL.

## Dictamen

Los borradores fijan `search_path = ''` y revocan parte de los permisos, pero **no están listos para ejecución**. No hay todavía una matriz completa por función que certifique propietario, privilegios efectivos, esquema expuesto, dependencias y llamadas permitidas.

Una función `SECURITY DEFINER` ejecuta con los privilegios de su propietario. Por eso, un `GRANT EXECUTE` a `authenticated` convierte la función en una API privilegiada: la función debe validar por sí misma identidad, perfil actor, tenant, recurso, estado y acceso temporal. RLS no debe tratarse como sustituto de esa validación.

## Hallazgos confirmados en los borradores

### A-01 — Helpers de autorización publicados como RPC

Archivo: `20261128170000_tenant_authorization_helpers_draft.sql`

Se crean en `public` y se concede EXECUTE a `authenticated`:
- `soundteam_es_admin_plataforma()`
- `soundteam_es_miembro_organizacion(uuid)`
- `soundteam_puede_ver_sede(uuid,text)`
- `soundteam_puede_gestionar_sede(uuid,text)`
- `soundteam_puede_acceder_servicio_tenant(bigint)`

Consecuencia: además de ser llamadas internas por policies/RPC, quedan invocables directamente desde el cliente si el esquema public está expuesto por PostgREST. Las funciones booleanas permiten consultar existencia de membresía, acceso o privilegios como oráculo. La exposición directa no es necesaria para el cliente.

**Corrección:** trasladar los helpers internos a `private` o esquema no expuesto. Mantener en `public` únicamente RPC de producto indispensables. Si una policy necesita helper, comprobar que el rol propietario y la ACL permitan la llamada sin dar EXECUTE a roles API. No asumir que el nombre del esquema impide exposición: revisar configuración real de esquemas expuestos.

### A-02 — Los helpers públicos no validan el perfil actor seleccionado

Los helpers anteriores consultan cualquier membresía activa de `auth.uid()` y no reciben `p_integrante_id`. Los perfiles con distintos roles quedan agregados.

**Corrección:** no reutilizar estas firmas para autorizar operaciones SaaS. Las RPC públicas deben recibir `p_actor_integrante_id` y validar exactamente ese perfil. Las funciones privadas deben exigir el perfil explícito; nunca buscar “cualquier perfil” del usuario.

### A-03 — Bypass de administrador de plataforma

Los helpers de lectura/gestión y acceso al servicio retornan verdadero para administrador de plataforma sin contexto de soporte. Esto concede acceso ordinario global a iglesias.

**Corrección:** eliminar ese bypass de funciones ordinarias. La asistencia de plataforma, si se aprueba, debe tener una RPC separada, motivo obligatorio, alcance temporal/restringido y registro de auditoría. No debe reutilizarse desde policies generales.

### A-04 — El helper privado de perfil no tiene todavía una ruta de llamada probada

Archivo: `20261128213000_selected_profile_authorization_helpers_draft.sql`

Las funciones privadas revocan EXECUTE de PUBLIC/anon/authenticated, lo cual es correcto como intención. Pero no hay prueba de que el propietario de cada wrapper público tenga permiso efectivo para ejecutarlas, ni de que todos los wrappers las invoquen.

Además, `private.soundteam_perfil_puede_gestionar_sede(...)` comprueba rol/sede, pero no llama internamente a `private.soundteam_exigir_perfil_activo(...)`. Un wrapper que llame solo al helper booleano podría omitir el control de contraseña temporal.

**Corrección:** escoger un propietario controlado para helpers y wrappers; confirmar propiedad y privilegios en staging. Cada wrapper debe ejecutar primero el gate de sesión/contraseña temporal/perfil activo y luego validar el permiso exacto. No confiar en que otro callsite ya lo hizo.

### A-05 — Resolver automático de perfil único

Archivo: `20261128190000_tenant_rpc_trigger_replacements_draft.sql`

`soundteam_tenant_perfil_usuario(organizacion_id)` busca las membresías de la cuenta y rechaza si hay más de una. Esto evita seleccionar arbitrariamente, pero no cumple el producto multiperfil: no permite al usuario escoger entre perfiles dentro de la misma organización. Las RPC que lo invocan no aceptan el perfil actor.

**Corrección:** reemplazar por firmas versionadas con `p_actor_integrante_id`. Validar pertenencia exacta, no resolver por cuenta. El perfil elegido debe ser comprobado en servidor en cada RPC; el frontend no es autoridad.

### A-06 — Funciones de invitación tienen ACL de cliente, pero autorización incompleta

Archivo: `20261128200000_organization_invitations_draft.sql`

`soundteam_crear_invitacion`, `soundteam_aceptar_invitacion` y `soundteam_revocar_invitacion` conceden EXECUTE a authenticated. Esto puede ser correcto para RPC públicas solo después de cerrar los defectos de autorización:
- crear/revocar no reciben perfil actor;
- aceptarla actualiza `integrantes.user_id` bajo un propietario privilegiado y depende del trigger histórico;
- el token en claro se devuelve al cliente administrador una vez y no hay canal de entrega controlado;
- la función de expiración queda reservada a service_role, pero aún requiere definir el job confiable y su operación;
- deben confirmarse owner, ACL efectiva, exposición y límites de invocación.

**Corrección:** conservar aceptación como RPC autenticada solo después de pruebas transaccionales. Crear/revocar deben recibir actor explícito. El token solo debe salir por un canal de entrega aprobado, nunca en logs ni listados. La expiración debe ejecutarse desde un proceso de confianza con permisos mínimos.

### A-07 — SECURITY DEFINER puede pasar el trigger histórico

La evidencia de producción documenta que `soundteam_proteger_integrantes()` permite cambios completos cuando `current_user` es `postgres` o `service_role`. Una RPC privilegiada que actualiza `integrantes.user_id` puede atravesar esa excepción según el propietario/rol efectivo.

**Corrección:** no depender del trigger como autorización de la RPC. Validar internamente invitación, perfil objetivo, organización, correo confirmado, estado y vínculo previo. Confirmar propietario real de la función y probar el comportamiento del trigger con los mismos roles en staging. No ampliar la excepción del trigger.

## Riesgos de ACL en producción que deben verificarse antes de migrar

La inspección histórica encontró RPC de negocio con EXECUTE para `authenticated` y `service_role`. Esto no demuestra por sí solo que estén mal configuradas, pero cada una debe tener una justificación explícita.

Para cada función real y cada firma exacta se debe registrar:
1. `proowner` y si el propietario es superusuario o rol privilegiado;
2. `prosecdef`, `proconfig` y `search_path`;
3. ACL explícita y efectiva para PUBLIC, anon, authenticated, service_role y roles heredados;
4. `USAGE` de esquema y exposición PostgREST;
5. si el cliente realmente necesita EXECUTE;
6. tablas y columnas que modifica;
7. validación de `auth.uid()`, perfil actor, tenant, estado y contraseña temporal;
8. funciones anidadas y permisos requeridos entre propietarios;
9. si una policy RLS llama a esa función y bajo qué rol/contexto;
10. resultado de pruebas positivas, negativas y cross-tenant.

No asumir que `REVOKE ... FROM PUBLIC` elimina grants explícitos a roles, privilegios heredados o permisos de propietario. Tampoco asumir que revocar EXECUTE a authenticated es seguro si una policy o RPC todavía necesita invocar la función.

## Clasificación de exposición recomendada

| Clase | Ubicación | EXECUTE cliente | Uso |
|---|---|---|---|
| Helper interno | `private` no expuesto | No | Funciones llamadas por wrappers/policies bajo privilegio controlado |
| RPC de producto | `public` expuesto | Solo authenticated cuando sea necesario | Acciones explícitas de usuario con validación completa |
| Proceso programado | esquema no expuesto si es posible | Solo rol de proceso mínimo | Cron/limpieza/mantenimiento |
| Soporte plataforma | RPC separada y auditada | No para usuarios ordinarios | Operación excepcional, alcance acotado |

## Próxima puerta técnica

Antes de modificar ACL o propietarios:
1. reconstruir baseline local fiel;
2. ejecutar consulta de catálogo por firma exacta para owner, SECURITY DEFINER, config y ACL;
3. comprobar esquemas expuestos y permisos USAGE;
4. definir propietarios controlados para helpers privados y wrappers;
5. corregir contratos de perfil actor e invitaciones;
6. probar llamadas desde authenticated, anon, service_role y propietario de función;
7. comprobar RLS con dos tenants y sede homónima;
8. documentar grants mínimos y rollback.

## Límite y protección de producción

Esta auditoría no ejecuta ni recomienda ejecutar `ALTER OWNER`, `GRANT`, `REVOKE`, `CREATE POLICY`, `DROP POLICY` o migraciones en el proyecto remoto. No se modificaron funciones, owners, ACL, policies ni datos. Los borradores permanecen aislados con `ROLLBACK;`.
