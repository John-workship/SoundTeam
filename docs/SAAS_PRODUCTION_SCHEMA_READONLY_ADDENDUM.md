# Addendum de esquema real — hallazgos adicionales de solo lectura

Fecha: 2026-11-28  
Proyecto consultado: SoundTeam / `menaeypgdctjvvubckfh`  
Alcance: consultas SELECT a catálogos de PostgreSQL, Storage y pg_cron. Sin DDL, escrituras, RPC de negocio ni cambios de configuración.

## 1. Restricciones e índices confirmados

### Tabla activa `public.integrantes`

- `integrantes_email_key` es una restricción UNIQUE de tabla sobre `email`, no un índice independiente. Para reemplazarla, una migración debe usar `ALTER TABLE ... DROP CONSTRAINT`.
- `integrantes_user_id_unique` es un índice UNIQUE parcial sobre `user_id` donde no es NULL.
- `integrantes_user_id_fkey` referencia `auth.users(id)` con `ON DELETE SET NULL`.
- `integrantes_pkey` sobre `id`.
- `idx_integrantes_sede` sobre `sede_id`.

El borrador de índices múltiples contempla ambos tipos de objeto: elimina el índice parcial de user_id y detecta si la restricción de email existe como constraint o índice. No se ejecutó.

### Tabla activa `public.mensajes`

La FK actual es:
- `mensajes_servicio_id_fkey`: `FOREIGN KEY (servicio_id) REFERENCES servicios(id) ON DELETE CASCADE`.

Esto contradice el comportamiento deseado en los borradores anteriores, que buscaban conservar mensajes al eliminar un servicio. El borrador de integridad tenant ahora elimina explícitamente la FK en cascada y propone una FK compuesta con `ON DELETE SET NULL (servicio_id)`, preservando `organizacion_id` del mensaje.

Este cambio requiere prueba local y decisión funcional antes de producción. No se aplicó.

## 2. Storage real

Bucket `avatars`:
- Existe y está configurado como **privado** (`public = false`).
- Límite: 5 MiB.
- Tipos permitidos: JPEG, PNG y WebP.
- Las políticas de `storage.objects` permiten SELECT/INSERT/UPDATE/DELETE solo al usuario autenticado cuya primera carpeta coincide con su UUID y cuya cuenta supera `soundteam_acceso_habilitado()`.
- App.js usa URL firmada para mostrar avatares.

Advertencia: el archivo histórico `supabase/pendiente_perfil_usuario.sql` configura el bucket como público y crea lectura pública. Ese SQL no refleja la configuración actual. **No reutilizarlo ni aplicarlo** para la migración SaaS. Mantener el bucket privado y la política por propietario.

Los logos de organización, si se implementan, deben usar una ruta/política separada con validación de membresía; no convertir el bucket de avatares en público.

## 3. RLS

La consulta de catálogo confirma RLS habilitado en todas las tablas de negocio observadas, incluidas las legadas:
- `Integrantes`, `integrantes`, `usuarios`, `teams`, `team_members`, `events`, `songs`, `setlists`, `assignments`.
- `servicios`, `repertorio`, `mensajes`, `soundteam_claves_temporales`.

`FORCE ROW LEVEL SECURITY` aparece desactivado en estas tablas. RLS habilitado no implica aislamiento tenant: las policies activas siguen basándose principalmente en sede y deben revisarse.

## 4. Cron real

Job activo:
- Nombre: `soundteam-generar-servicios`.
- Programación: `0 5 * * *` (05:00 UTC).
- Comando: `SELECT public.soundteam_mantener_servicios_meses();`.

No se modificó el job. Antes de SaaS debe rediseñarse para iterar organizaciones/sedes y definir retención histórica. No migrar el DELETE histórico a un contexto multi-tenant sin política explícita.

## 5. Objetos heredados confirmados

El catálogo confirma que siguen existiendo las tablas `Integrantes`, `usuarios`, `teams`, `team_members`, `events`, `songs`, `setlists` y `assignments`. Que tengan RLS habilitado no demuestra que estén fuera de uso; se conservan hasta verificar referencias, políticas y consumidores.

## 6. Impacto en los borradores

- `20261128220000_tenant_relational_integrity_draft.sql` ahora reemplaza explícitamente la FK de mensajes en cascada.
- `20261128223000_multiprofile_unique_indexes_draft.sql` trata el email como constraint y user_id como índice parcial.
- El Storage de avatares se conserva privado; el SQL antiguo que lo hace público queda señalado como obsoleto.
- El cron actual queda como bloqueo para una conversión multi-organización.

## 7. Seguridad de la consulta

Solo se consultaron metadatos de estructura, restricciones, índices, policies, triggers, funciones (metadatos), bucket y cron. No se leyeron filas personales de integrantes ni mensajes, no se mostraron secretos y no se ejecutó ningún cambio.

## 8. Conteos agregados actuales para planear backfill

Consulta de solo lectura con agrupación por sede, sin leer nombres, correos ni contenido:
- `integrantes`: general 4, norte 1.
- `servicios`: general 69, norte 69, sur 69, occidente 69, principal 1 (277 en total).
- `repertorio`: general 38, principal 2.
- `mensajes`: 1 total, con `servicio_id` y `user_id` presentes.

La clave histórica `principal` aparece también en `repertorio`, además de `servicios`. Debe conservarse como sede separada en el backfill; no convertirla a `general`. Los conteos son una fotografía del momento de consulta y deben repetirse antes de cualquier migración.
