# Modelo multiiglesia — fase 1 (sin pagos)

## Objetivo
Aislar los datos de cada iglesia sin cambiar IDs ni romper la aplicación actual.

## Entidades
- `organizaciones`: tenant/iglesia.
- `sedes`: sedes con clave única dentro de cada organización. La clave de sede puede repetirse entre iglesias.
- `organizacion_miembros`: vínculo entre Auth user, perfil musical e iglesia. Un usuario puede tener varias membresías.
- `administradores_plataforma`: acceso administrativo de Impulso separado de los roles de cada iglesia.
- Tablas existentes `integrantes`, `servicios`, `repertorio`, `mensajes`: reciben `organizacion_id` nullable inicialmente para backfill gradual.

## Decisiones de compatibilidad
1. No cambiar los IDs existentes.
2. No eliminar tablas, columnas, índices ni políticas existentes en la fase inicial.
3. Mantener `sede_id` como texto durante la transición; la tabla `sedes` normaliza el catálogo por organización sin obligar todavía a cambiar el cliente.
4. Los mensajes heredan organización desde `servicios`; los mensajes huérfanos quedan pendientes de revisión y no se asignan por suposición.
5. Solo se crean membresías para perfiles cuyo `user_id` ya está vinculado a un usuario Auth.
6. El tenant inicial se identifica como `ipuc-m3`; confirmar el nombre comercial visible antes de onboarding público.
7. El índice/constraint global actual de email y el índice único de user_id NO se eliminan en esta fase. Deben revisarse con el flujo de invitaciones y perfiles múltiples antes de alterarlos.
8. El admin de plataforma no se siembra automáticamente desde un UUID hardcodeado; debe incorporarse mediante procedimiento seguro y auditado.

## Orden obligatorio antes de producción
1. Crear un entorno Supabase de pruebas o backup restaurable.
2. Aplicar el borrador allí y ejecutar `20261128_verify_tenant_foundation.sql`.
3. Resolver mensajes sin servicio y cualquier fila sin organización.
4. Reescribir RPC, triggers, RLS y Storage para validar membresía en servidor.
5. Adaptar login para listar membresías y seleccionar iglesia/perfil.
6. Añadir pruebas cruzadas entre dos organizaciones (lectura, escritura, RPC, chat, repertorio, servicios y Storage).
7. Solo tras pruebas completas, preparar migración de producción y rollback con aprobación explícita.

## Fuera de alcance de esta fase
No se crean planes, trial, suscripciones, facturas, checkout, pasarelas ni cobros. No se activa ningún pago.
