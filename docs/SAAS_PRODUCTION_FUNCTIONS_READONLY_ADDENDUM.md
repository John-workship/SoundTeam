# Addendum de funciones y triggers — lectura de producción

Fecha: 2026-11-28  
Proyecto: SoundTeam / `menaeypgdctjvvubckfh`  
Alcance: `pg_get_functiondef` de cinco funciones públicas, con UUID y correo del administrador global redactados. Solo lectura.

## 1. `claim_soundteam_profile()`

Confirmado:
- Requiere sesión Auth y `soundteam_acceso_habilitado()`.
- Consulta `auth.users` y exige correo confirmado.
- Actualiza todas las filas de `integrantes` cuyo email normalizado coincide y cuyo `user_id` está vacío o ya pertenece al usuario.
- No limita la operación a un perfil, organización ni invitación.

Riesgo: reclamación masiva por correo. No debe permanecer como flujo de inicio de sesión después de habilitar invitaciones/perfiles múltiples. Debe retirarse de App.js y revocarse/reemplazarse de forma coordinada.

## 2. `soundteam_proteger_integrantes()`

Comportamiento real:
- Si hay sesión Auth y el acceso temporal no está habilitado, rechaza la operación.
- Si `current_user` es `postgres` o `service_role`, permite la operación completa.
- Si el usuario es admin global, permite la operación completa.
- En INSERT de líder, fuerza `rol_acceso='miembro'`, `user_id=NULL` y `pin=NULL`.
- En UPDATE de líder, exige que sea líder de la sede antigua y bloquea cambios de rol, user_id, sede y PIN.
- Si el perfil ya está vinculado, también bloquea cambiar su email.

Consecuencia importante: una RPC SECURITY DEFINER cuyo propietario efectivo sea `postgres` puede pasar por la excepción del trigger. Por tanto, la seguridad de la aceptación de invitaciones y de cualquier otra función privilegiada depende de validar internamente organización, perfil, sesión, correo y estado. No basta con confiar en el trigger.

No quitar ni debilitar el trigger. Debe añadirse validación tenant-aware y pruebas que confirmen el propietario efectivo de cada RPC.

## 3. `soundteam_acceso_habilitado()`

Confirma que:
- existe `auth.uid()`;
- el claim `app_metadata.soundteam_must_change_password` no es `true`;
- no existe fila activa en `soundteam_claves_temporales` para el usuario.

Este control debe mantenerse antes de aceptar invitaciones, seleccionar perfiles y ejecutar acciones protegidas. No cambiar la semántica sin pruebas de contraseñas temporales vigentes y vencidas.

## 4. `soundteam_es_admin_global()`

Confirma una comparación contra UUID y correo codificados en la función. Los valores se omitieron de este documento. Para SaaS debe sustituirse por `administradores_plataforma` protegida; no asignar ese rol automáticamente a usuarios.

## 5. `soundteam_mantener_servicios_meses()`

Comportamiento real:
- Usa la fecha local de Bogotá.
- Borra todos los servicios con `fecha` válida anterior al primer día del mes actual, sin limitar por organización.
- Genera cuatro meses de martes, jueves, sábado y domingo.
- Itera una lista fija de sedes: `general`, `norte`, `sur`, `occidente`.
- Evita duplicar por combinación actual `sede_id + fecha`.
- Inserta sin `organizacion_id`, porque el modelo tenant aún no existe en producción.

Riesgo crítico: la función no es multi-tenant y su DELETE es global. Antes de migrarla se necesita política explícita de retención histórica, iteración por organizaciones/sedes activas, clave anti-duplicados tenant-aware y prueba de no afectar datos ajenos.

## 6. Cron

El job activo `soundteam-generar-servicios` ejecuta la función anterior diariamente a las 05:00 UTC. No se cambió el cron.

## 7. Implicaciones para el borrador de invitaciones

- La RPC de aceptación debe validar cada condición internamente porque puede ejecutarse como propietario privilegiado y el trigger permite a `postgres` modificar `user_id`.
- La función de aceptación debe bloquear la invitación y el perfil, comprobar correo Auth confirmado, tenant, perfil libre y estado, y consumir la invitación atómicamente.
- El propietario real de la nueva RPC debe comprobarse en el entorno desechable.
- Ninguna otra RPC SECURITY DEFINER debe aprovechar la excepción para realizar cambios de perfiles sin validación tenant-aware.

## 8. Estado

Consulta de solo lectura. No se ejecutó ninguna función de negocio, no se modificó el trigger, no se alteró el cron ni se cambió producción.
