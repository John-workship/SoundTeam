# Revisión del trigger de integrantes y transición de login multiperfil

Fecha: 2026-11-28
Rama: `saas-multiiglesia`
Estado: análisis estático de evidencia ya documentada; no se ejecutó trigger ni se cambió SQL.

## Dictamen

El trigger histórico `soundteam_proteger_integrantes()` es un control de integridad importante y debe conservarse durante la transición. No es, por sí solo, la autoridad final de las RPC SaaS: la evidencia de producción indica que permite cambios amplios cuando `current_user` es `postgres` o `service_role`, y también contempla una excepción para administrador global. Una función `SECURITY DEFINER` puede operar bajo un propietario privilegiado y atravesar esas ramas. Por tanto, la aceptación de invitación debe demostrar autorización completa dentro de su propia transacción.

## 1. Comportamiento histórico conocido

Según `docs/SAAS_PRODUCTION_FUNCTIONS_READONLY_ADDENDUM.md`:

- Aplica el gate de contraseña temporal cuando existe sesión Auth.
- Permite operación completa si `current_user` es `postgres` o `service_role`.
- Permite operación completa al administrador global histórico.
- En INSERT realizado por líder, fuerza `rol_acceso='miembro'`, `user_id=NULL` y `pin=NULL`.
- En UPDATE de líder, exige gestión de la sede anterior y bloquea cambios de rol, `user_id`, sede y PIN.
- Si el perfil ya está vinculado, también bloquea cambiar su correo.

No se debe desactivar el trigger, eliminar controles ni ampliar sus excepciones para hacer funcionar el flujo de invitaciones.

## 2. Bloqueadores del draft actual

El borrador `20261128200000_organization_invitations_draft.sql` sigue sin ser apto:

1. La aceptación no comprueba `ROW_COUNT = 1` después de actualizar `integrantes.user_id`. Debe exigir exactamente una fila antes de crear membresía y consumir invitación.
2. El propietario real de la RPC no está probado. El comportamiento del trigger cambia según `current_user`; hay que probar con el mismo owner efectivo que tendrá el wrapper.
3. El draft no registra perfil actor para crear/revocar; permite sumar autoridad de varios perfiles de la misma cuenta.
4. Crear/revocar conserva bypass de admin plataforma, incompatible con la matriz ordinaria de permisos.
5. Los metadatos de auditoría de aceptación/revocación permiten pares parciales de NULL.
6. No revoca expresamente todos los privilegios directos de la tabla interna a roles API.
7. El token en claro se devuelve al cliente sin canal de entrega aprobado. El flujo debe permanecer deshabilitado en producto hasta resolverlo.

No se cambió el SQL porque depende de baseline local, propietarios y grants efectivos aún no comprobados.

## 3. Diseño de aceptación segura

La futura RPC versionada de aceptación debe:

1. Exigir `auth.uid()`, acceso temporal habilitado y email Auth confirmado.
2. Normalizar el email confirmado y compararlo exactamente con el destinatario de la invitación.
3. Calcular hash del token en servidor; nunca almacenar token claro.
4. Bloquear invitación y perfil con `FOR UPDATE`.
5. Exigir invitación pendiente, no expirada, organización activa y perfil destino no vinculado a otra cuenta.
6. Actualizar `integrantes.user_id` bajo una condición que impida sobrescribir un vínculo distinto.
7. Capturar `ROW_COUNT` y exigir exactamente uno.
8. Crear o confirmar una sola membresía correspondiente al par organización/perfil/cuenta.
9. Marcar invitación aceptada solo después de las comprobaciones anteriores.
10. Mantener todo en una transacción; cualquier fallo revierte vínculo, membresía y consumo de token.

La aceptación no recibe `p_actor_integrante_id`: el destinatario aún no posee una membresía activa del perfil invitado. La invitación y el perfil destino son el contexto autorizado; la identidad que acepta sigue siendo exclusivamente `auth.uid()`.

## 4. Login y claim automático

La función histórica `claim_soundteam_profile()` vincula todas las filas con email normalizado coincidente que estén libres o ya vinculadas a la cuenta. No es compatible con selección explícita ni con invitaciones por perfil concreto.

Regla de transición:

- No llamar al claim automático en el nuevo flujo de login.
- No revocar ni reemplazar la función en producción hasta que exista listado de perfiles v2, selector funcional, aceptación de invitaciones probada y migración de callsites coordinada.
- El login debe listar cero, uno o varios perfiles sin modificar filas.
- El usuario elige organización/perfil; cada RPC posterior revalida la membresía exacta en servidor.
- No usar `maybeSingle()`, `LIMIT 1` ni coincidencia de correo como resolución de identidad de negocio.
- Una cuenta puede tener perfiles en distintas organizaciones y varios perfiles dentro de una organización, sin sumar permisos.

## 5. Pruebas requeridas en Supabase local desechable

### Trigger / aceptación
- Aceptación válida con usuario Auth confirmado.
- Email incorrecto/no confirmado, token incorrecto, vencido, revocado y usado: rechazo sin mutación parcial.
- Perfil libre, perfil ya vinculado al mismo usuario y perfil vinculado a otra cuenta.
- UPDATE afectando cero filas: rollback total.
- Dos aceptaciones concurrentes del mismo token: exactamente una exitosa.
- Verificar trigger con owner real de wrapper y demostrar que la RPC valida por sí misma aunque el trigger permita al owner privilegiado.
- Confirmar que INSERT/UPDATE ordinarios de líder siguen bloqueando elevación de rol, cambio de sede, PIN y reasignación de Auth.

### Login / multiperfil
- Usuario sin perfiles: listado vacío, no se crea ni vincula perfil.
- Usuario con un perfil: se lista, sin mutación.
- Usuario con varios perfiles en una organización: se listan todos y se selecciona uno.
- Usuario con perfiles en dos tenants: cada perfil muestra solo su alcance.
- Perfil suspendido o membresía revocada: no aparece como activo y las RPC lo rechazan.
- Cambiar de perfil limpia contexto/caché del anterior.

## 6. Secuencia segura

1. Obtener baseline local fiel y reproducible.
2. Aplicar fundación tenant solo en base local desechable.
3. Probar constraints/FKs y trigger histórico sin cambiarlo.
4. Implementar wrappers privados/públicos v2 con owner y ACL controlados.
5. Implementar aceptación y pruebas de trigger/rowcount/concurrencia.
6. Implementar listado de perfiles v2 y selector.
7. Migrar frontend y retirar claim automático en un único corte probado.
8. Solo tras pruebas, preparar migración de producción y solicitar autorización explícita.

## 7. Estado y límites

No se modificó el trigger, la función claim, App.js ni ningún draft SQL. No se ejecutó SQL en Supabase remoto ni local. No se tocó Auth, Storage, RLS, cron, datos, Vercel o producción. Sin pagos ni servicios nuevos.
