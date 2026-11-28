# Contrato de invitaciones y selección de perfil

Estado: diseño funcional y de seguridad. **No implementado; no ejecutar cambios en producción.**

## 1. Decisión aprobada

Una misma cuenta Auth puede tener varios perfiles dentro de una iglesia y también pertenecer a varias iglesias. Cada perfil corresponde a un registro concreto de `integrantes` y conserva su propia sede, rol de acceso y roles musicales.

Al entrar, el usuario selecciona la combinación organización + perfil con la que trabajará. La selección controla la experiencia de la interfaz, pero **no es una autorización**: el servidor vuelve a validar usuario, perfil, organización, sede y recurso en cada operación.

## 2. Identidad y relación de datos

- `auth.users.id`: identidad de inicio de sesión.
- `organizaciones.id`: iglesia/tenant.
- `integrantes.id`: perfil individual dentro de una iglesia, con sede y permisos propios.
- `organizacion_miembros.id`: relación activa entre organización, usuario Auth y perfil de integrante.
- Una persona puede tener varias filas en `organizacion_miembros`, incluso dentro de la misma organización, siempre que cada fila apunte a un perfil distinto.
- La unicidad esperada es `(organizacion_id, integrante_id)`; no debe imponerse unicidad global de `auth_user_id`.
- Un perfil no se puede vincular a dos usuarios Auth simultáneamente, salvo que exista una decisión explícita futura de perfiles compartidos (no contemplada).

Campos funcionales mínimos de la membresía:
`id, organizacion_id, auth_user_id, integrante_id, estado, created_at, updated_at`.
Estados previstos según el esquema actual: `activo`, `invitado`, `suspendido`. La revocación de acceso se representa como `suspendido`; no agregar un nuevo estado sin migración coordinada.
La membresía debe coincidir con el `user_id` del perfil y la organización del recurso. No basta con que coincida el correo.

## 3. Flujo de invitación

### Quién puede invitar
- Solo el administrador autorizado de la organización puede crear invitaciones y asignar el perfil/rol inicial.
- Líderes y miembros no pueden crear usuarios, invitar, cambiar roles ni administrar membresías, salvo que se implemente un permiso específico y auditable en otra fase.
- El administrador de plataforma de Impulso es una identidad separada; no se concede por pertenecer a una iglesia.

### Crear invitación
1. El administrador selecciona un perfil existente sin usuario vinculado o crea el perfil pendiente.
2. Especifica el correo de destino y confirma organización, sede y rol que tendrá ese perfil.
3. El servidor verifica que el administrador puede gestionar esa organización y que el perfil pertenece a ella.
4. Se genera un token aleatorio criptográficamente seguro de al menos 32 bytes.
5. Se almacena únicamente SHA-256 del token; nunca el token en claro.
6. La invitación queda asociada a organización, perfil, correo normalizado, creador, fecha de creación y vencimiento.
7. El enlace se entrega al destinatario por el canal de invitación. El token no se registra en logs ni se devuelve después de su creación.

Vencimiento inicial propuesto: 72 horas. El administrador puede revocar y emitir una nueva invitación. No se reutilizan tokens.

### Aceptar invitación
1. El destinatario inicia sesión o crea su cuenta Auth mediante el flujo oficial de Supabase.
2. La función de aceptación recibe el token y exige una sesión Auth válida.
3. Normaliza el correo de la sesión y lo compara con el correo destino de la invitación.
4. Calcula el hash del token y localiza una invitación pendiente, no vencida ni revocada.
5. En una única transacción bloquea la invitación, valida que el perfil siga disponible y que pertenezca a la organización indicada, vincula el perfil al usuario Auth y marca la invitación como consumida.
6. La operación es de un solo uso: dos aceptaciones simultáneas no pueden crear dos vínculos.
7. Si el usuario ya tiene otros perfiles, estos se conservan; aceptar una invitación no reemplaza ni elimina membresías anteriores.

No se debe implementar la aceptación desde el cliente con escrituras directas a tablas protegidas. La operación debe ejecutarse en una función/endpoint confiable o RPC cuidadosamente autorizada. La clave `service_role` nunca se incluye en la app.

### Tabla de invitaciones propuesta
Nombre: `organizacion_invitaciones`.

Campos funcionales:
- `id` UUID.
- `organizacion_id` UUID, obligatorio.
- `integrante_id` bigint, obligatorio (el ID actual de `integrantes` es bigint).
- `email_normalizado` text, obligatorio.
- `token_hash` text, obligatorio y único.
- `estado` text: `pendiente`, `aceptada`, `revocada`, `vencida`.
- `created_by` UUID Auth, obligatorio.
- `created_at`, `expires_at`.
- `redeemed_by` UUID Auth nullable.
- `redeemed_at` timestamptz nullable.
- `revoked_by` UUID Auth nullable.
- `revoked_at` timestamptz nullable.

Restricciones:
- El perfil debe pertenecer a la misma organización.
- Una invitación pendiente por perfil/correo como máximo; al reenviar, revocar la anterior.
- No permitir aceptar si el perfil ya está vinculado a otra cuenta.
- No aceptar invitaciones vencidas, revocadas o consumidas.
- No exponer el hash ni permitir lectura pública de la tabla.
- Guardar auditoría de creador, aceptante y revocación.

## 4. Inicio de sesión y selector de perfil

Después de autenticar:
1. Consultar las membresías activas del usuario desde una vista/RPC que solo devuelva sus propias filas.
2. Si no tiene membresías activas, mostrar un estado claro: cuenta sin perfil asignado; solicitar invitación al administrador. No crear perfiles automáticamente por coincidencia de correo.
3. Si tiene una sola membresía, seleccionarla automáticamente.
4. Si tiene varias, mostrar un selector con nombre de iglesia, sede, nombre del perfil y rol. No mostrar datos de otras organizaciones.
5. Al cambiar organización/perfil, limpiar el estado local de datos de la organización anterior y volver a cargar todo desde el servidor.
6. Recordar la última selección solo como preferencia local; comprobar siempre que la membresía siga activa.
7. Si se revoca o suspende la membresía activa, bloquear operaciones inmediatamente y pedir seleccionar otro perfil autorizado o contactar al administrador.

La app debe mostrar claramente la organización y el perfil activos para evitar operar en la sede equivocada.

## 5. Contrato obligatorio de autorización

- Las RPC que actúan en nombre de un perfil deben recibir `p_integrante_id`.
- El servidor valida que exista una membresía activa con:
  - `auth_user_id = auth.uid()`
  - `integrante_id = p_integrante_id`
  - `organizacion_id` igual al tenant del recurso
  - `estado = 'activo'`
- Para operaciones sobre servicios, además valida que el servicio pertenezca a esa organización y que el perfil tenga permiso en su sede.
- Para mensajes, validar la participación/permisos del servicio y organización; no basta con conocer `servicio_id`.
- Nunca confiar en `organizacion_id`, `sede_id`, `rol_acceso`, correo ni nombre enviados por el cliente como prueba de autorización.
- La UI puede ocultar acciones, pero RLS/RPC deben impedirlas también si se llama directamente a Supabase.
- Las operaciones antiguas no se deben cambiar de firma hasta adaptar y probar todos sus consumidores en la app. Preferir funciones versionadas o despliegue coordinado.

## 6. Comportamiento de roles

- `admin`: administra integrantes, invitaciones, roles y configuración de su organización.
- `lider`: gestiona las funciones ministeriales que ya tenga autorizadas, pero no crea cuentas ni cambia roles por defecto.
- `miembro`/invitado: participa y administra contenido musical según permisos actuales, sin administración de usuarios.
- Los permisos se aplican al perfil seleccionado, no a toda la persona. Un usuario puede ser líder en una sede y miembro en otra.
- Los roles musicales siguen siendo atributos del perfil; no se mezclan entre perfiles.

Los nombres exactos de roles deben mapearse a los valores existentes de la base de datos antes de implementar.

## 7. Cambios necesarios antes de conectar el frontend

1. Confirmar esquema real de `integrantes` y `organizacion_miembros` en staging.
2. Resolver la unicidad global actual de `integrantes.user_id` y `integrantes.email` mediante una migración compatible, sin eliminar restricciones a ciegas.
3. Crear tabla de invitaciones y sus índices/restricciones.
4. Implementar creación, revocación y aceptación atómica de invitaciones.
5. Reemplazar el claim automático por correo por un flujo de invitación explícita.
6. Adaptar RPC de perfil, postulaciones, setlist, visibilidad y chat para recibir/validar `p_integrante_id`.
7. Corregir trigger de integrantes y políticas RLS para validar tenant.
8. Implementar selector de organización/perfil y limpieza del estado al cambiar.
9. Probar con dos organizaciones aisladas, dos perfiles del mismo usuario en una organización y un usuario con perfiles en organizaciones distintas.
10. Solo después de pruebas, presentar un plan de migración a producción para aprobación expresa.

## 8. Casos de prueba obligatorios

- Un usuario con dos perfiles en una iglesia puede cambiar entre ellos; sede y rol cambian según el perfil.
- Un usuario con perfiles en dos iglesias no puede leer ni modificar datos de la otra iglesia usando IDs conocidos.
- Un miembro no puede invitar ni cambiar roles aunque invoque RPC directamente.
- Un líder no puede administrar usuarios por defecto.
- Un perfil vinculado a otra cuenta no puede ser reclamado.
- Un token vencido, revocado, incorrecto o ya consumido falla.
- Dos solicitudes simultáneas de aceptación producen una sola membresía.
- Un correo distinto al destinatario no puede aceptar la invitación.
- Suspender una membresía elimina el acceso sin afectar otros perfiles del mismo usuario.
- Chat, servicios, repertorio, avatares y Storage mantienen aislamiento por organización.

## 9. Límites de esta entrega

Este documento define el contrato; no modifica `App.js`, no crea tablas, no ejecuta SQL, no cambia RLS, no modifica Supabase y no despliega a Vercel. Los borradores SQL existentes siguen siendo no ejecutables hasta validarlos en staging.
