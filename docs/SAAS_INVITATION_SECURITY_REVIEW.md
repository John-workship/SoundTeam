# Revisión de seguridad del flujo de invitaciones SaaS

Estado: revisión estática del borrador. No ejecutado.

## Controles que ya contempla el borrador

- Token aleatorio de 32 bytes; se guarda SHA-256 y el token en claro se devuelve una sola vez al administrador autorizado.
- Invitación vinculada a una organización y a un perfil concreto.
- Caducidad de 72 horas.
- El perfil debe estar sin vincular al crear invitación.
- El usuario debe iniciar sesión y superar el bloqueo de contraseña temporal.
- La aceptación compara el correo Auth confirmado con el correo destino.
- La aceptación bloquea invitación y perfil con `FOR UPDATE`.
- El cambio de perfil, creación de membresía y consumo de invitación se realizan en una misma transacción.
- Rechaza token inexistente, revocado, aceptado, vencido, correo diferente y perfil reclamado por otra cuenta.
- Revocación limitada a admin/propietario de la organización o admin plataforma.
- La tabla no tiene policies de acceso directo; se espera acceso por RPC SECURITY DEFINER.
- La limpieza de vencidas es una RPC separada y solo ejecutable por `service_role`.

## Correcciones realizadas en la rama

1. Se eliminó el UPDATE de expiración seguido de excepción dentro de aceptación. La excepción revertía el UPDATE.
2. Se añadió `soundteam_expirar_invitaciones()`, separada de aceptación, con EXECUTE solo para `service_role`.
3. La aceptación ya no confía solo en el claim `email` del JWT; consulta `auth.users` y exige `email_confirmed_at IS NOT NULL`.
4. La revocación exige que el usuario haya completado el cambio de contraseña temporal.
5. La fundación evita reasignar silenciosamente una membresía existente durante el backfill.

## Bloqueadores antes de cualquier ejecución

### A. Integridad de tenant

El borrador de invitaciones debe ejecutarse junto con la migración de integridad relacional o una equivalente probada. Sin FK compuesta, un error de datos podría asociar una invitación o membresía al perfil de otra organización.

### B. Índices globales actuales

El índice UNIQUE global de `integrantes.user_id` impide múltiples perfiles por cuenta. Debe sustituirse por reglas que permitan el mismo Auth user en múltiples perfiles y prohíban que un perfil individual pertenezca a dos usuarios.

El índice UNIQUE global de `integrantes.email` también debe revisarse; el email es destino/contacto, no identificador único de perfil.

### C. Trigger de protección

El trigger `soundteam_proteger_integrantes` corre BEFORE UPDATE y protege `user_id`. Debe autorizar el vínculo solo dentro de la RPC de aceptación confiable. No quitar el trigger ni permitir UPDATE de `user_id` al rol `authenticated`.

### D. Privilegios de funciones

En el entorno desechable se debe verificar:
- Propietario efectivo de las funciones SECURITY DEFINER.
- Que el propietario pueda consultar `auth.users`.
- Que la tabla RLS sin policies solo pueda manipularse mediante funciones privilegiadas revisadas.
- Que `service_role` sea el único rol API con EXECUTE en `soundteam_expirar_invitaciones()`.
- Que ninguna función devuelva token/hash o datos de invitaciones a usuarios no autorizados.

### E. Roles y membresías

- Confirmar valores reales de `rol_acceso`.
- Decidir si un administrador de organización puede invitar otro administrador.
- No permitir que invitaciones creen propietarios ni administradores de plataforma.
- Definir la revocación de una membresía activa por suspensión del perfil.
- Confirmar que la tabla de membresías no permite cambiar el perfil a otro Auth user por conflicto.

### F. Entrega del token

No hay envío de correo implementado. Para piloto puede usarse entrega manual controlada. Para producción se necesitará un canal confiable. No exponer service_role ni guardar tokens en logs, analítica o localStorage.

### G. Limpieza de expiradas

La RPC `soundteam_expirar_invitaciones()` está diseñada para invocación programada con service_role. No se ha creado cron ni se ha programado nada. Antes de programarla, probarla en base desechable y decidir frecuencia; la aceptación ya rechaza vencidas aunque el estado todavía figure como pendiente.

## Pruebas de concurrencia obligatorias

1. Dos sesiones aceptan el mismo token simultáneamente: solo una debe consumirlo.
2. Dos invitaciones distintas apuntan al mismo perfil: solo una puede vincularlo.
3. Revocación compite con aceptación: exactamente una operación debe prevalecer.
4. Expiración compite con aceptación: si ya venció, no debe aceptarse.
5. Dos admins crean invitación al mismo perfil: el índice único parcial y el bloqueo deben dejar una sola pendiente.
6. Una cuenta ya vinculada intenta aceptar una invitación para perfil distinto: permitido si la política de múltiples perfiles está implementada.
7. Una cuenta con email no confirmado intenta aceptar: rechazado.

## Estado

- Borrador actualizado en GitHub.
- No ejecutado en Supabase local ni remoto.
- No se modificó App.js.
- No se creó cron ni canal de correo.
- No se desplegó nada.
