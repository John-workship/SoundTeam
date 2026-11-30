# Aislamiento de soporte de plataforma y cuarentena de RPC legacy

## Problema detectado

La revisión cruzada encontró que dos borradores anteriores incluían `soundteam_es_admin_plataforma()` como bypass directo en helpers de visibilidad/gestión de sede y acceso al chat. Eso convertía una cuenta de soporte de plataforma en administrador ordinario de todas las iglesias, sin sesión de soporte separada ni motivo auditado.

También se encontró un artefacto de RPC legacy que resolvía un perfil automáticamente cuando el usuario tenía una sola membresía y exponía funciones de mutación sin ID de perfil actor. Ese contrato ya no es compatible con el requisito de selección explícita de perfil.

## Correcciones

- Se eliminó el bypass de administrador de plataforma de los helpers ordinarios de tenant.
- El helper de administración de plataforma queda aislado y no se utiliza como autorización implícita de recursos de una iglesia.
- El borrador `20261128190000_tenant_rpc_trigger_replacements_draft.sql` queda marcado como SUPERSEDED / QUARANTINED.
- El resolver implícito ahora falla cerrado y exige seleccionar perfil y utilizar RPC v2.
- Se revocan EXECUTE de los endpoints legacy de postulación, retiro, orden y edición de setlist en ese artefacto.
- CI ahora comprueba que el borrador legacy permanezca en cuarentena y que ningún helper de tenant use bypass de plataforma.

## Implicación para soporte

El soporte de plataforma debe convertirse en un flujo independiente, con acceso temporal y acotado a una organización/recurso, motivo obligatorio, expiración y auditoría. No debe reutilizar las funciones normales de administración de iglesia.

## Estado

Cambios en rama de desarrollo únicamente. Todos los SQL siguen en `supabase/drafts/migrations` y con `ROLLBACK`. No se han cambiado políticas RLS remotas ni desplegado nada.
