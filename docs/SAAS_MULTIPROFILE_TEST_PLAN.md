# Plan de pruebas SaaS — perfiles múltiples y aislamiento

Estado: preparación documental; **no ejecutado**. Rama: `saas-multiiglesia`.

## Regla de diseño que debe corregirse antes de probar

La decisión aprobada permite que una misma cuenta tenga varios perfiles en una misma organización y perfiles en otras organizaciones. Por tanto, ninguna RPC de negocio puede resolver el perfil mediante una función que espere exactamente una membresía por organización.

El borrador actual `soundteam_tenant_perfil_usuario(p_organizacion_id)` queda **obsoleto como mecanismo de selección**: devuelve error cuando hay más de un perfil. No debe utilizarse como autorización final ni como base de nuevas RPC.

### Contrato corregido

- La app conserva un `organizacion_id` y un `integrante_id` seleccionados.
- Toda RPC que opere como integrante recibe `p_organizacion_id` y `p_integrante_id` (o un identificador de recurso desde el que se deriva la organización).
- El servidor exige una membresía activa que coincida simultáneamente con `auth.uid()`, `organizacion_id`, `integrante_id` y `estado = 'activo'`.
- El servidor comprueba que `integrantes.id = p_integrante_id`, que su `organizacion_id` coincide y que el recurso pertenece a esa misma organización.
- Para servicios, además valida la sede y el rol del perfil seleccionado.
- La selección guardada en el cliente es solo una preferencia de interfaz; no concede permisos.
- Cambiar de perfil invalida el estado local de la organización/perfil anterior y vuelve a consultar los datos.
- No se debe inferir el perfil a partir del correo ni usar `LIMIT 1`, `MIN(id)` o cualquier selección arbitraria.

## Matriz de pruebas obligatorias

| Caso | Preparación | Resultado esperado |
|---|---|---|
| Dos perfiles en la misma iglesia | Usuario A tiene perfil de miembro en sede Norte y líder en sede Sur | Puede cambiar entre perfiles; permisos cambian con el perfil |
| Dos iglesias | Usuario A tiene perfiles en Iglesia X e Iglesia Y | Solo ve datos del tenant seleccionado y autorizado |
| ID ajeno conocido | Usuario X intenta consultar/modificar un servicio de Iglesia Y con su ID | Denegado por RLS/RPC, aunque conozca el ID |
| Sedes con mismo nombre | Dos organizaciones tienen sede `general` | No se mezclan integrantes, servicios, repertorio ni chats |
| Invitación correo correcto | Token vigente y cuenta con correo coincidente | Se vincula solo el perfil invitado |
| Invitación correo distinto | Token válido, correo de sesión diferente | Rechazo; no se modifica el perfil |
| Token inválido/vencido/revocado/consumido | Variantes de token | Rechazo sin vincular perfiles |
| Doble aceptación concurrente | Dos sesiones intentan aceptar el mismo token | Exactamente una aceptación exitosa |
| Perfil ya vinculado | Perfil pertenece a otro usuario Auth | Rechazo; no cambia el vínculo previo |
| Miembro intenta invitar | Ejecuta RPC directamente | Denegado por servidor |
| Líder intenta cambiar roles | Ejecuta RPC directamente | Denegado salvo permiso administrativo explícito |
| Suspensión | Suspender uno de varios perfiles | Se revoca solo ese perfil; los demás siguen funcionando |
| Chat | Miembro autorizado y usuario de otro tenant | El primero accede según participación; el segundo no |
| Storage | Avatares/logos con IDs de otro tenant | Lectura/escritura cruzada denegada |

## Requisitos de datos de prueba

Usar nombres y correos ficticios, sin datos personales reales:

- Organización Alfa: sedes `general` y `norte`.
- Organización Beta: sedes `general` y `sur`.
- Usuario de prueba A: dos perfiles en Alfa y uno en Beta.
- Usuario de prueba B: administrador de Alfa.
- Usuario de prueba C: líder de Alfa.
- Usuario de prueba D: miembro de Beta.
- Un perfil pendiente sin usuario para probar invitación.
- Servicios, canciones y mensajes ficticios en ambas organizaciones.

## Criterios de aprobación

1. Todas las pruebas negativas deniegan acceso incluso invocando directamente la API, no solo ocultando botones.
2. Ninguna consulta de tenant devuelve registros de otra organización.
3. La selección de perfil cambia permisos sin mezclar datos locales.
4. La aceptación de invitación es atómica, de un solo uso y no permite apropiación de perfiles.
5. Las funciones actuales de SoundTeam (servicios, setlist, repertorio, chat, proyección, perfiles, contraseñas temporales y avatares) conservan su comportamiento autorizado.
6. RLS nunca se desactiva como atajo.
7. La migración de índices únicos globales se valida antes en una base desechable y conserva protección contra vincular un perfil a dos cuentas.

## Orden de trabajo

1. Ajustar el modelo de membresía y los índices únicos, sin aplicarlos.
2. Reescribir las RPC para aceptar el perfil explícito.
3. Rediseñar `claim_soundteam_profile()`: dejar de reclamar perfiles por coincidencia de correo; la vinculación ocurre solo por invitación.
4. Corregir el trigger `soundteam_proteger_integrantes` para permitir exclusivamente la vinculación realizada por el flujo confiable.
5. Revisar RLS, chat, Storage, cron y todas las funciones SECURITY DEFINER.
6. Preparar una base de pruebas desechable sin costo. No crear un proyecto Supabase ni incurrir en cargos sin autorización.
7. Ejecutar la matriz y guardar evidencias.
8. Presentar el plan de producción para aprobación explícita.

## Límites

Este plan no cambia la aplicación, Supabase ni Vercel. El verificador SQL asociado contiene exclusivamente consultas SELECT y tampoco se ha ejecutado contra producción. Los borradores SQL anteriores permanecen como material de revisión, no como migraciones aprobadas.

## Pruebas adicionales de integridad relacional

Se añadió el borrador `supabase/drafts/migrations/20261128220000_tenant_relational_integrity_draft.sql` (commits `8bb43a0` y `7e8d7a9`). Antes de retirar su `ROLLBACK` en un entorno desechable, probar:

1. Insertar una membresía con `organizacion_id` de Alfa y `integrante_id` de Beta: debe fallar por FK compuesta.
2. Crear una invitación que mezcle organización y perfil: debe fallar.
3. Insertar un mensaje con organización Alfa y servicio de Beta: debe fallar.
4. Cambiar `sede_id` de un perfil/servicio/repertorio a una clave que solo existe en otra organización: debe fallar.
5. Eliminar un servicio con mensajes asociados: solo `servicio_id` debe quedar NULL; el mensaje conserva su `organizacion_id` para retención y aislamiento.
6. Intentar eliminar una sede referenciada: debe fallar hasta que los recursos se reasignen o se aplique una política explícita.

La migración de fundación también se endureció (commit `d8dfca2`): el backfill de membresías ahora usa `ON CONFLICT DO NOTHING`, evitando transferir silenciosamente una membresía existente a otro usuario. Los conflictos deben revisarse y resolverse de forma explícita.

Estos SQL siguen siendo borradores con `ROLLBACK`; no se ejecutaron.

Verificador adicional de solo lectura: `supabase/verification/20261128_tenant_integrity_readonly.sql` (commit `f3ea02a`). Debe ejecutarse únicamente después de instalar los objetos tenant en la base desechable. Devuelve diagnósticos de cobertura, memberships, sedes, mensajes, invitaciones, RLS y FKs compuestas; no modifica datos.

## Pruebas de índices y vinculación de perfiles

El borrador `supabase/drafts/migrations/20261128223000_multiprofile_unique_indexes_draft.sql` (commit `c4164d2`) describe el reemplazo de las restricciones globales actuales. En base desechable comprobar:

- La misma cuenta Auth puede estar vinculada a dos o más filas de `integrantes`, incluso dentro de una organización.
- Un mismo perfil no puede vincularse a dos cuentas: aceptación concurrente debe serializarse y la segunda cuenta debe ser rechazada.
- El mismo correo de contacto puede repetirse en perfiles distintos, dentro de una organización o entre organizaciones.
- La búsqueda de perfiles por email nunca concede acceso ni vincula filas automáticamente.
- La consulta de membresías devuelve únicamente perfiles asociados a `auth.uid()`.
- El flujo antiguo `claim_soundteam_profile()` no debe ejecutarse después de retirar el índice único global, porque puede vincular masivamente perfiles con el mismo correo.

La migración de índices solo puede formar parte de una liberación coordinada después de que el nuevo login, selector, trigger y RPC estén implementados. No aplicar por separado.

## Pruebas adicionales de mensajes y Storage

El catálogo real confirmó que la FK vigente de mensajes usa `ON DELETE CASCADE`. La migración de integridad tenant ahora reemplaza esa FK por una relación compuesta que conserva el mensaje y deja `servicio_id` en NULL al eliminar el servicio. Probar:
- Borrar un servicio en la base desechable conserva los mensajes históricos y su `organizacion_id`.
- Los mensajes no pueden apuntar a un servicio de otra organización.
- Los usuarios no pueden leer/subir/actualizar/borrar avatares fuera de su carpeta UUID.
- Un usuario sin acceso habilitado por contraseña temporal no puede usar Storage.
- El bucket `avatars` permanece privado; nunca habilitar lectura pública como parte de SaaS.

El addendum `docs/SAAS_PRODUCTION_SCHEMA_READONLY_ADDENDUM.md` documenta estos hallazgos reales, incluidos el constraint de email, el índice parcial de user_id, el cron activo y las políticas Storage.

## Pruebas del trigger y funciones privilegiadas

El addendum `docs/SAAS_PRODUCTION_FUNCTIONS_READONLY_ADDENDUM.md` confirma que el trigger permite escrituras completas cuando `current_user` es `postgres` o `service_role`. En la base desechable comprobar:

- UPDATE directo como `authenticated` no puede cambiar `user_id`, rol, sede ni PIN.
- INSERT de líder no puede crear admin ni vincular cuenta; el trigger fuerza rol miembro y user_id NULL.
- La RPC de aceptación, con propietario efectivo controlado, solo puede vincular el perfil exacto de la invitación.
- Otras RPC SECURITY DEFINER no pueden usar la excepción del trigger para saltarse validación de organización/perfil.
- Cuentas con contraseña temporal pendiente o vencida no pueden aceptar invitaciones ni acceder a datos.
- El cron tenant-aware genera para sedes activas de cada organización y nunca borra históricos de forma global.

## Pruebas fail-closed de tablas nuevas

La fundación tenant ahora activa RLS y revoca privilegios directos a `anon` y `authenticated` en `organizaciones`, `sedes`, `organizacion_miembros` y `administradores_plataforma`. En staging local comprobar:
- SELECT/INSERT/UPDATE/DELETE directos como `anon` y `authenticated` son rechazados o no devuelven filas.
- Los helpers SECURITY DEFINER necesarios pueden consultar los datos bajo su propietario revisado.
- No se habilita ninguna segunda organización real hasta instalar policies tenant-aware para las tablas actuales.
