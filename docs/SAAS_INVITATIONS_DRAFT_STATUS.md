# Estado del borrador de invitaciones

Estado: **documentado en rama de desarrollo; no ejecutado**.

Archivo SQL:
`supabase/drafts/migrations/20261128200000_organization_invitations_draft.sql`

## Incluye
- Tabla `organizacion_invitaciones` con hash único del token, vencimiento y auditoría.
- Creación de invitación por administrador de organización o administrador de plataforma.
- Token aleatorio de 32 bytes, guardado solo como SHA-256 y devuelto una sola vez.
- Aceptación con sesión Auth y comparación del correo autenticado.
- Bloqueo de fila para impedir doble aceptación concurrente.
- Revocación de invitaciones pendientes.
- RLS habilitado sin policies de acceso directo; las operaciones se plantean por RPC SECURITY DEFINER.
- Revoke de EXECUTE a PUBLIC/anon y grant a authenticated.

## Bloqueadores antes de probar
1. El índice/constraint global actual de `integrantes.user_id` debe revisarse y sustituirse de forma compatible para permitir que un mismo usuario tenga varios perfiles. No se debe borrar a ciegas.
2. Confirmar que pgcrypto está disponible en el schema `extensions` y que existen `gen_random_bytes` y `digest`.
3. Confirmar trigger `soundteam_proteger_integrantes`: debe permitir el vínculo seguro de user_id durante la aceptación y evitar que el cliente lo cambie directamente.
4. Confirmar el comportamiento real de `organizacion_miembros`, sus constraints y el tipo bigint de `integrantes.id`.
5. Revisar los valores reales de `rol_acceso` y la correspondencia con roles de membresía.
6. El borrador no envía correo. Hace falta un canal confiable de entrega que no exponga service_role ni registre el token.
7. La actualización a estado `vencida` seguida de una excepción revierte la actualización dentro de la misma transacción. Antes de producción, resolverlo con una consulta de estado efectiva o un proceso de limpieza separado.
8. Verificar todas las firmas, columnas, grants y comportamiento transaccional en un proyecto Supabase desechable.

## Riesgos conocidos / límites
- El borrador usa `integrantes.user_id` como vínculo Auth heredado. El modelo final debe permitir varios perfiles por usuario sin romper la app anterior.
- La invitación se asocia a un perfil ya creado; no crea automáticamente perfiles ni cuentas Auth.
- No hay listado de invitaciones ni UI de administración todavía.
- No reemplaza `claim_soundteam_profile()`, no modifica triggers existentes, no cambia RLS de las tablas principales y no adapta App.js.
- El token raw solo se devuelve al creador autorizado en la respuesta inicial de la RPC. La app debe evitar persistirlo en logs, analytics o almacenamiento.
- El archivo termina en `ROLLBACK` intencionalmente.

## Seguridad y ejecución
No se ha ejecutado SQL en ningún entorno. No se ha cambiado Supabase ni producción. Este archivo no debe aplicarse hasta resolver todos los bloqueadores, preparar staging desechable y completar pruebas de aceptación, revocación, expiración, correo incorrecto, doble consumo y aislamiento entre organizaciones.

## Transición de autenticación

Se añadió `docs/SAAS_AUTH_TRANSITION_PLAN.md` (commit `f83f81eeb24c9128066089bf766aed3b9888b7f9`). El plan documenta el flujo actual de `App.js` y el orden seguro para sustituir el claim automático por correo y el supuesto de perfil único. Confirma que el control de contraseña temporal debe mantenerse antes de aceptar invitaciones o seleccionar perfiles.

Hallazgos del frontend confirmados:
- `verificarSesionActiva()` ejecuta `claim_soundteam_profile()` después de validar la contraseña temporal.
- Después consulta `integrantes` por `user_id` con `maybeSingle()`; esto debe cambiar para soportar varios perfiles.
- El cambio debe hacerse coordinado con RPC de membresías y autorización, no como parche aislado del login.

No se modificó `App.js`, no se ejecutó SQL y no se alteró Supabase ni producción.

## Corrección del vencimiento de invitaciones

En el borrador `20261128200000_organization_invitations_draft.sql` se corrigió el bloque de expiración (commit `5e63ebb59c794862a60df0b29227242151b29c41`): ya no intenta actualizar `estado='vencida'` y lanzar una excepción en la misma transacción. Esa escritura se revertía al abortar la RPC. Ahora la RPC rechaza el token vencido y deja la limpieza del estado a un proceso separado.

Pendiente: definir y probar el proceso de limpieza (por ejemplo, tarea local/cron futuro), verificar restricciones de estado y revisar aceptación concurrente en base desechable. El borrador sigue sin ejecutarse.

## Verificación de correo confirmado

Se endureció `soundteam_aceptar_invitacion(text)` (commit `87057e0e7db5c5a4fc64263f6c3792147b4c462f`): ya no confía únicamente en el claim `email` del JWT. Obtiene el correo desde `auth.users` para el usuario de la sesión y exige `email_confirmed_at IS NOT NULL` antes de comparar con el destino de la invitación.

Pendiente de validar en base desechable: propietario/privilegios de la función SECURITY DEFINER para leer `auth.users`, y comportamiento con cuentas sin correo confirmado. No se ejecutó SQL.

## Mantenimiento de invitaciones vencidas y revisión de seguridad

Se añadió `soundteam_expirar_invitaciones()` al borrador de invitaciones (commit `1c9bf45`). La función actualiza las invitaciones pendientes vencidas y concede EXECUTE únicamente a `service_role`; no se creó cron ni se programó ejecución. La aceptación rechaza vencidas aunque la limpieza aún no haya ocurrido.

Se creó `docs/SAAS_INVITATION_SECURITY_REVIEW.md` (commit `06101ac`) con controles existentes, bloqueadores de trigger/índices/FKs/privilegios, entrega del token y pruebas de concurrencia.

El borrador de invitaciones ahora también exige contraseña temporal cambiada al revocar. Sigue sin ejecutarse y requiere prueba de propietario SECURITY DEFINER, acceso a `auth.users`, constraints y trigger.
