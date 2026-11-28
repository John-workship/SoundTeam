# Verificación de RLS y criptografía — lectura de producción

Fecha: 2026-11-28  
Proyecto: `menaeypgdctjvvubckfh`  
Rama: `saas-multiiglesia`

## Seguridad de ejecución

Se consultaron catálogos de PostgreSQL mediante SELECT. No se alteró ninguna tabla, policy, función, dato ni despliegue.

## RLS

RLS está habilitado en las cinco tablas revisadas:

- `integrantes`
- `servicios`
- `repertorio`
- `mensajes`
- `soundteam_claves_temporales`

En las cinco, `FORCE ROW LEVEL SECURITY` está desactivado. Esto no implica por sí solo una vulnerabilidad, pero debe considerarse junto con propietarios de tablas y funciones SECURITY DEFINER.

Las policies existentes de integrantes, servicios, repertorio y mensajes siguen autorizando por sede mediante helpers actuales. No incluyen todavía `organizacion_id`. Por tanto, no son suficientes para aislar organizaciones SaaS.

Observaciones concretas:

- Integrantes: SELECT/INSERT/UPDATE/DELETE dependen de admin global, líder y sede. La policy DELETE tiene una excepción por correo literal.
- Servicios: SELECT y escrituras dependen de pertenencia/gestión de sede.
- Repertorio: lectura por sede; escritura según helper de gestión de repertorio por sede.
- Mensajes: requieren `servicio_id` y autorizan mediante acceso al chat del servicio, participante y/o líder de sede.
- No se detectaron policies para las tablas tenant porque esas tablas aún no existen.
- `soundteam_claves_temporales` tiene RLS habilitado; no se incluyó ninguna policy de acceso directo en el conjunto de resultados.

## Criptografía de invitaciones

Confirmado en schema `extensions`:

- `extensions.gen_random_bytes(integer)` retorna bytea.
- `extensions.digest(bytea,text)` retorna bytea.
- `extensions.digest(text,text)` retorna bytea.
- La extensión pgcrypto está instalada.

Esto confirma disponibilidad de las funciones necesarias para generar y hashear tokens, pero no valida aún el borrador completo de invitaciones ni sus permisos efectivos dentro de una función SECURITY DEFINER.

## Conclusión

No se deben aplicar todavía las nuevas tablas ni las RPC de invitación. El siguiente diseño debe sustituir gradualmente las autorizaciones por sede por comprobaciones de organización + sede + perfil seleccionado, manteniendo RLS activo y preservando las policies actuales hasta tener una migración completa, reversible y probada.
