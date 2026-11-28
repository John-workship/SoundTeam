# Entorno desechable para validar SoundTeam SaaS

Estado: diseño y preflight. **No creado ni ejecutado**. Rama: `saas-multiiglesia`.

## Objetivo y límites

Validar el modelo multiorganización, perfiles múltiples, invitaciones, RPC y RLS sin tocar producción, sin crear un proyecto Supabase en la nube y sin incurrir en costos.

La opción preferida es un Supabase local mediante Supabase CLI + Docker, aislado del proyecto real. No se conectará a `menaeypgdctjvvubckfh` ni se reutilizarán sus credenciales.

## Hallazgo del repositorio

En la rama revisada:

- Existe `package.json` para Expo, pero no define scripts de Supabase.
- No existe `supabase/config.toml`.
- `supabase/migrations` conserva siete migraciones de hardening/seguridad del 27 de noviembre. Los borradores SaaS están en `supabase/drafts/migrations/`. No existe una migración inicial que cree desde cero todas las tablas y objetos base de SoundTeam, por lo que el historial no reconstruye por sí solo el esquema actual.
- Los borradores dependen de objetos ya existentes: `integrantes`, `servicios`, `repertorio`, `mensajes`, Auth, Storage, triggers, funciones, roles y policies.
- El README todavía describe el vínculo antiguo por coincidencia de correo; no debe usarse como procedimiento de instalación del nuevo flujo.

**Conclusión:** las migraciones históricas ayudan a documentar cambios, pero no son un baseline completo. No es seguro ejecutar `supabase start` y aplicar los borradores esperando obtener una copia funcional. Primero hace falta un baseline fiel del esquema vigente.

## Arquitectura del entorno

### Separación obligatoria

- Producción: proyecto actual, solo lectura cuando sea imprescindible.
- Desarrollo frontend: rama `saas-multiiglesia`.
- Base desechable: Supabase local en Docker, con Auth y Storage locales.
- Datos: organizaciones, usuarios, perfiles, servicios, repertorio y mensajes completamente ficticios.
- Variables locales: URL y publishable/anon key generadas por Supabase local.
- Prohibido copiar `service_role`, JWT secret o credenciales de producción a archivos locales o variables `EXPO_PUBLIC_*`.

No crear proyecto Supabase remoto ni activar servicios pagos.

### Fase 1 — Baseline

1. Obtener una definición estructural del esquema actual: tablas, columnas, constraints, índices, funciones, triggers, policies, grants, buckets y configuración necesaria de Auth.
2. Exportar solo estructura, sin filas personales ni secretos.
3. Revisar y sanear el dump para que pueda instalarse en un entorno local Supabase; los objetos administrados por Supabase deben dejarse a la plataforma local cuando corresponda.
4. Documentar dependencias externas y extensiones.
5. Comparar el resultado con `docs/SAAS_PRODUCTION_SCHEMA_READONLY_REVIEW.md` y el preflight SQL.

No importar datos reales de integrantes ni cuentas reales. Crear fixtures ficticios.

### Fase 2 — Levantar entorno local

Cuando el baseline esté revisado y Docker esté disponible:

1. Instalar/usar Supabase CLI compatible.
2. Crear `supabase/config.toml` para el proyecto local.
3. Arrancar Supabase local.
4. Aplicar baseline y comprobar Auth, Storage, extensiones, roles y RLS.
5. Ejecutar el preflight de solo lectura.
6. Guardar versión del CLI, Docker, fecha y resultado.

No ejecutar ningún comando que apunte al proyecto remoto. No usar `supabase link` contra producción.

### Fase 3 — Fixtures ficticios

Crear dos organizaciones independientes:

- Alfa: sedes `general` y `norte`.
- Beta: sedes `general` y `sur`.

Cuentas Auth ficticias:
- Usuario A: dos perfiles en Alfa y uno en Beta.
- Usuario B: administrador de Alfa.
- Usuario C: líder de Alfa.
- Usuario D: miembro de Beta.

Perfiles ficticios adicionales:
- Un perfil pendiente sin `user_id` para invitación.
- Un perfil ya vinculado a otra cuenta para probar rechazo.
- Perfiles con el mismo correo de contacto solo después de validar la nueva estrategia de unicidad de email.

Crear servicios, repertorio y mensajes ficticios en ambas organizaciones. No reutilizar nombres, emails, UUID ni contenido personal de producción.

### Fase 4 — Orden de pruebas

1. Aplicar la fundación tenant en la base local y comprobar backfill ficticio.
2. Validar constraints e índices para múltiples perfiles:
   - varios `integrantes.user_id` pueden compartir un mismo Auth user;
   - cada perfil individual solo puede pertenecer a un usuario;
   - un perfil no puede tener membresías duplicadas en la misma organización.
3. Corregir y probar trigger de protección de integrantes.
4. Probar invitaciones válidas, correo distinto, token inválido, vencido, revocado y consumido.
5. Probar aceptación concurrente y confirmar una sola vinculación.
6. Probar selección de perfil y autorización en RPC.
7. Probar RLS con IDs conocidos de la otra organización.
8. Probar chat, servicios, repertorio, avatares y Storage.
9. Ejecutar pruebas de regresión de las funciones actuales.

## Hallazgos que bloquean la ejecución de los borradores

### 1. Falta baseline local

Sin esquema completo no podemos saber si las funciones, columnas, roles, triggers y policies del proyecto local coinciden con los que requieren los borradores.

### 2. Índices globales de perfiles

El índice UNIQUE parcial actual de `integrantes.user_id` impide varios perfiles por cuenta. El reemplazo debe garantizar que el mismo perfil no se vincule a dos usuarios, sin imponer unicidad global de usuario.

El índice UNIQUE global de `integrantes.email` también debe revisarse. El correo no debe ser clave de identidad ni impedir sin análisis que una persona tenga perfiles distintos.

### 3. Trigger de protección

El trigger `soundteam_proteger_integrantes` debe permitir únicamente el vínculo efectuado por el flujo confiable de aceptación. No se debe resolver quitando la protección o permitiendo al cliente actualizar `user_id`.

### 4. Expiración de invitaciones

El borrador actual actualiza el estado a `vencida` y luego lanza una excepción en la misma transacción. El UPDATE se revierte. Debe cambiarse el diseño: por ejemplo, devolver error sin intentar persistir el estado, o realizar la limpieza por un proceso separado que no aborte la operación.

### 5. Integridad entre tenant y perfil

Las relaciones deben impedir que una membresía vincule un perfil de otra organización. La validación de RPC no sustituye constraints de integridad cuando puedan expresarse en el esquema.

### 6. Propiedad de funciones privadas

Los helpers en esquema `private` deben probarse con los propietarios y privilegios reales de las RPC públicas. No conceder acceso directo a `anon` o `authenticated` al esquema o helpers internos.

## Criterios para declarar el entorno listo

- [ ] Supabase local arranca y se identifica inequívocamente como local.
- [ ] No hay variables ni secretos de producción en el entorno.
- [ ] Baseline estructural completo y revisado.
- [ ] Auth, Storage, extensiones, roles, triggers y RLS funcionan.
- [ ] Fixtures totalmente ficticios.
- [ ] Las pruebas positivas y negativas se ejecutan contra la base local.
- [ ] Se guardan resultados reproducibles.
- [ ] No se han modificado producción ni Vercel.

## Fuera de alcance

Este documento no crea la configuración local, no instala Docker ni Supabase CLI, no ejecuta SQL, no modifica App.js, no crea proyectos remotos y no despliega. La creación del baseline y los fixtures se hará solo después de validar el esquema y el entorno local.
