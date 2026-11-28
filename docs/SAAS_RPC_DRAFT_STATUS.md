# Estado del borrador RPC tenant-aware

**Estado:** borrador de revisión, no ejecutado.  
**Archivo:** `supabase/drafts/migrations/20261128190000_tenant_rpc_trigger_replacements_draft.sql`  
**Rama:** `saas-multiiglesia`

## Qué prepara

- Un resolvedor de perfil que exige exactamente una membresía activa dentro de la organización del servicio. Si encuentra cero o más de un perfil, rechaza la operación en vez de usar un `LIMIT 1`.
- Autorización tenant-aware para administrar una sede.
- Comprobación tenant-aware de participación y acceso al chat.
- Versiones preliminares de postulación, retiro de postulación, orden de bloques y edición del setlist.
- Restricción de ejecución de los nuevos helpers a `authenticated`.
- Transacción terminada en `ROLLBACK`: no persiste cambios incluso si el archivo se ejecuta accidentalmente.

## Qué no reemplaza todavía

No reemplaza `claim_soundteam_profile()`: primero se necesita diseñar invitación de un solo uso, expiración, organización destino y vínculo exacto al integrante.

No reemplaza el trigger `soundteam_proteger_integrantes()`: falta integrar el contrato de escritura del cliente y cerrar la política de cambios de organización/sede y eliminación de perfiles.

No reemplaza el trigger de contraseña temporal: se debe conservar.

No reemplaza `soundteam_mantener_servicios_meses()`: el borrado global de históricos y la generación por sedes fijas requieren una decisión de retención y calendario por organización.

No reemplaza las policies RLS ni las políticas de chat. Las RPC nuevas no son suficientes sin la migración coordinada de RLS.

## Limitación funcional deliberada

El modelo propuesto permite varias membresías por usuario, pero el borrador todavía rechaza el caso de varios perfiles dentro de la misma organización porque las RPC actuales no reciben un `integrante_id` activo. Esto evita operar sobre el perfil equivocado. Antes de liberar la función se debe elegir entre:

1. Agregar `p_integrante_id` a las RPC que dependen de un perfil y validar que pertenece al usuario y a la organización del recurso; o
2. Mantener una sola membresía/perfil activo por usuario y organización mediante una regla de base de datos explícita.

No se debe resolver con una selección arbitraria ni confiar en un rol enviado por el cliente.

## Validaciones adicionales antes de probar

- Confirmar que las columnas usadas por las funciones coinciden con el esquema real de staging.
- Compilar el SQL en una base desechable con la migración foundation y helpers aplicadas.
- Corregir cualquier diferencia de versión de PostgreSQL y revisar planes de ejecución.
- Verificar que el rol de organización admin y el rol legado `integrantes.rol_acceso = 'admin'` quedan sincronizados de manera segura.
- Verificar que el líder solo gestiona su sede y que admin/propietario solo gestionan su organización.
- Probar asignaciones históricas con nombres duplicados y acentos/espacios.
- Probar acceso a chat y reglas de autoría de mensajes.
- Confirmar que las operaciones no dependen de que RLS proteja consultas internas SECURITY DEFINER.

## Datos actuales observados en producción (solo lectura)

- `integrantes.rol_acceso`: 1 admin, 1 lider y 3 miembro.
- `integrantes.sede_id`: 4 perfiles en `general` y 1 en `norte`.
- `servicios.sede_id`: 69 `general`, 69 `norte`, 69 `sur`, 69 `occidente` y 1 `principal`.
- Se conserva `principal` como valor histórico; no se debe renombrar ni convertir automáticamente a `general`.

Estos conteos son una fotografía del momento de consulta, no una regla permanente.

## Seguridad y despliegue

- No se ejecutó el borrador.
- No se modificó Supabase ni producción.
- No se tocaron las policies actuales, triggers actuales, cron ni datos.
- No se integraron pagos ni se crearon suscripciones.
