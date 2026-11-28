# Revisión estática adicional — autorización por perfil y política de costo cero

Fecha: 2026-11-28  
Rama: `saas-multiiglesia`  
Estado: hallazgos de revisión estática; no se ejecutó SQL ni se modificó producción.

## Alcance

Se revisaron los borradores de fundación tenant, helpers de autorización, RPC/triggers, invitaciones, helper de perfil seleccionado, integridad relacional e índices multiperfil. La revisión es de código SQL versionado; no sustituye una ejecución en PostgreSQL local.

## Hallazgos bloqueantes

### 1. Los helpers tenant públicos autorizan por cualquier perfil del usuario, no por el perfil seleccionado

En `20261128170000_tenant_authorization_helpers_draft.sql`, `soundteam_puede_ver_sede(uuid,text)` y `soundteam_puede_gestionar_sede(uuid,text)` consultan todas las membresías activas de `auth.uid()`. Si una misma cuenta tiene dos perfiles en una organización, uno de líder en sede Norte y otro de miembro en sede Sur, el helper puede conceder alcance a Norte aunque el usuario haya seleccionado el perfil de Sur.

Esto contradice el contrato de perfil explícito y hace que el selector sea solo visual para esas rutas.

**Corrección requerida:** las policies y RPC de negocio deben validar el `integrante_id` activo seleccionado en cada operación. Los helpers deben recibir `p_integrante_id` o ser llamados desde wrappers que ya validaron el perfil concreto. No inferir el perfil mediante `LIMIT 1`, `MIN(id)` ni la unión de permisos de todos los perfiles.

### 2. Falta el bloqueo de contraseña temporal en los helpers públicos

Los helpers `soundteam_es_miembro_organizacion`, `soundteam_puede_ver_sede` y `soundteam_puede_gestionar_sede` no llaman a `soundteam_acceso_habilitado()`. El borrador del helper privado seleccionado sí lo comprueba, pero los helpers públicos podrían ser usados por policies o RPC sin pasar por ese control.

**Corrección requerida:** mantener el bloqueo de contraseña temporal en cada punto de entrada de datos y escritura. No asumir que otra pantalla o el frontend ya lo verificó.

### 3. Los helpers de autorización están en el esquema expuesto `public`

El borrador crea funciones `SECURITY DEFINER` en `public` y concede `EXECUTE` a `authenticated`. Aunque revoca `PUBLIC` y `anon`, siguen siendo endpoints invocables por clientes autenticados. La respuesta booleana permite consultar el alcance de autorización y aumenta la superficie expuesta.

**Corrección requerida:** mover la lógica interna a `private` y exponer solo RPC mínimas necesarias. Cada wrapper público debe comprobar `auth.uid()`, cambio de contraseña temporal, perfil seleccionado, organización, recurso y rol. Las policies deben usar funciones con permisos compatibles sin conceder acceso general a los helpers internos.

### 4. El flujo de invitación y la restricción multiperfil siguen condicionados por cambios coordinados

La aceptación de invitación escribe `integrantes.user_id`, pero el índice UNIQUE global actual impide que una cuenta tenga más de un perfil. El borrador de índices multiperfil elimina esa restricción y solo es seguro después de retirar el claim automático por email y reforzar el trigger.

**Corrección requerida:** mantener el orden de liberación documentado: nuevo login/listado y selector, RPC v2, trigger seguro, pruebas; solo después cambiar índices. No adelantar el borrador de índices.

### 5. No hay todavía una prueba reproducible del baseline

Los SQL de verificación comprueban partes de la fundación, pero no prueban todavía el modelo completo de autorización por perfil seleccionado, cambio de perfil, IDs cruzados, funciones `SECURITY DEFINER`, ACL, Storage y regresión funcional.

**Corrección requerida:** ampliar la suite local para probar como mínimo:
- usuario con dos perfiles en la misma organización y permisos diferentes;
- selección del perfil miembro y rechazo de acciones reservadas al perfil líder;
- cambio al perfil líder y acceso solo a su sede;
- contraseña temporal pendiente deniega lecturas y escrituras;
- llamada directa a RPC con `integrante_id` ajeno;
- usuario de Alfa intenta leer/editar recursos de Beta;
- miembro intenta elevar su rol o cambiar `user_id`;
- chat de un servicio ajeno y modificación de mensajes ajenos;
- Storage de avatares fuera de la carpeta Auth permitida.

## Reglas de costo cero

- No crear proyectos Supabase remotos adicionales.
- No contratar planes, add-ons, bases de datos, correo transaccional, monitoreo ni almacenamiento.
- No incorporar pasarelas, checkout, suscripciones ni cobros.
- Priorizar Supabase local + Docker para pruebas; los límites de los niveles gratuitos de proveedores no son capacidad ilimitada y pueden cambiar.
- No introducir un servicio externo de correo para invitaciones. Mientras no exista un canal gratuito seguro y verificable, la entrega de invitaciones queda manual y controlada, sin exponer tokens en logs.
- Mantener límites de uso y almacenamiento por organización como política de producto solo cuando estén implementados y medidos; no prometer capacidad ilimitada.
- Si una función no cabe de forma segura en el nivel gratuito, se aplaza o se limita. No se activa una prueba que requiera tarjeta ni se habilita cobro automático.

## Estado

- No se ejecutó ningún SQL.
- No se alteró Supabase remoto, Auth, Storage, RLS ni datos.
- No se modificó `App.js`.
- No se desplegó ni fusionó la rama.
- Este documento registra bloqueos de diseño que deben resolverse antes de preparar una migración ejecutable.
