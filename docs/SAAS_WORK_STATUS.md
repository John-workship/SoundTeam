# SoundTeam SaaS — estado de trabajo

Última actualización: 2026-11-28  
Rama de trabajo: `saas-multiiglesia`  
Rama estable comparada: `soundteam-2.0`

## Resumen ejecutivo

El diseño SaaS multiorganización, el modelo de perfiles múltiples, el flujo de invitaciones, el inventario de frontend, el plan de entorno desechable y la secuencia de migración están documentados. Se corrigieron varios defectos detectados en los borradores de invitaciones y backfill.

**Todavía no hay una implementación SaaS ejecutada.** La rama contiene documentación y borradores; no debe tratarse como lista para producción.

## Entregables completados en esta tanda

- `docs/SAAS_DISPOSABLE_TEST_ENVIRONMENT.md`: estrategia Supabase local/Docker sin proyecto remoto.
- `docs/SAAS_CODEBASE_TENANT_INVENTORY.md`: tablas, RPC y callsites de App.js que deben migrarse.
- `docs/SAAS_MIGRATION_SEQUENCE_AND_RELEASE_GATES.md`: orden de fases y puertas de aprobación.
- `docs/SAAS_INVITATION_SECURITY_REVIEW.md`: controles y bloqueadores del flujo de invitaciones.
- `supabase/migrations/20261128220000_tenant_relational_integrity_draft.sql`: FKs compuestas tenant-aware; termina en ROLLBACK.
- `supabase/migrations/20261128223000_multiprofile_unique_indexes_draft.sql`: reemplazo propuesto de índices únicos globales; termina en ROLLBACK.
- `supabase/verification/20261128_tenant_integrity_readonly.sql`: diagnóstico SELECT-only para entorno con esquema tenant.
- Se corrigió el borrador de fundación para no reasignar membresías existentes silenciosamente.
- Se corrigió aceptación de invitación para exigir correo Auth confirmado.
- Se corrigió expiración de invitaciones y se añadió RPC de mantenimiento separada, solo para service_role.
- Se añadió control de contraseña temporal a la revocación de invitaciones.

## Hallazgos de seguridad que ya están reflejados

1. El login actual llama a `claim_soundteam_profile()`, que vincula por coincidencia de correo y puede afectar varias filas.
2. App.js consulta perfil con `maybeSingle()`; debe pasar a selector de membresías.
3. Índices globales de `user_id` y `email` no soportan el modelo deseado.
4. El trigger de protección debe permitir vinculación solo desde aceptación confiable.
5. Las policies actuales se basan principalmente en sede, no en organización.
6. Chat y RPC SECURITY DEFINER deben validar organización y perfil.
7. El cron actual tiene sedes fijas y elimina históricos; requiere rediseño y política de retención.
8. El baseline de esquema local no está completo en el repositorio.

## Próximo bloque técnico sin intervención del usuario

1. Revisar y consolidar el baseline de esquema: reconstruirlo desde migraciones históricas y el inventario estructural ya documentado; marcar explícitamente objetos no reproducibles.
2. Revisar todos los borradores SQL con foco en sintaxis, dependencias, owners y ACL.
3. Completar contrato de RPC de membresías/listado y selección explícita.
4. Diseñar la sustitución segura del trigger de integrantes.
5. Preparar pruebas SQL negativas/positivas reproducibles para el entorno local.
6. Dejar un único procedimiento de instalación y prueba local, para ejecutar en un solo bloque cuando Docker/Supabase CLI estén disponibles.

## No hacer sin autorización expresa

- No ejecutar SQL ni migraciones en Supabase remoto.
- No crear proyecto Supabase remoto.
- No tocar tablas, RLS, Auth, Storage, cron ni datos de producción.
- No editar App.js hasta que contrato/backend estén listos y revisados.
- No desplegar ni fusionar a rama de producción.
- No habilitar pagos, planes de cobro, suscripciones, trial técnico ni pasarela.

## Comparación de ramas

La comparación GitHub entre `soundteam-2.0` y `saas-multiiglesia` indicó que la rama SaaS está 47 commits adelante y 0 detrás en el momento de la revisión. Los cambios SaaS de esta tanda están contenidos en la rama de desarrollo. Esto no implica que exista un despliegue ni una aprobación para fusionar.
