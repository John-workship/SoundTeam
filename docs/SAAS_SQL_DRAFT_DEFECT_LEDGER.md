# Registro de defectos concretos en borradores SQL SaaS

Fecha: 2026-11-28
Rama: `saas-multiiglesia`
Estado: inspección estática de archivos versionados; no es validación PostgreSQL.

## Alcance

Revisión directa de:
- `20261128170000_tenant_authorization_helpers_draft.sql`
- `20261128190000_tenant_rpc_trigger_replacements_draft.sql`
- `20261128200000_organization_invitations_draft.sql`
- `20261128213000_selected_profile_authorization_helpers_draft.sql`

No se modificaron los SQL. Todos permanecen como borradores aislados con `ROLLBACK;`.

## Defectos confirmados

### D-01 — Los helpers públicos de sede agregan permisos de todos los perfiles

Archivo: `20261128170000_tenant_authorization_helpers_draft.sql`

`soundteam_puede_ver_sede(org, sede)` y `soundteam_puede_gestionar_sede(org, sede)` consultan todas las filas de `organizacion_miembros` del usuario autenticado. No reciben `p_integrante_id`. Una cuenta con perfil miembro y perfil admin/líder puede obtener permisos del perfil más privilegiado aunque el frontend tenga seleccionado el perfil miembro.

**Corrección:** no usar estos helpers como autoridad de operaciones. Reemplazarlos por validadores que reciban perfil actor explícito y verifiquen Auth + perfil + tenant + sede + rol. Los wrappers públicos deben pasar el mismo ID explícito.

### D-02 — El administrador de plataforma recibe acceso global implícito

Archivo: `20261128170000_tenant_authorization_helpers_draft.sql`

Los dos helpers anteriores retornan verdadero si `soundteam_es_admin_plataforma()` es verdadero, sin un contexto de soporte separado. Esto contradice la matriz de permisos, donde el admin plataforma no obtiene acceso ordinario a recursos de iglesias.

**Corrección:** quitar el bypass de helpers de uso ordinario. Si se requiere soporte, diseñar una RPC independiente con motivo obligatorio, autorización específica, auditoría y alcance mínimo. No reutilizarla en policies comunes.

### D-03 — Helpers de autorización expuestos como RPC autenticadas

Archivo: `20261128170000_tenant_authorization_helpers_draft.sql`

Las funciones SECURITY DEFINER se crean en `public` y reciben GRANT EXECUTE a `authenticated`. Esto permite invocarlas directamente como endpoints y revela consultas de autorización que no son necesarias como API pública.

**Corrección:** mover lógica interna a `private` (u otro esquema no expuesto) y dejar solo wrappers públicos indispensables. Auditar owner, USAGE de esquema, ACL efectiva, llamadas desde policies y exposición PostgREST antes de cualquier cambio.

### D-04 — Resolver de perfil único contradice perfiles múltiples

Archivo: `20261128190000_tenant_rpc_trigger_replacements_draft.sql`

`soundteam_tenant_perfil_usuario(org)` rechaza cuando hay más de un perfil, y las RPC de negocio lo llaman en vez de recibir el perfil seleccionado. No es el contrato v2.

**Corrección:** versionar firmas de negocio con `p_integrante_id` / `p_actor_integrante_id`. El tenant se deriva del servicio/recurso y se comprueba contra el perfil explícito. No usar `LIMIT 1`, `MIN(id)` ni resolver un perfil automáticamente.

### D-05 — Participación del chat aún se decide por nombre y JSON legacy

Archivo: `20261128190000_tenant_rpc_trigger_replacements_draft.sql`

`soundteam_tenant_es_participante_servicio` obtiene un perfil único, toma su nombre y compara ese texto con `voces` e `instrumentos`. La unicidad del nombre dentro de sede reduce ambigüedad, pero no crea identidad estable y no admite el perfil seleccionado.

**Corrección:** usar asignaciones normalizadas por `integrante_id` y el perfil actor explícito. Mantener lectura legacy solo como transición controlada y no usarla como autoridad de seguridad.

### D-06 — Postulación y retiro mantienen firmas legacy

Archivo: `20261128190000_tenant_rpc_trigger_replacements_draft.sql`

`postularse_servicio(bigint,text)` no recibe perfil; `retirar_postulacion_servicio(bigint,text,text)` recibe un nombre como objetivo. Aunque bloquean el servicio con `FOR UPDATE`, no implementan el contrato de asignaciones por ID ni permiten distinguir perfiles múltiples.

**Corrección:** nuevas RPC v2 con perfil actor explícito y objetivo por ID. La postulación inserta en la tabla normalizada dentro de la transacción; la retirada identifica la asignación concreta. Mantener las firmas legacy sin uso hasta corte coordinado.

### D-07 — Instrumentistas no asignados pueden editar setlist/orden

Archivo: `20261128190000_tenant_rpc_trigger_replacements_draft.sql`

Las funciones de orden/setlist permiten el camino de instrumentista basándose en `roles_musicales` del perfil. No comprueban que el mismo perfil tenga asignación efectiva a ese servicio. Además, el resolver no es explícito.

**Corrección:** autorizar únicamente admin/líder con alcance válido, voz principal asignada o perfil con asignación autorizada a ese servicio. Verificar la fila de asignación por IDs dentro de la misma transacción.

### D-08 — Crear y revocar invitaciones pueden sumar permisos

Archivo: `20261128200000_organization_invitations_draft.sql`

Las RPC comprueban si existe cualquier membresía admin/propietario para `auth.uid()` en la organización. No reciben `p_actor_integrante_id`; el perfil miembro puede invocar la operación aprovechando otro perfil admin de la misma cuenta.

**Corrección:** ambas RPC reciben perfil actor y validan la membresía exacta, rol y estado. Crear y revocar deben aplicar la misma regla de no agregación.

### D-09 — Admin plataforma es bypass de invitación ordinaria

Archivo: `20261128200000_organization_invitations_draft.sql`

Crear/revocar permiten el acceso alternativo por `soundteam_es_admin_plataforma()`. No existe todavía una ruta de soporte separada y auditable.

**Corrección:** eliminar bypass de las RPC ordinarias. El soporte debe ser otra operación con motivo, log de auditoría, tenant explícito y permisos acotados.

### D-10 — El helper privado de gestión no aplica por sí solo el bloqueo temporal

Archivo: `20261128213000_selected_profile_authorization_helpers_draft.sql`

`private.soundteam_perfil_puede_gestionar_sede(...)` comprueba Auth/membresía/rol, pero no invoca `soundteam_acceso_habilitado()`. El helper `private.soundteam_exigir_perfil_activo` sí lo comprueba, pero el SQL no demuestra que todos los wrappers llamen a ambos en cada ruta.

**Corrección:** cada wrapper público debe ejecutar explícitamente el gate temporal y la validación del perfil exacto antes de consultar/mutar. No depender de que el frontend o una función hermana ya lo haya comprobado.

### D-11 — La aceptación de invitación no está demostrada frente al trigger histórico

Archivo: `20261128200000_organization_invitations_draft.sql`

La RPC SECURITY DEFINER actualiza `integrantes.user_id`. El borrador reconoce que depende del propietario efectivo de la función y de la excepción del trigger, pero no incluye una prueba que demuestre que solo esa vinculación está permitida.

**Corrección:** probar en DB local desechable con roles/owners reales. No debilitar el trigger ni conceder excepciones amplias a authenticated/service_role.

### D-12 — La superficie de invitación entrega token en claro a la respuesta RPC

Archivo: `20261128200000_organization_invitations_draft.sql`

La función de creación devuelve el token una vez al administrador. Es una decisión de entrega manual, no un envío seguro por sí mismo. El producto todavía no tiene un canal de entrega autenticado y auditado documentado.

**Corrección:** mantener la entrega deshabilitada hasta diseñar un canal controlado sin logs de token. No mostrar token en listados posteriores, telemetría ni errores; no afirmar que existe correo transaccional.

## Elementos positivos que se deben conservar

- Todas las funciones observadas fijan `search_path = ''`.
- Las mutaciones de servicio que ocupan puestos usan `FOR UPDATE` en el borrador actual.
- La aceptación comprueba correo Auth confirmado y destinatario normalizado.
- La expiración se maneja en función separada para no intentar persistir un UPDATE que se revertiría con una excepción.
- El helper privado revoca acceso a roles API.
- Los borradores siguen fuera de `supabase/migrations/` y con `ROLLBACK;`.

Estos puntos positivos no neutralizan los defectos anteriores.

## Puerta de corrección

No corregir a ciegas firmas ni ACL hasta disponer de baseline local. La próxima versión debe:
1. establecer nombres y firmas v2 definitivas con perfil actor;
2. eliminar los helpers públicos que agregan perfiles y el bypass plataforma;
3. adaptar invitaciones a actor explícito;
4. migrar asignaciones/participación a IDs;
5. revisar todas las rutas SECURITY DEFINER, owners y grants;
6. probar trigger, RLS, invitaciones y concurrencia en local.

No ejecutar ni promover estos borradores a migraciones. No tocar producción.
