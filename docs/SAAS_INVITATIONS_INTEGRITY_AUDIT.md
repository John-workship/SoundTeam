# Revisión específica del flujo de invitaciones — defectos de integridad y auditoría

Fecha: 2026-11-28
Rama: `saas-multiiglesia`
Archivo revisado: `supabase/drafts/migrations/20261128200000_organization_invitations_draft.sql`
Estado: revisión estática; no se ejecutó ni modificó el borrador.

## Dictamen

El flujo tiene buenas bases: token aleatorio de 32 bytes, almacenamiento de hash SHA-256, expiración de 72 horas, correo Auth confirmado, bloqueo de filas durante aceptación y consumo transaccional. Sin embargo, aún no está listo para validación final. Se detectan defectos en constraints de auditoría, registro del perfil actor, control de filas afectadas, permisos de tabla y proceso de entrega del token.

## Defectos adicionales concretos

### INV-01 — Constraints permiten metadatos parciales

Las constraints actuales usan expresiones como:

`(estado = 'aceptada') = (redeemed_at IS NOT NULL AND redeemed_by IS NOT NULL)`

y el equivalente para revocación. Cuando el estado no es aceptado/revocado, una sola columna de auditoría puede quedar no nula y la expresión derecha sigue siendo falsa; por tanto, la igualdad se cumple. El esquema permite combinaciones parciales como `redeemed_at IS NOT NULL` con `redeemed_by IS NULL`.

**Corrección:** expresar ambos casos completos:
- aceptada implica ambos campos no nulos;
- no aceptada implica ambos campos nulos;
- revocada implica ambos campos no nulos;
- no revocada implica ambos campos nulos.

Añadir pruebas de constraints con los cuatro estados y combinaciones de NULL.

### INV-02 — No se registra el perfil actor de creación y revocación

La tabla guarda `created_by` y `revoked_by` como Auth UUID, pero el producto permite varios perfiles por cuenta. No queda evidencia de cuál perfil administrador ejecutó la acción.

**Corrección:** añadir actor de membresía/perfil explícito en creación y revocación, con FK tenant-aware a `organizacion_miembros` o `integrantes`, según el modelo definitivo. Mantener también Auth UUID para trazabilidad de cuenta. Las RPC deben recibir `p_actor_integrante_id` y validar el mismo perfil exacto.

### INV-03 — No se comprueba el número de filas vinculadas en integrantes

La aceptación ejecuta UPDATE de `integrantes.user_id`, pero no comprueba `ROW_COUNT`. El flujo valida el perfil antes y lo bloquea, lo que reduce la carrera, pero debe fallar de forma explícita si el UPDATE no afecta exactamente una fila (por condición, trigger u otra regla).

**Corrección:** después del UPDATE, usar `GET DIAGNOSTICS ... ROW_COUNT` y exigir exactamente una fila antes de crear/actualizar la membresía y consumir la invitación. Todo debe seguir dentro de la misma transacción.

### INV-04 — No se revocan privilegios directos sobre la tabla

Se habilita RLS y no se crean policies, pero el draft no revoca explícitamente privilegios de tabla a `PUBLIC`, `anon` y `authenticated`. RLS sin policies bloquea filas para esos roles ordinarios, pero la seguridad de una tabla interna no debe depender de grants heredados o futuros cambios de policy.

**Corrección:** revocar privilegios directos de roles API y dejar el acceso a través de wrappers SECURITY DEFINER mínimos, después de verificar propietario y permisos de esos wrappers. Confirmar también grants por defecto y ACL efectiva.

### INV-05 — El correo de invitación no está vinculado a una política de perfil explícita

La RPC acepta `p_email` separado del email almacenado en `integrantes`. Esto podría ser una función deliberada (invitar a una nueva dirección), pero el contrato no define si el destinatario debe coincidir con el email del perfil o si el admin puede cambiarlo.

**Corrección:** decidir explícitamente una de dos políticas:
1. el correo destinatario debe coincidir con el correo del perfil; o
2. el admin puede especificar otro correo y la invitación se convierte en el mecanismo autorizado para cambiar el vínculo.

En ambos casos, mostrar claramente al admin el destinatario y registrar actor/fecha; no inferir ni cambiar silenciosamente el email de perfil.

### INV-06 — La entrega del token está incompleta

La función devuelve el token en claro una sola vez al cliente. No existe canal transaccional confiable de entrega ni se define protección contra exposición en logs, historial del cliente, telemetría o capturas.

**Corrección:** mantener el flujo deshabilitado en producto hasta definir entrega segura. Si se usa copia manual durante piloto, debe tratarse como secreto de un solo uso, mostrarse una sola vez, no almacenarse ni registrarse, y el administrador debe poder revocar y regenerar. No afirmar que se envía correo automáticamente.

### INV-07 — Falta limitar creación/revocación por perfil exacto y estado de sede

Crear y revocar validan cualquier membresía admin/propietario de la cuenta en la organización; no validan perfil actor ni que el integrante objetivo esté en una sede válida/activa del tenant.

**Corrección:** exigir `p_actor_integrante_id`, validar membresía exacta activa, organización activa y sede del perfil objetivo perteneciente al mismo tenant. La operación de plataforma debe estar fuera de la ruta ordinaria.

## Controles que deben conservarse

- Token generado con CSPRNG de 32 bytes y almacenado como hash, no en claro.
- Comparación de correo con `auth.users` confirmado, no solo claim del JWT.
- `FOR UPDATE` sobre invitación y perfil durante aceptación.
- Caducidad comprobada en servidor.
- Aceptación y consumo en una transacción.
- No desactivar el trigger histórico para hacer pasar la vinculación.

## Casos de prueba obligatorios

1. Aceptación válida con email confirmado.
2. Email no confirmado, correo incorrecto y token alterado: rechazo.
3. Token expirado, revocado, ya aceptado y doble aceptación concurrente: un solo resultado exitoso.
4. Perfil ya vinculado a otra cuenta: rechazo.
5. Cuenta con dos perfiles en el mismo tenant: invitación y aceptación solo para el perfil objetivo.
6. Cuenta con perfiles en dos tenants: no heredar admin de otro perfil.
7. Usuario miembro intenta crear/revocar invitación usando otro perfil admin: rechazo.
8. Perfil/sede/organización suspendida: rechazo.
9. UPDATE de integrante afecta cero filas: rollback total.
10. Inserciones de auditoría con campos parciales: constraint rechaza.
11. Usuario API intenta SELECT/INSERT/UPDATE/DELETE directo sobre tabla interna: denegado.
12. Token no aparece en logs, listados, telemetría ni respuestas posteriores.

## Estado

No se cambió el draft SQL. No se ejecutó nada en Supabase remoto ni local. La tabla, funciones, triggers y grants permanecen sin cambios en cualquier entorno.
