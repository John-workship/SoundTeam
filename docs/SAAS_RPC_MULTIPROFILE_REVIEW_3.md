# Revisión RPC tenant — compatibilidad real con perfiles múltiples

Fecha: 2026-11-28  
Rama: `saas-multiiglesia`  
Tipo: revisión estática del SQL versionado. No se ejecutó SQL.

## Resultado

El borrador `20261128190000_tenant_rpc_trigger_replacements_draft.sql` no está listo para migración. Aunque está aislado y termina en `ROLLBACK`, conserva el modelo de un único perfil por organización y usa nombres visibles como identificadores de asignación. No debe utilizarse como base ejecutable sin rediseño.

## Hallazgos concretos

### 1. Resolver de perfil incompatible con el producto aprobado

`soundteam_tenant_perfil_usuario(uuid)` cuenta perfiles activos y exige exactamente uno. Devuelve `min(i.id)` como variable auxiliar, aunque luego rechaza el caso con más de uno. Esto no permite que una persona tenga varios perfiles en la misma organización y no implementa el selector explícito.

**Acción:** retirar este resolver de los contratos v2. Las RPC de negocio deben recibir `p_integrante_id` y validar la membresía exacta de ese perfil con `auth.uid()` y `p_organizacion_id`. Cuando el recurso determina la organización, derivarla desde el recurso y validar el perfil contra esa organización.

### 2. Las RPC de negocio no reciben el perfil seleccionado

Las firmas propuestas de:
- `postularse_servicio(bigint,text)`
- `retirar_postulacion_servicio(bigint,text,text)`
- `soundteam_actualizar_orden_bloques(bigint,text)`
- `soundteam_actualizar_servicio_asignado(bigint,text,jsonb)`

no reciben `p_integrante_id`. En su lugar resuelven el perfil automáticamente mediante la función anterior. Por tanto, no pueden distinguir entre dos perfiles de la misma cuenta ni respetar el contexto seleccionado.

**Acción:** definir firmas v2 con identificador de perfil explícito. No reemplazar las RPC antiguas bajo las mismas firmas hasta coordinar el frontend y los grants.

### 3. Chat depende del resolver ambiguo

`soundteam_tenant_es_participante_servicio(bigint)` invoca el resolver único. Una cuenta con varios perfiles en una organización puede fallar al abrir el chat aunque uno de sus perfiles sí participe. Tampoco permite seleccionar cuál perfil da acceso.

**Acción:** la comprobación de participación debe recibir perfil concreto y comparar el `integrante_id` con una asignación normalizada. No usar nombres como identidad.

### 4. Las asignaciones siguen basadas en texto

Las RPC guardan nombres en JSON (`principal`, `coros`, `piano`, etc.) y comparan nombres para postular, retirar y comprobar participación. La revisión estática confirma que el diseño aún necesita resolver:
- nombres duplicados;
- cambios de nombre;
- espacios y diferencias de mayúsculas;
- homónimos entre sedes;
- pertenencia de la asignación al perfil correcto.

**Acción:** mantener compatibilidad de lectura temporal, pero diseñar asignaciones por `integrante_id` antes de considerar robusto el aislamiento y el chat. La migración de nombres a IDs debe ser verificable y reversible.

### 5. Permiso de edición de setlist demasiado amplio

`soundteam_actualizar_servicio_asignado` permite editar a quien tenga cualquier rol instrumental en su perfil, sin verificar que ese perfil esté asignado a ese servicio o que el instrumento correspondiente esté ocupado por él. Esto puede conceder edición de setlist de servicios donde el usuario no participa.

**Acción:** definir una regla explícita: administrador/líder del servicio, voz principal asignada, o integrante asignado a un rol autorizado en ese servicio. Validar la asignación específica, no solo el catálogo `roles_musicales` del perfil.

### 6. El control de orden de bloques tiene el mismo problema de alcance

`soundteam_actualizar_orden_bloques` comprueba si el usuario es voz principal por `principal_user_id` o si su perfil tiene algún rol instrumental. No comprueba que sea el perfil seleccionado ni que esté asignado al servicio.

**Acción:** aplicar la misma regla de autorización por asignación concreta del servicio.

### 7. Seguridad de chat no queda completa con un único booleano

El comentario del borrador reconoce que las reglas de UPDATE/DELETE de autoría siguen pendientes. El helper de acceso a servicio no define por sí solo quién puede editar o borrar un mensaje.

**Acción:** separar permisos de lectura del chat, publicar mensaje, editar mensaje propio, borrar mensaje propio y moderar mensajes. Cada operación debe comprobar servicio, tenant, perfil seleccionado y autoría/rol.

## Contrato requerido para la siguiente versión

- Perfil explícito en todas las operaciones cuyo permiso dependa de un integrante.
- Tenant derivado desde el recurso cuando sea posible; nunca confiar en un tenant enviado por cliente sin comprobar la relación.
- Validación de pertenencia Auth ↔ membresía ↔ perfil ↔ organización ↔ sede/servicio.
- Las asignaciones deben resolverse por IDs, no por nombre.
- Cada RPC pública debe validar sesión y contraseña temporal, y tener grants mínimos.
- Helpers internos en `private`; no conceder `USAGE` ni `EXECUTE` a clientes para funciones internas.
- Ninguna operación debe obtener permisos agregando silenciosamente todos los perfiles del usuario.
- Mantener RPC y policies antiguas hasta que frontend y backend v2 pasen pruebas.

## Pruebas nuevas obligatorias

1. Usuario con perfil miembro y perfil líder en la misma organización; cada perfil ve y ejecuta solo su alcance.
2. El perfil miembro no puede editar setlist aunque el otro perfil sea líder.
3. Un instrumentista no asignado al servicio no puede editar orden ni setlist.
4. Dos integrantes con el mismo nombre no pueden alterar asignaciones entre sí.
5. Cambio de nombre no rompe identidad de asignaciones.
6. Participante de un servicio puede leer chat, pero no editar mensajes ajenos.
7. Usuario de otra organización no puede leer ni mutar chat aunque conozca el ID del servicio.
8. Cambio de perfil limpia el contexto y no conserva permisos del perfil anterior.

## Estado

- Hallazgos registrados; no se modificó el borrador RPC original.
- No se ejecutó SQL.
- No se tocó Supabase remoto, App.js, Auth, Storage, RLS, cron ni Vercel.
- Sin pagos, nuevos proyectos remotos o servicios contratados.
