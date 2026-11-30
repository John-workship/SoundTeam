# Verificación de esquema real — SaaS multiiglesia

Fecha de revisión: 2026-11-28  
Proyecto consultado: `menaeypgdctjvvubckfh`  
Rama de trabajo: `saas-multiiglesia`

## Alcance y seguridad

Esta revisión utilizó exclusivamente consultas `SELECT` y lectura del catálogo de PostgreSQL. No se ejecutaron migraciones, DDL, RPC de negocio, cambios de políticas, escrituras de datos ni despliegues. Producción no fue modificada.

## Hallazgos confirmados

### Tablas tenant

No existen todavía estas tablas en `public`:

- `organizaciones`
- `sedes`
- `organizacion_miembros`
- `organizacion_invitaciones`

Por tanto, los borradores tenant e invitaciones aún no corresponden a objetos instalados.

### Perfiles

Tabla `public.integrantes`:

- `id`: bigint identity.
- `nombre`: text NOT NULL.
- `sede_id`: text NOT NULL.
- `rol_acceso`: text NOT NULL.
- `email`: text nullable, índice UNIQUE global `integrantes_email_key`.
- `user_id`: uuid nullable, FK a `auth.users(id)`.
- `roles_musicales`: jsonb.
- `nombre_perfil`: text nullable.
- Índice UNIQUE parcial global `integrantes_user_id_unique` sobre `user_id` cuando no es NULL.

Consecuencia: una cuenta Auth no puede vincularse actualmente a más de un perfil y un correo no puede repetirse entre perfiles. No retirar estas restricciones hasta diseñar e implementar las nuevas claves tenant-aware y validar compatibilidad de la aplicación.

### Funciones y triggers

- `claim_soundteam_profile()` es SECURITY DEFINER y vincula perfiles por coincidencia de correo confirmado. Actualiza todos los perfiles que coincidan con ese correo y estén libres o vinculados al mismo usuario. Requiere rediseño para selección explícita de `integrante_id` y organización.
- `soundteam_proteger_integrantes()` bloquea modificaciones de rol, usuario, sede y PIN por usuarios normales; permite operaciones cuando `current_user` es postgres/service_role o el admin global actual. Debe revisarse para el flujo de aceptación de invitación.
- `soundteam_es_admin_global()` identifica al administrador mediante UUID y correo codificados en la función. Debe migrarse a una tabla protegida de administradores de plataforma antes de SaaS público.
- `soundteam_es_lider_de_sede(text)` valida liderazgo por usuario y `sede_id`, sin organización.
- `soundteam_listar_integrantes_visibilidad()` filtra por sede y expone campos según permisos por sede; requiere tenant y selección de perfil.
- `soundteam_actualizar_perfil(text,text)` actualiza todas las filas asociadas a `auth.uid()`; con perfiles múltiples debe recibir y validar el perfil activo.
- `soundteam_puede_acceder_chat_servicio(bigint)` deriva acceso desde helpers de sede y participante; debe incorporar tenant y participante real del servicio.
- El trigger `soundteam_proteger_integrantes` corre BEFORE INSERT/UPDATE.
- El trigger `soundteam_bloquear_servicio_clave_temporal` corre BEFORE INSERT/UPDATE/DELETE en servicios y debe conservarse.

### Criptografía

La extensión `pgcrypto` está instalada en el schema `extensions`, versión 1.3. Esto confirma la extensión, pero aún debe verificarse la disponibilidad y firma exacta de `extensions.gen_random_bytes` y `extensions.digest` antes de validar el borrador de invitaciones.

### Compatibilidad de columnas

Las columnas reales de `servicios` incluyen `setlist jsonb`, `voces jsonb`, `instrumentos jsonb`, `observaciones text`, `cupos_coros integer`, `orden_bloques_setlist text`, `sede_id text`. Estas coinciden con parte del borrador RPC, pero no prueban por sí solas que todas sus operaciones y reglas sean compatibles.

## Bloqueos antes de una prueba aislada

1. Diseñar sustitución segura de los índices únicos globales de email y user_id, con unicidad adecuada por organización y protección contra asignar un perfil a dos usuarios.
2. Rediseñar `claim_soundteam_profile()` para no reclamar automáticamente todos los perfiles por correo.
3. Adaptar el trigger de integrantes al flujo de invitación, sin permitir que el cliente cambie `user_id` libremente.
4. Adaptar `soundteam_actualizar_perfil()`, visibilidad de integrantes, chat y RPC de servicios para recibir un perfil explícito y validar tenant.
5. Confirmar estructura/constraints definitivos de `organizacion_miembros` antes de compilar invitaciones.
6. Verificar las funciones criptográficas en schema `extensions`.
7. Revisar policies RLS y Storage completas en el orden de migración, sin desactivar RLS.
8. Probar con dos organizaciones ficticias en un entorno aislado antes de cualquier despliegue.

## Siguiente paso recomendado

Preparar un verificador SQL de solo lectura que compruebe firmas de funciones criptográficas, policies RLS activas y grants de las funciones críticas. Después, corregir los borradores de invitaciones/RPC contra el esquema confirmado. No ejecutar cambios en producción sin autorización explícita.
