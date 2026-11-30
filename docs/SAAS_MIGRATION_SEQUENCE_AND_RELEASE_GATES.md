# Secuencia de migración SaaS y puertas de liberación

Estado: plan técnico. No es una autorización para ejecutar cambios.

## Principio

La migración debe ser aditiva y compatible. Ningún cambio destructivo se aplica antes de que el nuevo flujo esté desplegado, probado y pueda reemplazar al anterior. No se cambia producción hasta tener backup restaurable, pruebas aprobadas y autorización explícita.

## Fase 0 — Preparación local

- Obtener baseline estructural completo y reproducible.
- Levantar Supabase local sin credenciales remotas.
- Aplicar esquema base y verificarlo.
- Crear fixtures ficticios Alfa/Beta.
- Ejecutar preflight e inventarios.
- No continuar si falta una tabla, función, trigger, policy o extensión relevante.

**Puerta:** baseline local coincide con la estructura documentada y todas las pruebas base de SoundTeam pasan.

## Fase 1 — Modelo tenant aditivo

Archivos de diseño actuales:
- `20261128150000_saas_tenant_foundation_draft.sql`
- `20261128220000_tenant_relational_integrity_draft.sql`
- `20261128_verify_tenant_foundation.sql`
- `20261128_tenant_integrity_readonly.sql`

Acciones en local:
1. Crear organizaciones y sedes.
2. Añadir `organizacion_id` nullable a tablas de negocio.
3. Backfill de la organización piloto preservando todos los valores de `sede_id`, incluido `principal`.
4. Crear membresías sin transferir cuentas existentes silenciosamente.
5. Validar filas huérfanas.
6. Instalar FKs compuestas para perfil/organización, servicio/organización, mensaje/servicio y sede/organización.
7. Mantener columnas nullable hasta tener una política para cada fila histórica.

**Puerta:** no hay relaciones cruzadas ni huérfanas y RLS sigue habilitado.

## Fase 2 — Autorización tenant

1. Revisar propietarios y ACL de funciones SECURITY DEFINER.
2. Crear helpers privados que validen sesión, organización, perfil y sede.
3. Adaptar policies RLS de integrantes, servicios, repertorio y mensajes.
4. Revisar Storage de avatares y definir separado el futuro storage de logos.
5. Revisar trigger de integrantes y trigger de contraseña temporal.
6. Sustituir admin global codificado por tabla de administradores de plataforma.

**Puerta:** matriz RLS completa con pruebas negativas; no hay acceso cruzado aunque se manipulen IDs.

## Fase 3 — RPC v2 e invitaciones compatibles

1. Crear RPC de listado de membresías del usuario autenticado.
2. Crear RPC v2 que reciban perfil explícito o deriven tenant desde recurso y validen ambos.
3. Crear invitaciones de perfil concreto, hash, expiración, revocación y aceptación atómica.
4. Añadir mantenimiento separado de invitaciones vencidas.
5. Verificar email confirmado, cambio de contraseña temporal, trigger y locks.
6. Mantener RPC antiguas mientras el frontend no haya migrado.

**Puerta:** pruebas de doble aceptación, revocación concurrente, correo incorrecto, perfil reclamado y usuario con varios perfiles.

## Fase 4 — Corte coordinado de autenticación y perfil múltiple

1. Adaptar App.js para consultar membresías, no reclamar por email.
2. Añadir selector de organización/perfil y estado activo.
3. Pasar `p_integrante_id` a RPC v2.
4. Limpiar estado local al cambiar de perfil.
5. Migrar todos los callsites del inventario `SAAS_CODEBASE_TENANT_INVENTORY.md`.
6. Retirar la llamada automática a `claim_soundteam_profile()`.
7. Revocar el EXECUTE del claim antiguo o reemplazarlo por rechazo seguro.
8. Revisar el trigger para que solo la aceptación confiable pueda vincular un perfil.

**Puerta:** frontend y backend coordinados; no quedan clientes llamando el claim antiguo.

## Fase 5 — Habilitar varios perfiles por cuenta

Solo después de Fase 4:
1. Sustituir UNIQUE global de `integrantes.user_id` por índice normal de búsqueda.
2. Sustituir UNIQUE global de `integrantes.email` por índice no único normalizado.
3. Validar que un perfil ya vinculado no puede cambiar de propietario.
4. Permitir múltiples perfiles del mismo Auth user.
5. Probar varios perfiles en una iglesia y en varias iglesias.

**Puerta:** pruebas de identidad y propiedad de perfil aprobadas.

## Fase 6 — Funciones de negocio y regresión

- Servicios múltiples por día, generación de calendario y retención histórica.
- Asignaciones y postulaciones.
- Repertorio por organización/sede.
- Chat por servicio y tenant.
- Setlist, transposición, Nashville, BPM, compás y proyección.
- Avatares, Storage y perfiles.
- Contraseñas temporales.
- Temas y UX móvil.
- Cron multi-organización, sin borrado histórico no aprobado.

**Puerta:** todas las pruebas funcionales actuales y negativas SaaS pasan.

## Fase 7 — Preparación de producción

Requisitos:
- Backup de base de datos y prueba de restauración.
- Plan de rollback escrito y ensayado.
- Auditoría de RLS/RPC/Storage independiente.
- Logs sin tokens ni secretos.
- Observabilidad y procedimiento de soporte.
- Validación de aislamiento de datos entre organizaciones.
- Revisión de rendimiento e índices.
- Aprobación explícita del usuario para cada ventana de producción y despliegue.

No se habilitan pagos, suscripciones ni pasarelas en estas fases.

## Prohibiciones de secuencia

- No quitar índices únicos antes de retirar el claim automático por email.
- No reemplazar trigger antes de probar aceptación de invitación.
- No hacer nullable-to-NOT-NULL sin diagnóstico de todas las filas.
- No activar RLS tenant-aware a medias ni confiar en filtros del frontend.
- No migrar cron antes de definir retención histórica.
- No mezclar cambios de tenant con cambios visuales no relacionados.
- No desplegar la rama SaaS sobre producción por el hecho de que compile.

## Estado actual

- Fases 0 a 7 documentadas.
- Baseline local todavía no está disponible.
- No se ha ejecutado ninguna migración de SaaS.
- Los borradores SQL permanecen sin ejecutar.
- App.js no se ha modificado para el selector.
- Producción, Supabase remoto y Vercel no han sido modificados por esta secuencia.

## Endurecimiento de la fundación

El borrador `supabase/drafts/migrations/20261128150000_saas_tenant_foundation_draft.sql` se actualizó para habilitar RLS y revocar privilegios directos a `anon` y `authenticated` en `organizaciones`, `sedes`, `organizacion_miembros` y `administradores_plataforma` desde su creación. Quedan cerradas por defecto hasta que existan policies tenant-aware revisadas y RPC de acceso.

No crear ni activar una segunda organización con datos reales mientras las policies de las tablas actuales sigan siendo sede-only.
