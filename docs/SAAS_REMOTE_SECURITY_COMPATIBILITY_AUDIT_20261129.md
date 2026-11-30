# Auditoría remota de seguridad y compatibilidad — 29 de noviembre de 2026

## Alcance y límites

Inspección de solo lectura contra el proyecto Supabase actualmente enlazado a SoundTeam. Se consultaron catálogos PostgreSQL, columnas, políticas, triggers y Supabase Security Advisors. No se leyeron filas de integrantes, usuarios, servicios ni mensajes. No se ejecutaron DDL, DML, RPC de negocio ni cambios de configuración.

Esta evidencia describe el esquema remoto actual, no una base de staging multi-tenant. En el esquema remoto inspeccionado todavía no existen las tablas de fundación SaaS `organizaciones`, `sedes`, `organizacion_miembros`, `administradores_plataforma` ni `servicio_asignaciones`; los drafts dependen de ellas y por eso no pueden considerarse instalables.

## Hallazgos confirmados

### 1. Esquema legacy y compatibilidad

- `public.servicios.orden_bloques_setlist` existe como `text NOT NULL`, default `lenta-rapida`.
- `App.js` utiliza exactamente `lenta-rapida` y `rapida-lenta`.
- El frontend representa las canciones del setlist con la propiedad `titulo`; la validación del draft v2 que exige `titulo` coincide con la estructura observada.
- `servicios` conserva `id bigint`, `fecha text`, `sede_id text`, `setlist jsonb`, `voces jsonb`, `instrumentos jsonb`, `cupos_coros integer`. No hay `organizacion_id` en la tabla remota actual.
- `integrantes` conserva `id bigint`, `sede_id text`, `rol_acceso text`, `roles_musicales jsonb`, `email text`, `user_id uuid`, `nombre`, `nombre_perfil`, `avatar_url`. No hay `organizacion_id` en la tabla remota actual.

Conclusión: el contrato de setlist/orden está alineado en esos campos puntuales; no implica que el draft SQL compile, porque depende de fundación y asignaciones tenant aún ausentes.

### 2. App.js continúa usando las rutas legacy

Lectura directa de la rama `saas-multiiglesia`:
- Login llama `claim_soundteam_profile()` y busca `integrantes` por `user_id` con `maybeSingle()`.
- La postulación llama `postularse_servicio(p_servicio_id,p_rol)`.
- El retiro llama `retirar_postulacion_servicio(p_servicio_id,p_rol,p_integrante)`, pasando un nombre de integrante.
- La edición llama `soundteam_actualizar_servicio_asignado(p_servicio_id,p_observaciones,p_setlist)`.
- El orden llama `soundteam_actualizar_orden_bloques(p_servicio_id,p_orden)`.
- La creación de servicios aún usa INSERT directo a `public.servicios`.

No se debe activar el selector multiperfil antes de sustituir estas rutas de forma coordinada. El cliente todavía no envía un `actor_integrante_id` explícito a las operaciones de negocio.

### 3. Políticas RLS remotas observadas

Se observaron 16 políticas permisivas en cuatro tablas legacy:
- `integrantes`: SELECT, INSERT, UPDATE, DELETE.
- `servicios`: SELECT, INSERT, UPDATE, DELETE.
- `repertorio`: SELECT, INSERT, UPDATE, DELETE.
- `mensajes`: SELECT, INSERT, UPDATE, DELETE.

Las expresiones dependen de helpers de sede y del administrador global, entre ellos `soundteam_es_admin_global()`, `soundteam_es_lider_de_sede(text)`, `soundteam_pertenece_a_sede(text)`, `soundteam_puede_gestionar_sede(text)`, `soundteam_puede_gestionar_repertorio(text)`, `soundteam_puede_acceder_chat_servicio(bigint)` y `soundteam_es_participante_servicio(bigint)`.

Riesgo de migración: las policies permisivas se combinan con OR. Crear políticas tenant nuevas sin retirar las antiguas en el mismo corte no garantiza aislamiento entre organizaciones. La matriz exacta debe ser reemplazada de forma atómica y probada con perfiles Alfa/Beta.

### 4. Supabase Security Advisors

La inspección de Security Advisors reportó:
- 9 tablas con RLS habilitada pero sin políticas: `Integrantes`, `assignments`, `events`, `setlists`, `songs`, `soundteam_claves_temporales`, `team_members`, `teams`, `usuarios`.
- 15 hallazgos de funciones `SECURITY DEFINER` ejecutables por `authenticated`.
- Protección de contraseñas filtradas deshabilitada en Auth.

El catálogo confirmó que las funciones SECURITY DEFINER inspeccionadas pertenecen a `postgres`, tienen `search_path = ''` salvo la función interna de mantenimiento de RLS que usa `pg_catalog`, y no son ejecutables por `anon`. Varias sí son ejecutables por `authenticated`, incluidas funciones auxiliares de autorización que no deberían convertirse en endpoints públicos innecesarios.

No se debe revocar indiscriminadamente: las policies actuales invocan algunos helpers y un corte de ACL sin mapa de dependencias puede romper acceso legítimo. Se requiere separar wrappers API intencionales de helpers internos, mover estos últimos a un esquema no expuesto y ajustar policies/RPC en una sola migración probada.

### 5. Triggers legacy que deben preservarse durante el corte

- `soundteam_proteger_integrantes`: BEFORE INSERT OR UPDATE en `public.integrantes`.
- `soundteam_bloquear_servicio_clave_temporal`: BEFORE INSERT OR DELETE OR UPDATE en `public.servicios`.

No desactivar ni debilitar estos triggers para hacer pasar la migración de perfiles o servicios. Cualquier RPC SECURITY DEFINER que escriba esas tablas debe demostrar compatibilidad con las reglas del trigger y comprobar filas afectadas.

### 6. Invitaciones

La revisión estática del draft `20261128200000_organization_invitations_draft.sql` confirma controles positivos (token aleatorio de 32 bytes, hash SHA-256, email Auth confirmado, locks y consumo transaccional), pero sigue bloqueado por:
- Constraints que permiten metadatos parciales de aceptación/revocación.
- Falta de actor de perfil explícito al crear/revocar.
- Falta comprobar `ROW_COUNT = 1` tras vincular el perfil.
- Falta revocar privilegios directos de la tabla interna.
- Bypass de administrador de plataforma dentro de la ruta ordinaria.
- Token en claro devuelto al cliente sin canal de entrega seguro definido.
- No hay integración frontend ni pruebas de concurrencia/trigger.

No habilitar creación ni aceptación de invitaciones todavía.

## Orden técnico recomendado

1. Construir un baseline reproducible de PostgreSQL que incluya extensiones, roles Supabase mínimos, tablas legacy, constraints, policies, triggers y funciones necesarias.
2. Separar fundación SaaS genérica de bootstrap del tenant piloto y de backfill; no hacer upsert silencioso del slug reservado.
3. Crear migración tenant-aware de integridad referencial y asignaciones, con diagnóstico de huérfanos y conflictos antes de constraints.
4. Diseñar wrappers de negocio con perfil actor explícito; retirar rutas directas y legacy solo cuando exista cobertura.
5. Reemplazar policies antiguas y grants en un corte transaccional, verificando el mapa de dependencias SECURITY DEFINER.
6. Implementar invitaciones con actor explícito, constraints completos, row-count, ACL cerrada y canal de entrega aprobado.
7. Ejecutar pruebas SQL Alfa/Beta como rol no superusuario, incluyendo SELECT/INSERT/UPDATE/DELETE y pruebas negativas de suplantación.
8. Integrar frontend multiperfil únicamente después de superar la suite backend; luego correr build y regresión de Expo web.

## Estado de liberación

| Capa | Estado |
|---|---|
| Inspección remota de solo lectura | Completada |
| Compatibilidad puntual setlist/orden | Confirmada |
| Fundación SaaS remota | No instalada |
| RLS tenant-aware | No implementada |
| RPC v2 compiladas contra baseline fiel | Pendiente |
| Invitaciones v2 completas | Pendiente |
| App.js multiperfil | No integrado |
| Pruebas SQL automatizadas | Pendiente |
| Producción | Se mantiene legacy, sin cambios |

**Decisión:** no fusionar ni desplegar la rama SaaS todavía. Mantener `soundteam-eta.vercel.app` intacta. Costo incremental de este bloque: $0.
