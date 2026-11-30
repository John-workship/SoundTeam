# Revisión adicional de integridad de invitaciones — 30 de noviembre de 2026

## Hallazgos y correcciones aplicadas

La revisión cruzada entre invitaciones, integrantes y claves compuestas detectó tres controles que faltaban:

1. **Correo del perfil destino:** antes de la corrección, el administrador podía emitir una invitación para un email distinto al guardado en el perfil. Ahora el email normalizado debe coincidir con `integrantes.email`.
2. **Perfiles privilegiados:** un perfil legado marcado como admin/líder podía entrar por el flujo de invitación de miembro. Ahora la creación rechaza perfiles cuyo `rol_acceso` legado sea admin, administrador, lider o líder. El ascenso de privilegios debe ser una operación administrativa separada y auditada.
3. **Auditoría cross-tenant:** los IDs del perfil creador y revocador ahora tienen claves foráneas compuestas con `organizacion_id`, evitando que una invitación de una iglesia registre un actor de otra.

También se añadió una constraint para que el digest SHA-256 almacenado sea exactamente hexadecimal de 64 caracteres.

## CI: fallo real y corrección

La primera ejecución del parser SQL llegó correctamente al control estático (éxito), pero falló al instalar `pglast==7.7`: esa versión no está disponible en el índice de paquetes configurado por el runner. Se cambió a `pglast==7.20`, que sí figura entre las versiones disponibles. La ejecución de la versión corregida está en cola/en curso; no se declara éxito hasta ver el resultado final.

## Estado de validación

- Controles estáticos previos: pasaron en la ejecución 35.
- Instalación del parser en ejecución 35: falló por pin de versión inexistente.
- Parser SQL: no llegó a ejecutarse en esa ejecución.
- Build Expo: omitido por el fallo previo.
- Nueva ejecución con pglast 7.20: pendiente de resultado.
- No hay aún compilación PL/pgSQL ni pruebas de ejecución PostgreSQL.

## Límites que siguen vigentes

Este SQL continúa siendo borrador aislado y termina en ROLLBACK. Las restricciones compuestas dependen de la fundación SaaS y del baseline real. La invitación aún devuelve el token al administrador que la crea; no debe activarse hasta sustituirlo por entrega confiable y pruebas de concurrencia/rollback.

No se modificó Supabase remoto, Auth, Storage, cron, App.js ni producción.
