# Plan de transición de autenticación SaaS

Estado: diseño técnico en rama `saas-multiiglesia`. **No implementado. No ejecutar SQL. No desplegar.**

## Objetivo

Pasar del acceso actual —una cuenta Auth que reclama perfiles por coincidencia de correo y espera encontrar una sola fila— a un acceso explícito por invitación y selección de perfil. La transición debe conservar el login de los usuarios actuales hasta que el backend y el frontend estén coordinados.

## 1. Flujo actual confirmado en App.js

En `verificarSesionActiva()`:

1. Obtiene la sesión de Supabase Auth.
2. Revisa `app_metadata.soundteam_must_change_password` y la fecha de vencimiento de la contraseña temporal.
3. Si debe cambiarla, bloquea el acceso normal y exige el cambio.
4. Si ya puede entrar, ejecuta `supabase.rpc("claim_soundteam_profile")`.
5. Consulta `integrantes` por `user_id = session.user.id` y usa `maybeSingle()`.
6. Si no encuentra una fila, muestra que solicite al administrador registrar su correo.

Este flujo no es compatible con varios perfiles por usuario: el claim automático puede vincular perfiles por correo y `maybeSingle()` presupone un único resultado. El índice UNIQUE global actual de `integrantes.user_id` también impide varios perfiles por cuenta.

## 2. Reglas que no se deben romper

- La comprobación de contraseña temporal ocurre antes de permitir el acceso a invitaciones o a la selección de perfil.
- Una contraseña temporal vencida sigue bloqueando el acceso y exige solicitar otra al administrador.
- No eliminar ni relajar la protección de contraseñas temporales.
- La selección de perfil no concede permisos por sí sola; cada RPC/RLS valida la membresía y el perfil contra `auth.uid()`.
- Una cuenta puede tener varios perfiles, incluso en una misma organización.
- Un perfil concreto solo puede estar vinculado a una cuenta Auth a la vez.
- El correo de `integrantes` deja de ser mecanismo de identidad/reclamación automática. Se usa únicamente como dato de contacto o destino de invitación.
- No modificar `claim_soundteam_profile()` hasta que exista una ruta nueva completa y probada en un entorno desechable.

## 3. Flujo de autenticación objetivo

### A. Inicio de sesión

1. Autenticar mediante Supabase Auth.
2. Leer `app_metadata` y aplicar la validación actual de contraseña temporal.
3. Si la contraseña temporal está pendiente, mostrar el flujo de cambio y no consultar organizaciones ni aceptar invitaciones.
4. Si ya está habilitado, consultar una RPC de solo lectura que devuelva únicamente las membresías activas del usuario autenticado.
5. Si no hay membresías, mostrar estado de cuenta sin perfil y explicar que debe solicitar invitación. No intentar reclamar por correo.
6. Si hay una membresía, seleccionar ese perfil automáticamente.
7. Si hay varias, mostrar selector de organización + sede + nombre del perfil + rol.
8. Al seleccionar, guardar solo la preferencia de perfil activo y cargar los datos de ese contexto. El backend valida cada operación.

### B. Aceptar invitación

1. El usuario inicia sesión con la cuenta que tiene el correo destinatario.
2. Completa el cambio de contraseña temporal, si aplica.
3. Introduce o abre el token de invitación.
4. La RPC valida sesión, correo Auth, token hash, estado, expiración y perfil no reclamado.
5. La RPC vincula únicamente el `integrante_id` invitado y crea/activa su membresía.
6. La invitación se consume en la misma transacción.
7. La app vuelve a consultar las membresías y permite seleccionar el nuevo perfil.

La aceptación no debe usar escrituras directas desde el cliente ni credenciales `service_role`.

## 4. Cambios de backend previos al frontend

Orden obligatorio:

1. Preparar una base Supabase desechable con el esquema realista y datos ficticios de dos organizaciones.
2. Definir la unicidad nueva de `integrantes.user_id`: permitir varios perfiles por usuario, pero impedir que un mismo perfil se vincule a dos usuarios. No quitar el índice actual hasta probar el reemplazo y todos sus consumidores.
3. Revisar `integrantes.email`: su UNIQUE global puede impedir correos repetidos entre perfiles. Definir una alternativa tenant-aware compatible; no eliminarlo a ciegas.
4. Revisar el trigger `soundteam_proteger_integrantes`. Debe permitir que la RPC de aceptación vincule el perfil correcto, pero seguir rechazando cambios de `user_id` desde el cliente y cambios no autorizados de rol/sede.
5. Confirmar constraints y columnas reales de `organizacion_miembros`; no asumirlas por el borrador.
6. Corregir el borrador de invitaciones:
   - no intentar persistir el estado vencido y luego lanzar una excepción en la misma transacción, porque el UPDATE se revierte;
   - validar formato/longitud del token y correo verificado;
   - asegurar que los errores de trigger no bloqueen la aceptación legítima;
   - comprobar atomicidad, doble aceptación y conflicto de membresía;
   - definir limpieza de invitaciones vencidas sin depender de una transacción abortada.
7. Crear RPC de listado de membresías que derive el usuario de `auth.uid()`, sin aceptar un user_id arbitrario.
8. Implementar RPC de selección/validación de perfil y mantener toda autorización en servidor.
9. Revisar funciones de contraseña temporal y `soundteam_acceso_habilitado()` en el entorno aislado; no cambiar su semántica sin pruebas.

## 5. Transición compatible de App.js

No hacer un reemplazo parcial del login. El cambio de frontend se hará en una sola fase coordinada, cuando las RPC v2 y las tablas estén probadas:

- Mantener la comprobación de sesión y contraseña temporal.
- Sustituir el claim automático por una consulta de membresías activas.
- Sustituir la consulta `integrantes.eq("user_id", ...).maybeSingle()` por el selector basado en membresías.
- Introducir estado explícito para organización y perfil activos.
- Pasar `p_integrante_id` a cada RPC que opere en nombre del perfil.
- Al cambiar de perfil/organización, limpiar datos en memoria de la selección anterior antes de cargar los nuevos.
- Manejar sesión sin membresías, una membresía, varias membresías y membresía suspendida.
- Mantener la ruta anterior temporalmente solo en una ventana de compatibilidad controlada; retirarla después de verificar que no quedan clientes llamando al claim antiguo.

No reescribir App.js completo. Antes de editar, inventariar todas las consultas y RPC que dependen del usuario/perfil único.

## 6. Pruebas obligatorias en entorno desechable

- Cuenta con dos perfiles en la misma organización.
- Cuenta con perfiles en dos organizaciones.
- Correo de invitación distinto al correo Auth.
- Correo Auth no confirmado, si el producto exige confirmación.
- Perfil ya vinculado a otra cuenta.
- Token incorrecto, vencido, revocado y consumido.
- Dos aceptaciones simultáneas del mismo token.
- Contraseña temporal pendiente o vencida.
- Trigger bloquea escrituras directas del cliente, pero permite la aceptación segura.
- Suspensión de un perfil sin afectar los demás perfiles de la misma cuenta.
- Intentos de leer/editar recursos de otra organización con IDs conocidos.
- Repertorio, servicios, asignaciones, chat, avatares y Storage con cambio de perfil.

Criterio de aprobación: todas las denegaciones ocurren en servidor, RLS permanece activo y las funcionalidades actuales no se pierden.

## 7. Entrega de invitaciones durante el piloto

El borrador actual devuelve el token en claro una sola vez y no envía correo. Para pruebas aisladas puede usarse entrega manual controlada, sin registrar el token en logs ni analítica. Para producción se debe definir un canal confiable de entrega. Nunca incluir `service_role` en App.js ni en el navegador.

## 8. Fuera de alcance

Este plan no crea ni modifica tablas, índices, funciones, triggers, políticas RLS o datos. No modifica `App.js`, Supabase ni Vercel. No incorpora pagos, pasarelas ni suscripciones. Todo sigue pendiente de pruebas y aprobación expresa.
