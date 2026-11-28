# Baseline estructural observado de SoundTeam

Fecha de inspección: 2026-11-28  
Rama de trabajo: `saas-multiiglesia`  
Origen: catálogos PostgreSQL consultados mediante operaciones SELECT de solo lectura. No se copiaron filas de negocio, datos personales, usuarios Auth ni objetos Storage.

## Resultado ejecutivo

El esquema actual no se reconstruye desde las migraciones históricas del repositorio. En la base conectada se observan **13 tablas en public**, **19 funciones públicas**, **16 policies RLS**, cinco eventos de triggers en tres triggers y un bucket privado. La tabla `Integrantes` (I mayúscula) y el conjunto legado `teams/events/songs/setlists/assignments` siguen existiendo; no se deben borrar por asumir que están obsoletos.

## Tablas public observadas

- Activas para SoundTeam: `integrantes`, `servicios`, `repertorio`, `mensajes`, `soundteam_claves_temporales`.
- Legadas/no confirmadas como activas: `Integrantes`, `usuarios`, `teams`, `team_members`, `events`, `songs`, `setlists`, `assignments`.

La inspección verbose de tablas confirmó que las tablas de negocio activas mantienen las columnas descritas en `SAAS_PRODUCTION_SCHEMA_READONLY_REVIEW.md`. En particular, `servicios` conserva JSON legacy (`voces`, `instrumentos`, `setlist`), `integrantes` mantiene `user_id`, `email`, `sede_id`, `rol_acceso`, `roles_musicales`, y `mensajes` se relaciona con `servicio_id`.

## Seguridad y ejecución observadas

- Policies: SELECT/INSERT/UPDATE/DELETE para `integrantes`, `servicios`, `repertorio` y `mensajes`; roles objetivo `authenticated`.
- Triggers BEFORE:
  - `soundteam_proteger_integrantes`: INSERT y UPDATE sobre `integrantes`.
  - `soundteam_bloquear_servicio_clave_temporal`: INSERT, UPDATE y DELETE sobre `servicios`.
- Funciones públicas (19): `claim_soundteam_profile`, `postularse_servicio`, `retirar_postulacion_servicio`, `rls_auto_enable`, `soundteam_acceso_habilitado`, `soundteam_actualizar_orden_bloques`, `soundteam_actualizar_perfil`, `soundteam_actualizar_servicio_asignado`, `soundteam_bloquear_servicio_con_clave_temporal`, `soundteam_es_admin_global`, `soundteam_es_lider_de_sede`, `soundteam_es_participante_servicio`, `soundteam_listar_integrantes_visibilidad`, `soundteam_mantener_servicios_meses`, `soundteam_pertenece_a_sede`, `soundteam_proteger_integrantes`, `soundteam_puede_acceder_chat_servicio`, `soundteam_puede_gestionar_repertorio`, `soundteam_puede_gestionar_sede`.
- La mayoría de funciones de autorización son SECURITY DEFINER y propiedad de postgres. Cada una requiere revisión de definición, ACL, search_path y autorización interna antes de trasladarse.
- Bucket `avatars`: privado, 5 MiB, JPEG/PNG/WebP.
- Extensiones relevantes confirmadas: `pgcrypto` 1.3 en schema `extensions`, `pg_cron` 1.6.4 en `pg_catalog`, `pg_stat_statements` 1.11 y `uuid-ossp` 1.1 en `extensions`.

## Migraciones registradas en la base conectada

Las migraciones registradas cubren cambios de SoundTeam del 26 al 28 de noviembre (contraseñas temporales, chat por servicio, avatares, visibilidad por rol, limpieza histórica, servicios múltiples por día y hardening). Esta lista no sustituye los objetos de esquema que nacieron fuera del historial versionado.

## Qué falta para declarar un baseline reproducible

1. Obtener definiciones completas de constraints, índices, secuencias, funciones, triggers, policies, grants y dependencias de extensiones.
2. Reconciliar esos catálogos con los SQL versionados y los borradores SaaS.
3. Separar objetos administrados por Supabase (Auth/Storage) de los objetos propios de SoundTeam.
4. Construir el baseline instalable en una instancia local, sin exportar filas reales.
5. Ejecutar una reconstrucción limpia y comparar manifiestos.
6. Solo después, ejecutar los borradores SaaS en la base local con fixtures sintéticos.

El archivo `supabase/verification/20261128_baseline_manifest_readonly.sql` produce un manifiesto de catálogos sin leer filas de negocio ni secretos. Es una consulta SELECT, apta para comparación local/remota; su salida puede ser extensa por las definiciones de funciones.

## Fixtures de prueba previstos (inventados)

- Organización Alfa: sedes `general` y `norte`.
- Organización Beta: sedes `general` y `sur`.
- Cuenta ficticia A: dos perfiles activos en Alfa y uno en Beta.
- Cuenta ficticia B: administradora de Alfa.
- Cuenta ficticia C: líder de Alfa.
- Cuenta ficticia D: miembro de Beta.
- Servicios en ambas organizaciones, incluso más de un servicio el mismo día.
- Canciones, asignaciones normalizadas y chats completamente ficticios.

Pruebas negativas obligatorias: lectura/escritura con ID del otro tenant, sedes con el mismo nombre, perfil no seleccionado, perfil suspendido, invitación consumida/vencida/revocada, y edición de setlist por músico no asignado.

## Criterio de costo cero

No se crea proyecto Supabase remoto, no se contrata plan, no se habilitan pagos y no se utiliza producción como entorno de pruebas. La ejecución requiere Docker y Supabase CLI en el equipo local; si alguno falta, se detiene el proceso y se busca alternativa gratuita antes de instalar o cambiar nada.

## Estado

- [x] Catálogos remotos consultados solo mediante SELECT/listados.
- [x] Tablas, policies, triggers, funciones y bucket inventariados a nivel resumen.
- [ ] Manifiesto completo contrastado con dump estructural reproducible.
- [ ] Baseline local reconstruido.
- [ ] Fixtures Alfa/Beta cargados en local.
- [ ] Pruebas automáticas ejecutadas.
- [ ] Sin cambios en producción, Supabase remoto ni Vercel.
