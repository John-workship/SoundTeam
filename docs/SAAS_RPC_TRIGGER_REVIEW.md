# Auditoría de RPC y triggers para SaaS multiiglesia

**Estado:** revisión de solo lectura. No aplicar en producción.  
**Proyecto inspeccionado:** Supabase `menaeypgdctjvvubckfh`.  
**Objetivo:** identificar rutas de acceso que deben validar organización además de sede antes de habilitar multi-tenant.

## Alcance y evidencia

Se inspeccionaron las definiciones de las 19 funciones del esquema `public`, sus ACL, los triggers de tablas públicas y los event triggers registrados. Las funciones revisadas usan `search_path` vacío, salvo `rls_auto_enable()`, que fija `pg_catalog`. Esto reduce el riesgo de resolución maliciosa de objetos, pero no reemplaza las comprobaciones de autorización por organización.

Triggers de tabla encontrados:
- `integrantes.soundteam_proteger_integrantes`: BEFORE INSERT OR UPDATE.
- `servicios.soundteam_bloquear_servicio_clave_temporal`: BEFORE INSERT OR UPDATE OR DELETE.

No se encontró un event trigger registrado asociado a `rls_auto_enable()` en la consulta de catálogo. La función existe y solo tiene EXECUTE para postgres; no asumir que se ejecuta automáticamente.

## Hallazgos críticos

### 1. Vinculación de perfil: `claim_soundteam_profile()`
- Busca todas las filas de `integrantes` cuyo correo coincide con el correo autenticado y actualiza todas las que tengan `user_id IS NULL` o el mismo usuario.
- No recibe código de invitación, organización, integrante objetivo ni sede.
- Con varios perfiles/organizaciones por usuario, el vínculo por correo puede reclamar más de un perfil y no permite escoger explícitamente el contexto.
- La restricción única actual de `integrantes.user_id` también impide que una cuenta tenga varios perfiles.

**Cambio requerido:** flujo de invitación con token/código de un solo uso, caducidad y organización destino; vincular solo el integrante invitado. No resolver perfiles por correo global ni quitar la restricción única hasta definir y probar el nuevo modelo.

### 2. Postulación: `postularse_servicio(bigint,text)`
- Selecciona un único integrante por `user_id` con `LIMIT 1`, sin orden ni filtro de organización.
- Autoriza comparando únicamente `sede_id` del integrante y del servicio.
- Si dos organizaciones tienen una sede con el mismo identificador (por ejemplo, `general`), la comparación no separa los tenants.
- Los coros e instrumentos se guardan en JSON por nombres, no por IDs de integrante; la comprobación de duplicados depende del nombre.

**Cambio requerido:** determinar el perfil/membresía activa del usuario; validar `organizacion_id` del servicio y del perfil y la sede perteneciente a esa organización; guardar IDs estables para asignaciones nuevas o una transición compatible que resuelva nombres de forma inequívoca.

### 3. Retiro de postulación: `retirar_postulacion_servicio(bigint,text,text)`
- Comprueba `soundteam_puede_gestionar_sede(v_servicio.sede_id)`, helper que hoy solo conoce sede y admin global.
- Recibe el nombre del integrante como texto, sin ID de organización/perfil.
- Puede actuar sobre una sede homónima de otro tenant si la autorización sigue basada solo en `sede_id`.

**Cambio requerido:** autorizar contra el `organizacion_id` derivado del servicio, rol del miembro en esa organización y sede; retirar por ID de perfil/asignación, no por nombre ambiguo.

### 4. Actualización del orden: `soundteam_actualizar_orden_bloques(bigint,text)`
- Comprueba pertenencia/instrumentista y líder mediante `sede_id`.
- Reconoce voz principal por `principal_user_id`, pero no comprueba organización.
- Riesgo de autorización cruzada entre organizaciones con sedes de igual identificador.

**Cambio requerido:** derivar organización desde el servicio y exigir membresía activa en esa organización y sede antes de aceptar rol musical o liderazgo.

### 5. Edición de setlist asignado: `soundteam_actualizar_servicio_asignado(bigint,text,jsonb)`
- Valida que el usuario pertenezca a la sede del servicio, sin validar organización.
- El rol de voz principal se valida con `principal_user_id`; instrumentistas por perfil y sede, también sin organización.
- La comprobación de que el setlist sea un array es correcta como validación de forma, pero no sustituye autorización.

**Cambio requerido:** misma validación tenant que en el punto anterior; además validar estructura/tamaño y referencias de canciones si el contrato de datos lo permite.

### 6. Perfil: `soundteam_actualizar_perfil(text,text)`
- Actualiza todas las filas de `integrantes` cuyo `user_id` coincide.
- El nombre y avatar son atributos de perfil, pero al admitir varias membresías/perfiles debe definirse si son globales a la cuenta o específicos de cada integrante.
- La validación de ruta del avatar limita el valor a la carpeta UUID del usuario, lo cual debe conservarse.

**Cambio requerido:** decidir si el perfil visual pertenece a auth.users/cuenta o a cada membresía; actualizar por ID de perfil si es específico. Mantener el control de carpeta de avatar.

### 7. Visibilidad de integrantes: `soundteam_listar_integrantes_visibilidad()`
- Filtra mediante admin global o `soundteam_pertenece_a_sede(i.sede_id)`.
- Oculta email y user_id según rol, pero el filtro principal no valida organización.
- La función devuelve columnas de integrantes mediante SECURITY DEFINER.

**Cambio requerido:** filtrar por organización activa y membresía activa; aplicar minimización de datos por rol dentro del tenant. Verificar que la función no exponga integrantes de sedes homónimas de otras organizaciones.

### 8. Chat: `soundteam_puede_acceder_chat_servicio(bigint)`
- Autoriza admin global, líder de la sede o participante del servicio.
- Los helpers de líder y participante se basan en sede y no en organización.
- Los mensajes heredan organización desde servicio en el diseño propuesto; esta función debe derivar la organización del servicio y validar membresía/participación dentro de ella.

**Cambio requerido:** comprobar tenant del servicio y membresía/participación en ese mismo tenant. No confiar en un ID de servicio aportado por cliente sin comprobar su organización.

### 9. Helpers de autorización existentes
Funciones afectadas:
- `soundteam_es_admin_global()`: contiene UUID y correo hardcodeados. Sustituir la identidad codificada por tabla protegida de administradores de plataforma; no confundir administrador de plataforma con administrador de una iglesia.
- `soundteam_es_lider_de_sede(text)`, `soundteam_pertenece_a_sede(text)`, `soundteam_puede_gestionar_sede(text)`: solo reciben/validan sede. Deben convertirse en comprobaciones tenant-aware o quedar como wrappers internos que también reciben organización.
- `soundteam_es_participante_servicio(bigint)`: relaciona integrante y servicio por usuario+sede; la coincidencia por nombre solo es aceptable como compatibilidad histórica si es inequívoca, pero debe quedar acotada a organización.
- `soundteam_puede_gestionar_repertorio(text)`: hereda el riesgo de `soundteam_puede_gestionar_sede` y busca instrumentistas por sede.
- `soundteam_acceso_habilitado()`: control de contraseña temporal; conservarlo y mantenerlo como condición común, no reemplazarlo con reglas de tenant.

### 10. Generación automática: `soundteam_mantener_servicios_meses()`
- Ejecuta un DELETE global de servicios anteriores al mes actual, sin filtro de organización ni política de retención.
- Genera servicios solo para las sedes fijas `general`, `norte`, `sur`, `occidente`.
- La comprobación de duplicados usa `sede_id + fecha`, no organización; sedes homónimas de organizaciones diferentes colisionarían.
- La función tiene EXECUTE para postgres y service_role, no para authenticated; parece destinada al cron.

**Cambio requerido:** iterar sedes activas de todas las organizaciones; insertar por `organizacion_id + sede_id + fecha + servicio/tipo`; no borrar historial automáticamente hasta aprobar retención y confirmar backups. Preservar la zona horaria America/Bogota y los días actuales de generación, pero hacerlos configuración por organización más adelante.

## Triggers

### `soundteam_proteger_integrantes()`
- Para INSERT/UPDATE, el líder se valida mediante `soundteam_es_lider_de_sede(NEW/OLD.sede_id)`, sin organización.
- Un líder puede insertar integrantes únicamente como miembro y no puede modificar rol, user_id, sede o PIN; estas protecciones deben conservarse.
- El bypass `current_user IN ('postgres','service_role')` y el admin global deben revisarse en el diseño final: service_role es privilegiado y debe usarse solo en procesos confiables del servidor.
- El trigger no tiene rama efectiva de DELETE porque no está conectado a DELETE.

**Cambio requerido:** en INSERT comprobar que la sede pertenece a la organización indicada y que el líder tiene rol activo en esa organización/sede. En UPDATE comprobar organización y sede tanto de OLD como NEW y prohibir mover integrantes entre tenants desde el cliente. Mantener protección de elevación de roles y credenciales.

### `soundteam_bloquear_servicio_con_clave_temporal()`
- Solo impide modificaciones de usuarios que aún tienen contraseña temporal pendiente.
- No valida organización, sede ni rol; tampoco es su responsabilidad principal si RLS y RPC están correctamente protegidas.
- Conservar este control y añadir validaciones tenant en políticas/RPC y, si aplica, trigger de integridad para evitar cambiar organización/sede de un servicio de forma indebida.

## ACL y exposición de RPC

Las RPC de negocio revisadas tienen EXECUTE concedido a `authenticated` y `service_role`. Esto es esperable para funciones llamadas desde la app, pero obliga a que cada SECURITY DEFINER haga autorización completa internamente. No se debe asumir que RLS protege automáticamente las consultas internas de estas funciones.

`rls_auto_enable()` solo tiene EXECUTE para postgres. Los triggers de tabla no son invocables directamente por clientes; su seguridad depende de su lógica y de las operaciones que permiten.

## Orden de corrección recomendado

1. Terminar el contrato de datos tenant: organización, sedes y membresías activas; definir cómo selecciona un usuario su perfil/organización.
2. Implementar helpers tenant-aware y tabla protegida de administradores de plataforma.
3. Corregir `claim_soundteam_profile()` con invitaciones explícitas y selección de perfil.
4. Corregir RPC de servicios, asignaciones, setlist, chat y visibilidad.
5. Corregir trigger de integrantes y revisar integridad tenant en servicios.
6. Adaptar el cron de generación y retención histórica.
7. Revisar ACL, RLS y Storage en conjunto.
8. Ejecutar pruebas negativas con dos organizaciones que tengan la misma sede `general`, incluyendo acceso directo por IDs y llamadas RPC.
9. Solo después de pasar pruebas, planear migración controlada y despliegue separado.

## Pruebas obligatorias antes de producción

- Usuario de organización A no puede leer, modificar, postularse, retirar postulaciones ni acceder al chat de organización B, aunque ambas tengan sede `general`.
- Líder de A no puede crear/editar integrantes ni servicios en B.
- Usuario con perfiles en A y B solo opera en la organización/perfil activo seleccionado.
- El cambio de perfil no altera otros perfiles ni sus avatares.
- Un nombre duplicado no permite retirar ni editar la asignación de otra persona.
- Las invitaciones solo vinculan el integrante y organización previstos, una sola vez y antes de caducar.
- El cron genera servicios por cada sede y organización sin colisiones y no elimina históricos.
- Las contraseñas temporales siguen bloqueando todas las operaciones protegidas.

## Estado de cambios

No se modificó la base de datos ni se ejecutó ninguna migración. No se cambiaron RPC, triggers, políticas, cron ni producción. Este documento es diagnóstico y plan de trabajo; no constituye SQL listo para ejecutar.
