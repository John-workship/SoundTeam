# SoundTeam SaaS — estado de trabajo

Última actualización: 2026-11-28  
Rama de trabajo: `saas-multiiglesia`  
Rama estable comparada: `soundteam-2.0`

## Resumen ejecutivo

El diseño SaaS multiorganización, el modelo de perfiles múltiples, el flujo de invitaciones, el inventario de frontend, el plan de entorno desechable y la secuencia de migración están documentados. Se corrigieron varios defectos detectados en los borradores de invitaciones y backfill.

**Todavía no hay una implementación SaaS ejecutada.** La rama contiene documentación y borradores; no debe tratarse como lista para producción.

## Entregables completados en esta tanda

- `docs/SAAS_DISPOSABLE_TEST_ENVIRONMENT.md`: estrategia Supabase local/Docker sin proyecto remoto.
- `docs/SAAS_CODEBASE_TENANT_INVENTORY.md`: tablas, RPC y callsites de App.js que deben migrarse.
- `docs/SAAS_MIGRATION_SEQUENCE_AND_RELEASE_GATES.md`: orden de fases y puertas de aprobación.
- `docs/SAAS_INVITATION_SECURITY_REVIEW.md`: controles y bloqueadores del flujo de invitaciones.
- `supabase/drafts/migrations/20261128220000_tenant_relational_integrity_draft.sql`: FKs compuestas tenant-aware; termina en ROLLBACK.
- `supabase/drafts/migrations/20261128223000_multiprofile_unique_indexes_draft.sql`: reemplazo propuesto de índices únicos globales; termina en ROLLBACK.
- `supabase/verification/20261128_tenant_integrity_readonly.sql`: diagnóstico SELECT-only para entorno con esquema tenant.
- Se corrigió el borrador de fundación para no reasignar membresías existentes silenciosamente.
- Se corrigió aceptación de invitación para exigir correo Auth confirmado.
- Se corrigió expiración de invitaciones y se añadió RPC de mantenimiento separada, solo para service_role.
- Se añadió control de contraseña temporal a la revocación de invitaciones.

## Hallazgos de seguridad que ya están reflejados

1. El login actual llama a `claim_soundteam_profile()`, que vincula por coincidencia de correo y puede afectar varias filas.
2. App.js consulta perfil con `maybeSingle()`; debe pasar a selector de membresías.
3. Índices globales de `user_id` y `email` no soportan el modelo deseado.
4. El trigger de protección debe permitir vinculación solo desde aceptación confiable.
5. Las policies actuales se basan principalmente en sede, no en organización.
6. Chat y RPC SECURITY DEFINER deben validar organización y perfil.
7. El cron actual tiene sedes fijas y elimina históricos; requiere rediseño y política de retención.
8. El baseline de esquema local no está completo en el repositorio.

## Próximo bloque técnico sin intervención del usuario

1. Revisar y consolidar el baseline de esquema: reconstruirlo desde migraciones históricas y el inventario estructural ya documentado; marcar explícitamente objetos no reproducibles.
2. Revisar todos los borradores SQL con foco en sintaxis, dependencias, owners y ACL.
3. Completar contrato de RPC de membresías/listado y selección explícita.
4. Diseñar la sustitución segura del trigger de integrantes.
5. Preparar pruebas SQL negativas/positivas reproducibles para el entorno local.
6. Dejar un único procedimiento de instalación y prueba local, para ejecutar en un solo bloque cuando Docker/Supabase CLI estén disponibles.

## No hacer sin autorización expresa

- No ejecutar SQL ni migraciones en Supabase remoto.
- No crear proyecto Supabase remoto.
- No tocar tablas, RLS, Auth, Storage, cron ni datos de producción.
- No editar App.js hasta que contrato/backend estén listos y revisados.
- No desplegar ni fusionar a rama de producción.
- No habilitar pagos, planes de cobro, suscripciones, trial técnico ni pasarela.

## Comparación de ramas

La comparación GitHub entre `soundteam-2.0` y `saas-multiiglesia` indicó que la rama SaaS está 79 commits adelante y 0 detrás en el momento de la revisión. Los cambios SaaS de esta tanda están contenidos en la rama de desarrollo. Esto no implica que exista un despliegue ni una aprobación para fusionar.

## Nueva verificación de esquema de solo lectura

Se consultaron catálogos del proyecto real sin leer datos personales ni modificar objetos. Addendum guardado en `docs/SAAS_PRODUCTION_SCHEMA_READONLY_ADDENDUM.md` (commit `6c7d8a3`).

Confirmaciones adicionales:
- `integrantes_email_key` es constraint UNIQUE; `integrantes_user_id_unique` es índice UNIQUE parcial.
- `mensajes_servicio_id_fkey` usa actualmente `ON DELETE CASCADE`; el borrador tenant lo reemplaza para preservar mensajes históricos.
- El bucket `avatars` es privado, 5 MiB, JPEG/PNG/WebP; policies restringidas al UUID del usuario y acceso habilitado.
- `pendiente_perfil_usuario.sql` intenta hacer público el bucket, por lo que no representa la configuración actual y no debe reutilizarse.
- El cron activo `soundteam-generar-servicios` corre a las 05:00 UTC y ejecuta `soundteam_mantener_servicios_meses()`.

El borrador de integridad tenant se actualizó para eliminar la FK en cascada existente antes de añadir la FK compuesta con `ON DELETE SET NULL (servicio_id)`. Sigue siendo un borrador con `ROLLBACK`.

## Revisión adicional de funciones reales

Se consultaron definiciones de funciones en producción en modo lectura, redactando UUID y correo del administrador global. Addendum: `docs/SAAS_PRODUCTION_FUNCTIONS_READONLY_ADDENDUM.md` (commit `592d741`).

Hallazgos:
- `claim_soundteam_profile()` vincula todas las filas con correo coincidente; no es apta para perfiles múltiples.
- El trigger `soundteam_proteger_integrantes` bloquea cambios directos de usuario/rol/sede/PIN, pero permite operaciones completas cuando `current_user` es postgres o service_role. Las RPC SECURITY DEFINER privilegiadas deben validar cada condición internamente.
- `soundteam_acceso_habilitado()` combina metadata de cambio de contraseña y tabla de claves temporales; se debe conservar.
- `soundteam_mantener_servicios_meses()` elimina globalmente servicios anteriores al mes actual y genera fechas para cuatro sedes fijas. No es multi-tenant; debe rediseñarse con retención histórica.

## Protección contra ejecución accidental de borradores

Se movieron los siete SQL SaaS no aprobados de `supabase/migrations/` a `supabase/drafts/migrations/` y se añadió `supabase/drafts/README.md` (commit `b79067d`). Esto evita que Supabase CLI los tome como migraciones automáticas al trabajar con el directorio estándar.

Las siete migraciones históricas de hardening del 27 de noviembre permanecen en `supabase/migrations/`. No se cambió su contenido.

Esta separación es una protección importante: el directorio `supabase/migrations/` debe contener únicamente migraciones aprobadas y ordenadas. Los borradores siguen versionados, pero fuera del ejecutor automático.

## Protección del ejecutor de migraciones

La comparación actual con `soundteam-2.0` confirma 79 commits adelante y 0 detrás. Los borradores SaaS están en `supabase/drafts/migrations/`; el directorio estándar conserva únicamente las siete migraciones históricas del 27 de noviembre. No se ha fusionado ni desplegado esta rama.

## Fundación tenant cerrada por defecto

Se endureció el borrador de fundación (commit `95ae18b`): las cuatro tablas nuevas habilitan RLS desde su creación y revocan privilegios directos a `anon` y `authenticated`. Quedan accesibles únicamente por funciones privilegiadas revisadas hasta que se definan policies específicas. No se deben crear organizaciones adicionales mientras las policies de las tablas actuales sigan siendo sede-only.

## Protección adicional

Se añadió `scripts/check-saas-draft-isolation.sh` (commit `a1d3eed`). Ejecutado desde el repositorio con `bash scripts/check-saas-draft-isolation.sh`, verifica que la rama sea `saas-multiiglesia`, que no haya SQL draft dentro de `supabase/migrations/` y que los borradores permanezcan aislados. Es una comprobación estática; no ejecuta SQL ni contacta Supabase.

## Seguridad adicional de borradores

El SQL de fundación tenant también termina ahora en `ROLLBACK` (commit `c596706`). Se verificó que los siete archivos en `supabase/drafts/migrations/` terminan en `ROLLBACK`; ninguno puede persistir cambios al ejecutarse como bloque de revisión sin retirar explícitamente esa protección.
El script también comprueba que cada borrador SQL termina en `ROLLBACK`; se corrigió la normalización de fin de línea y quedó actualizado en el commit `63bd994`.


## Revisión estática adicional: perfil seleccionado y costo cero

Se añadió `docs/SAAS_AUTHORIZATION_PROFILE_REVIEW_2.md` (commit `ba39bb9`).

Bloqueadores detectados:
- Los helpers públicos `soundteam_puede_ver_sede` y `soundteam_puede_gestionar_sede` agregan permisos de todas las membresías activas del usuario y no respetan el perfil seleccionado. Una cuenta con dos perfiles podría heredar el alcance del perfil más privilegiado.
- Los helpers públicos de membresía/sede no aplican por sí mismos `soundteam_acceso_habilitado()`; el control de contraseña temporal debe existir en cada punto de entrada de datos.
- La lógica `SECURITY DEFINER` en `public` expone más superficie de RPC de la necesaria. La lógica interna debe quedar en `private` y los wrappers públicos deben ser mínimos.
- La aceptación de invitaciones y la eliminación de índices globales siguen condicionadas a migrar primero login, selector, RPC y trigger.

No se corrigieron automáticamente estos borradores porque sus firmas están conectadas con policies y RPC aún no ejecutadas; cambiarlas sin baseline local podría crear una falsa sensación de seguridad.

## Política operativa de costo cero

Se confirma como restricción del proyecto:
- No contratar planes, add-ons ni servicios externos.
- No crear proyectos Supabase remotos adicionales.
- No añadir correo transaccional, monitoreo ni almacenamiento de pago.
- No habilitar pagos, checkout, suscripciones o trial que requiera tarjeta.
- Priorizar pruebas locales con Docker/Supabase CLI.
- Si un límite gratuito impide una función, se limita o aplaza; nunca se activa un cobro automático.
- No prometer capacidad ilimitada: los límites gratuitos se deben medir y revisar antes de admitir más organizaciones.

Producción, Supabase remoto, Auth, Storage, RLS, cron, App.js y Vercel permanecen sin cambios por esta revisión.


## Estado de rama verificado al cierre de esta revisión

Comparación GitHub recién ejecutada:
- Base: `soundteam-2.0`
- Desarrollo: `saas-multiiglesia`
- Estado: `ahead`
- Adelante: 94 commits
- Detrás: 0 commits
- Los dos commits de esta revisión están únicamente en la rama SaaS.

La rama de desarrollo continúa separada; no se abrió ni fusionó PR y no se desplegó.


## Revisión de RPC multiperfil y contrato de identidad

Se añadieron:
- `docs/SAAS_RPC_MULTIPROFILE_REVIEW_3.md` (commit `28e71fb`): confirma que las RPC borrador aún resuelven un único perfil, no reciben el perfil seleccionado, usan nombres como identidad de asignación y conceden edición de setlist/orden a instrumentistas sin validar siempre su asignación concreta al servicio.
- `docs/SAAS_IDENTITY_PROFILE_LIST_RPC_CONTRACT.md` (commit `d58e33e`): define `soundteam_listar_mis_perfiles_v2()` sin parámetros de identidad, filtrada por `auth.uid()`, que devuelve una fila por membresía/perfil activo sin seleccionar ni sumar permisos.

La selección de perfil será contexto de interfaz; cada RPC valida de nuevo la tupla Auth + organización + perfil + recurso. No se guardará una autoridad confiable en localStorage/JWT ni se aceptarán roles enviados por el cliente.

No se creó ninguna RPC ni se ejecutó SQL. La base local sigue bloqueada por falta de baseline fiel.


## Asignaciones musicales normalizadas por ID

Se completó un bloque de diseño y artefactos aislados:
- `docs/SAAS_NORMALIZED_MUSICAL_ASSIGNMENTS.md` (commit `fead70f`): define una fila por perfil/servicio/rol, migración conservadora desde JSON, permisos por asignación efectiva, reglas de cupos y compatibilidad frontend.
- `supabase/drafts/migrations/20261128235000_service_assignments_normalized_draft.sql` (commits `1a20f14`, `2ecbfc2`): tabla `servicio_asignaciones`, FK compuestas tenant-aware, unicidad por puesto, cupos de coros reservados a RPC transaccional, RLS activo y revocación de privilegios directos a PUBLIC/anon/authenticated. Termina en ROLLBACK; no contiene backfill ni policies abiertas.
- `supabase/verification/20261128_service_assignments_readonly.sql` (commits `9272588`, `87e199e`): diagnósticos SELECT de tenant, duplicados, puestos exclusivos, cupos, sede, roles musicales y estado RLS/grants.

La migración de JSON no se automatizará a ciegas: los nombres ambiguos o sin coincidencia se enviarán a revisión, y los JSON actuales permanecerán intactos hasta completar equivalencia y rollback. No se hará sincronización bidireccional de dos fuentes de verdad.

Se confirmó en App.js que el flujo actual aún lee nombres desde `voces`/`instrumentos`, calcula participación de chat por nombre salvo el caso de voz principal con `principal_user_id`, y concede edición de setlist/orden por catálogo instrumental y sede en el frontend. Esos permisos deben migrarse a comprobación de asignación concreta en servidor. App.js no se modificó.

No se ejecutó SQL ni pruebas contra Supabase. No se modificó producción, Vercel, Auth, Storage, RLS existente, cron ni datos. Sin pagos ni servicios contratados.


### Contratos RPC para asignaciones y chat

Se añadió `docs/SAAS_ASSIGNMENT_RPC_V2_CONTRACT.md` (commit `ea55274`), con firmas propuestas para postular, retirar por ID, listar asignaciones, actualizar setlist y orden, y separar permisos de lectura/publicación/edición/eliminación/moderación del chat. Todas las mutaciones deben validar perfil seleccionado y permiso efectivo dentro de la misma transacción; el catálogo musical por sí solo no concede edición de un servicio.

### Verificación de aislamiento de borradores

Se consultó el contenido de los directorios en GitHub:
- `supabase/drafts/migrations/`: 8 borradores SQL.
- Los 8 terminan exactamente en `ROLLBACK;`.
- `supabase/migrations/`: conserva únicamente las 7 migraciones históricas de hardening, sin borradores SaaS.
- El script `scripts/check-saas-draft-isolation.sh` exige rama `saas-multiiglesia`, comprueba separación y terminación ROLLBACK. No se ejecutó localmente porque esta sesión no tiene checkout del repositorio; la comprobación anterior fue estática desde GitHub y no valida sintaxis SQL.

La rama `saas-multiiglesia` permanece separada de `soundteam-2.0`; consultar la comparación de GitHub para el conteo actualizado. No se fusionó ni desplegó.


## Bloque de baseline estructural y preflight local — 2026-11-28

- Se consultaron catálogos de producción solo mediante SELECT/listados: tablas public, columnas, constraints, índices, policies, triggers, funciones, extensiones, migraciones registradas y bucket avatars. No se consultaron filas personales ni contenido de negocio.
- Se confirmó que existen 13 tablas public, 19 funciones públicas, 16 policies RLS y los triggers históricos de protección de integrantes/servicios. El bucket avatars sigue privado (5 MiB; JPEG/PNG/WebP).
- Se creó `supabase/verification/20261128_baseline_manifest_readonly.sql`, consulta de catálogo sin lectura de filas de negocio ni secretos.
- Se creó `docs/SAAS_BASELINE_STRUCTURAL_INVENTORY.md` con inventario observado y alcance pendiente para reconstrucción local.
- Se creó `docs/SAAS_DRAFTS_STATIC_BLOCKER_REVIEW.md` con bloqueos detectados en invitaciones, perfil seleccionado, asignaciones por ID, SECURITY DEFINER y concurrencia.
- Se creó `scripts/saas-local-preflight.sh`, que solo comprueba rama, Docker, Supabase CLI y presencia de configuración; no instala, inicia ni conecta servicios.
- Se recuperaron los ocho borradores SQL y se confirmó que todos terminan en `ROLLBACK`; esto no equivale a validación de sintaxis.
- Producción, Supabase remoto, Auth, Storage, RLS, datos y Vercel permanecen sin cambios. No se activaron pagos ni servicios de pago.

### Siguiente ejecución pendiente
El checkout local y Docker del Mac no están disponibles desde esta sesión. El único paso que requiere intervención del usuario es ejecutar el preflight en su Mac cuando tenga abierto el repo actualizado; con ese resultado se decide si Docker/Supabase CLI ya están listos o cuál falta. No instalaré nada automáticamente ni crearé proyectos remotos.


## Contratos consolidados y pruebas sintéticas — 2026-11-28

Se añadieron dos documentos en la rama SaaS:
- `docs/SAAS_RPC_V2_FINAL_CONTRACT.md` (commit `ec4e9a5`): contrato consolidado de identidad/perfil explícito, invitaciones, asignaciones por ID, setlist, chat, seguridad SECURITY DEFINER/ACL, compatibilidad y gates de migración.
- `docs/SAAS_SYNTHETIC_FIXTURES_AND_ISOLATION_TESTS.md` (commit `c92ce8f`): dos tenants ficticios con sede General en ambos, cuentas/perfiles múltiples, servicios múltiples por día, invitaciones y matriz de pruebas positivas, negativas y concurrentes.

Los documentos son especificaciones; no equivalen a implementación ni a pruebas ejecutadas. Se prohíbe usar datos Auth o de negocio reales en fixtures. Los usuarios Auth se crearán únicamente dentro de Supabase local cuando esté disponible.

### Estado de aprobación

- Contratos documentados: completado.
- Fixtures y matriz de pruebas documentados: completado.
- Baseline local reproducible: pendiente.
- Validación sintáctica/ejecución de migraciones: pendiente.
- Pruebas RLS/RPC/concurrencia: pendiente.
- Adaptación de App.js: bloqueada hasta aprobar backend local.
- Producción, Supabase remoto, Auth, Storage, RLS, cron y Vercel: sin cambios.
- Costos: $0; sin servicios, planes ni pagos activados.

Siguiente bloque: cotejar todos los borradores SQL con el contrato consolidado y cerrar los gates de instalación/rollback. La primera ejecución técnica seguirá siendo local y agrupada; no se requiere intervención del usuario hasta disponer de Docker/Supabase CLI en su Mac.


## Revisión estática complementaria de SQL — 2026-11-28

Se añadió `docs/SAAS_DRAFTS_STATIC_REVIEW_2.md` (commit `d5bf1f4`) después de revisar los ocho borradores SQL y contrastarlos con el contrato v2.

Nuevos bloqueadores confirmados:
1. El helper privado que recibe `p_integrante_id` todavía no está integrado en las RPC públicas de reemplazo; estas conservan selección de perfil por organización.
2. Crear/revocar invitaciones comprueba cualquier membresía admin de la cuenta en la organización, sin validar un perfil actor explícito. Eso puede sumar permisos entre perfiles.
3. Las RPC del borrador de reemplazos no son todavía RPC v2: no reciben perfil seleccionado.
4. Varias funciones SECURITY DEFINER siguen en `public`; faltan auditoría de owner, ACL, exposición y dependencias.
5. La ruta de aceptación debe probar el trigger histórico con el propietario efectivo real de las funciones.
6. El bypass de administrador de plataforma en invitaciones ordinarias debe retirarse o convertirse en una operación de soporte separada y auditada.

Se confirma que los ocho borradores terminan en `ROLLBACK;`, pero no se ha validado sintaxis ni ejecución PostgreSQL. El nuevo documento distingue explícitamente inspección estática de pruebas reales.

Estado de liberación: sigue bloqueado antes de App.js y antes de cualquier migración. No se modificó producción, Supabase remoto, Auth, Storage, RLS, cron ni Vercel. Sin pagos ni servicios nuevos.


## Matrices de implementación y revisión del modelo — 2026-11-28

Se añadieron:
- `docs/SAAS_RPC_V2_CALLSITE_MIGRATION_MATRIX.md` (commit `6f77727`): mapa de RPC, lecturas/escrituras de App.js, repertorio, servicios, chat y Storage hacia contratos v2.
- `docs/SAAS_PROFILE_PERMISSION_MATRIX.md` (commit `c2a3833`): límites de capacidades por perfil y alcance; evita sumar permisos de perfiles y separa administración de plataforma.
- `docs/SAAS_DATA_MODEL_STATIC_REVIEW.md` (commit `19d3ee9`): detecta acoplamiento de la fundación genérica a seed IPUC M3 y requisitos de integridad/backfill.
- Se actualizó `20261128235000_service_assignments_normalized_draft.sql` (commit `2efbacf`) para registrar `actor_integrante_id` además de Auth user. La auditoría de una acción debe identificar el perfil exacto que la ejecutó.

Bloqueos añadidos:
1. Separar el DDL SaaS genérico del seed/migración del tenant piloto IPUC M3; un conflicto de slug debe detenerse, no renombrar un tenant.
2. Todas las mutaciones deben auditar actor perfil explícito, además de `auth.uid()`.
3. No aplicar FK compuestas hasta que baseline local confirme índices únicos compatibles y los diagnósticos de nulos/huérfanos/duplicados estén limpios.
4. Validar versión PostgreSQL/nulabilidad antes de usar `ON DELETE SET NULL (servicio_id)`.
5. El backfill de asignaciones requiere reporte de ambigüedades y revisión manual; no resolver por nombre.

Estado sigue siendo documental/estático. No se ejecutó SQL, pruebas locales ni despliegues. App.js sigue intacto. Producción y Supabase remoto siguen intactos. Sin pagos, dependencias o servicios nuevos.


## Auditoría integrada RLS/RPC/triggers/ACL — 2026-11-28

Se añadió `docs/SAAS_INTEGRATED_RLS_RPC_ACL_AUDIT.md`, consolidando las matrices y revisiones de RLS, autorización multiperfil, RPC, triggers, invitaciones, asignaciones, chat, Storage y funciones SECURITY DEFINER.

El dictamen sigue siendo **no apto para migración SaaS** hasta resolver los bloqueadores:
- autorización tenant-aware en cada policy y RPC;
- perfil actor explícito sin sumar permisos entre perfiles;
- invitaciones sin bypass ordinario de administrador de plataforma;
- asignaciones y participación por IDs, no nombres;
- permisos de setlist/orden ligados a asignación efectiva del servicio;
- auditoría por función de owner, ACL, exposición, dependencias y search_path;
- prueba local del trigger histórico y aceptación de invitaciones;
- baseline reproducible y suite de aislamiento/concurrencia.

El nuevo documento incluye secuencia de liberación, matriz mínima de pruebas y checklist de ACL/SECURITY DEFINER. Es auditoría estática, no certificación de compilación o ejecución.

No se ejecutó SQL. No se modificó producción, Supabase remoto, Auth, Storage, RLS, cron, App.js ni Vercel. No se fusionó ni desplegó. Costo incremental: $0; sin pagos ni servicios nuevos.


## Registro de defectos concretos de borradores SQL — 2026-11-28

Se añadió `docs/SAAS_SQL_DRAFT_DEFECT_LEDGER.md` tras inspeccionar directamente los borradores de helpers tenant, RPC/triggers, invitaciones y perfil seleccionado.

Quedaron registrados 12 defectos/requisitos concretos:
- helpers de sede que agregan permisos de perfiles;
- bypass global de administrador de plataforma;
- helpers SECURITY DEFINER expuestos como RPC;
- resolver de perfil único en lugar de perfil explícito;
- participación de chat basada en nombres/JSON;
- postulación/retiro con firmas legacy;
- edición de setlist/orden por catálogo instrumental sin asignación al servicio;
- invitaciones sin perfil actor explícito;
- aceptación de invitación aún no probada contra el trigger histórico;
- bloqueo de contraseña temporal no demostrado en todas las rutas;
- entrega del token de invitación sin canal seguro de distribución.

Se conservaron los borradores sin cambios; no se intentó corregir firmas ni ACL a ciegas sin baseline local. Los ocho drafts continúan aislados y con ROLLBACK.

No se ejecutó SQL ni pruebas locales. Producción, Supabase remoto, Auth, Storage, RLS, cron, App.js y Vercel sin cambios. Sin pagos ni servicios nuevos.


## Brecha de implementación RLS — 2026-11-28

Se añadió `docs/SAAS_RLS_IMPLEMENTATION_GAP.md`. Se confirmó que la matriz RLS existente es diseño, no implementación: ninguno de los ocho borradores contiene el reemplazo completo de policies para integrantes, servicios, repertorio y mensajes. El borrador de helpers incluso deja explícitamente las policies fuera de su alcance.

Esto significa que el aislamiento RLS multiiglesia aún no está implementado. Se documentó el estado por tabla, los riesgos de conservar policies sede-only, los requisitos de una migración RLS específica y las pruebas negativas necesarias. Las policies históricas no se tocaron.

No se ejecutó SQL ni pruebas locales. Producción, Supabase remoto, Auth, Storage, RLS, cron, App.js y Vercel permanecen sin cambios. Sin pagos ni servicios nuevos.


## SECURITY DEFINER, propietarios y ACL — 2026-11-28

Se añadió `docs/SAAS_SECURITY_DEFINER_OWNER_ACL_AUDIT.md`. La revisión confirma que `search_path = ''` es positivo, pero no basta: varios helpers SECURITY DEFINER de los drafts siguen en `public`, reciben EXECUTE de `authenticated` y no validan perfil actor explícito. También se mantiene el bypass de administrador de plataforma en autorización ordinaria y el resolver de perfil único.

Se documentaron los requisitos para auditar propietario real, rol privilegiado/rolbypassrls, ACL efectiva, USAGE de esquema, exposición PostgREST, dependencias y llamadas desde policies/RPC. Se agregó `supabase/verification/20261128_security_definer_acl_readonly.sql`, consulta SELECT de catálogos para ejecutar únicamente en un entorno de inspección autorizado; no contiene GRANT/REVOKE ni cambios.

No se alteraron los borradores SQL ni se ejecutó la consulta. No se modificó producción, Supabase remoto, Auth, Storage, RLS, cron, App.js ni Vercel. Sin pagos ni servicios nuevos.


## Auditoría específica de invitaciones — 2026-11-28

Se añadió `docs/SAAS_INVITATIONS_INTEGRITY_AUDIT.md` tras revisar directamente el SQL del flujo de invitaciones. Además de los bloqueos ya registrados, se encontraron:
- constraints que permiten metadatos parciales de aceptación/revocación;
- falta de registro del perfil actor (solo se guarda Auth UUID);
- falta comprobar que el UPDATE de vinculación afectó exactamente una fila;
- falta revocar explícitamente privilegios directos de la tabla interna;
- política del correo destinatario separada del email del perfil aún no definida;
- canal de entrega del token todavía no diseñado;
- autorización de crear/revocar invitaciones aún agrega perfiles y no exige actor explícito.

Se conservaron los controles positivos de token aleatorio/hash, email confirmado, locks y consumo transaccional. No se modificó el draft.

No se ejecutó SQL ni pruebas. Producción y Supabase remoto sin cambios; App.js y Vercel intactos. Sin pagos ni servicios nuevos.


## Contrato unificado de actor y autorización — 2026-11-28

Se añadió `docs/SAAS_UNIFIED_ACTOR_AUTHORIZATION_CONTRACT.md` (commit `eb70617`). Consolida una sola regla para invitaciones, asignaciones, chat, setlist, repertorio y servicios:

- `auth.uid()` identifica la cuenta; `p_actor_integrante_id bigint` identifica el perfil exacto que ejerce la autoridad.
- La organización/sede se deriva del recurso y el servidor valida que el perfil actor esté activo, vinculado a esa cuenta y autorizado para ese recurso.
- Las tablas de auditoría conservan tanto cuenta Auth como perfil actor; una FK tenant-aware no sustituye la comprobación de vínculo con `auth.uid()`.
- Invitaciones ordinarias no aceptan permisos heredados de otro perfil ni bypass de administrador de plataforma. La aceptación por el destinatario es una ruta distinta porque todavía no existe perfil actor vinculado.
- Los wrappers públicos deben validar y mutar dentro de la misma transacción; helpers privados no reciben permisos directos de roles API.

La revisión de los drafts confirma que invitaciones y asignaciones todavía no cumplen completamente este contrato. No se modificó SQL para evitar cambios prematuros sin baseline local. El siguiente bloque será revisar el trigger de protección de integrantes y las dependencias del login/claim, porque son el punto crítico para aceptar invitaciones y soportar varios perfiles por cuenta.

Estado: contrato/documentación completados; implementación y pruebas locales pendientes. Producción, Supabase remoto, Auth, Storage, RLS, cron, App.js y Vercel sin cambios. Sin pagos ni servicios nuevos.


## Trigger histórico y transición de login multiperfil — 2026-11-28

Se añadió `docs/SAAS_TRIGGER_LOGIN_MULTIPROFILE_REVIEW.md` (commit `8fb9f55`). La revisión consolida el comportamiento conocido del trigger `soundteam_proteger_integrantes()`, los límites de la RPC de aceptación y el retiro coordinado futuro de `claim_soundteam_profile()`.

Hallazgos/principios cerrados:
- No desactivar ni debilitar el trigger. La excepción histórica para `postgres`/`service_role` obliga a que cada RPC privilegiada valide por sí misma identidad, perfil destino, organización, estado, email y vínculo.
- La aceptación debe exigir `ROW_COUNT = 1` tras vincular `integrantes.user_id`, antes de crear membresía y consumir invitación.
- La aceptación no recibe perfil actor porque el destinatario todavía no tiene membresía del perfil invitado; su autoridad se limita al token, email Auth confirmado y perfil destino bloqueado.
- El login nuevo debe listar perfiles sin mutar datos. `claim_soundteam_profile()` no se retira hasta tener selector, RPC v2, pruebas y corte coordinado; después dejará de formar parte del login.
- No se debe usar `maybeSingle()`, `LIMIT 1` ni coincidencia de correo para decidir identidad de negocio.

Estado: revisión documental completada; baseline local, validación PostgreSQL y pruebas de trigger/login pendientes. Producción, Supabase remoto, Auth, Storage, RLS, cron, App.js y Vercel sin cambios. Sin pagos ni servicios nuevos.


## Auditoría de fundación tenant, helpers y RLS — 2026-11-28

Se añadió `docs/SAAS_FOUNDATION_HELPERS_RLS_AUDIT.md` (commit `e26af93`) tras revisar directamente los drafts de fundación, helpers, RPC y la brecha RLS.

Bloqueadores confirmados:
1. La fundación mezcla DDL genérico con seed/backfill específico de IPUC M3. Debe separarse en fundación genérica, bootstrap piloto explícito y backfill con manifiesto; el conflicto de slug debe abortar, nunca renombrar un tenant existente.
2. Los helpers de autorización consultan cualquier membresía de la cuenta y pueden sumar permisos entre perfiles. Deben validar perfil actor explícito.
3. Helpers SECURITY DEFINER están en `public` y conceden EXECUTE a `authenticated`; revocar PUBLIC/anon no evita invocación directa por PostgREST. Mover helpers internos fuera del esquema expuesto y publicar solo wrappers mínimos.
4. El administrador de plataforma aparece como bypass ordinario en helpers de iglesia; separar soporte excepcional, acotado y auditado.
5. Las RPC de reemplazo siguen resolviendo perfil único, usando nombres/JSON para participación y asignaciones, y concediendo edición de setlist/orden por catálogo instrumental sin asignación efectiva al servicio.
6. No existe todavía migración completa de RLS. Añadir policies sin retirar las antiguas puede dejar rutas permisivas porque policies permisivas se combinan con OR.

Próximo orden: baseline local fiel; separar fundación/bootstrap/backfill; rediseñar wrappers v2 y helpers privados; completar asignaciones por ID; preparar migración RLS y grants; ejecutar suite Alfa/Beta local.

Estado: auditoría estática completada; implementación, baseline y pruebas locales pendientes. Producción, Supabase remoto, Auth, Storage, RLS, cron, App.js y Vercel sin cambios. Sin pagos ni servicios nuevos.


## Diseño consolidado de RLS por tabla

Se añadió `docs/SAAS_RLS_POLICY_DESIGN.md` (commit `367e840`).

Decisiones incorporadas:
- No confiar en variables de sesión, localStorage ni claims editables para representar el perfil seleccionado.
- Las lecturas y mutaciones con alcance multiperfil pasan por RPC versionadas con perfil actor explícito; el servidor valida Auth + perfil + tenant derivado del recurso + estado + capacidad.
- RLS permanece habilitada y cerrada por defecto; los roles API no reciben escritura directa a tablas tenant sensibles.
- Matriz separada para organizaciones, sedes, integrantes, servicios, repertorio, asignaciones, mensajes, invitaciones, claves temporales y Storage.
- Chat hereda tenant desde servicio; autoría y moderación son permisos distintos.
- Invitaciones y asignaciones quedan cerradas a acceso directo y se gestionan mediante wrappers controlados.
- Sustitución de policies históricas en un corte transaccional: añadir policies nuevas sin retirar las antiguas no basta porque las permisivas se combinan con OR.
- No se inventaron nombres de policies: el manifiesto exacto policy-by-policy sigue pendiente de baseline reproducible.

Este documento es diseño estático; no compila ni aplica políticas. No se tocó producción, Supabase remoto, App.js, Auth, Storage, cron ni Vercel. No hubo pagos ni costo incremental.

### Próximo bloque
Completar inventario exacto policy-by-policy y grants desde el baseline; después definir RPC v2 para sustituir lecturas/escrituras directas de App.js y cerrar el contrato de chat, Storage y cron. La implementación seguirá bloqueada hasta pruebas PostgreSQL locales.


## Bloque grande integrado — 2026-11-28

Se añadió `docs/SAAS_INTEGRATED_EXECUTION_BLUEPRINT.md`, que consolida en una sola ruta de trabajo baseline, grants/RLS, identidad multiperfil, invitaciones, asignaciones, servicios, repertorio, chat/Realtime, Storage, cron, frontend, pruebas y puertas de producción.

Decisiones reforzadas:
- No inventar los nombres/expresiones de las 16 policies; obtener manifiesto exacto desde baseline local.
- Sustituir policies legacy permisivas en el mismo corte transaccional local; policies permisivas se combinan con OR.
- Validar owner, BYPASSRLS, ACL, esquema expuesto y dependencias de SECURITY DEFINER.
- Perfil actor explícito y tenant derivado del recurso; nunca sumar permisos entre perfiles.
- Mantener avatar privado; logos quedan fuera de alcance hasta diseñar sus permisos.
- Rediseñar cron para múltiples tenants, idempotencia, zona horaria y retención histórica; no reutilizar el DELETE global actual.
- No tocar App.js hasta que backend local supere pruebas P0/P1 y regresión.

El blueprint es documentación, no implementación. No se ejecutó SQL ni pruebas. Producción, Supabase remoto, Auth, Storage, RLS, cron, App.js y Vercel siguen intactos. No merge, no despliegue, no pagos ni servicios nuevos. Costo incremental $0.

Siguiente bloque: consolidar inventario de dependencias y preparar un paquete de baseline/preflight/diagnóstico que permita ejecutar la primera validación local en una sola sesión cuando el Mac esté disponible.


## Inventario ampliado de seguridad y scheduler — 2026-11-28

Se añadió `supabase/verification/20261128_rls_grants_cron_inventory_readonly.sql`. Es una consulta de catálogo de solo lectura para capturar roles y atributos BYPASSRLS, membresías de roles, privilegios de esquemas/tablas/secuencias, policies exactas, owners/ACL/SECURITY DEFINER, triggers, extensiones y presencia del esquema cron.

La consulta no lee filas de negocio, usuarios Auth ni objetos Storage; tampoco muestra comandos de jobs, que podrían contener detalles operativos. No contiene DDL, DML, SET ROLE ni invocaciones RPC. No se ha ejecutado.

La evidencia de catálogos sigue sin sustituir pruebas de runtime. El manifiesto exacto de policies/grants debe obtenerse primero desde un baseline local reproducible y compararse con la configuración real de PostgREST.

Estado: nuevo diagnóstico creado en rama SaaS; producción intacta; sin ejecución SQL, cambios remotos, merge, despliegue, pagos o servicios nuevos. Costo incremental $0.


## Capa inicial de selección explícita de perfil (29 de noviembre)

Se añadió `supabase/drafts/migrations/20261129100000_membership_discovery_selected_profile_draft.sql` (commits `361cc26` y `326c0da`).

Incluye:
- RPC `soundteam_listar_mis_perfiles_v2()`: implementa el contrato de identidad existente; lista únicamente perfiles activos del usuario autenticado, sin parámetros de identidad y sin devolver correo, Auth UUID, PIN ni tokens.
- RPC `soundteam_validar_perfil_seleccionado(organizacion_id, integrante_id)`: valida pertenencia, organización, estado y coincidencia entre `organizacion_miembros.auth_user_id` e `integrantes.user_id`.
- Privilegios explícitos: solo el listado de perfiles se concede a `authenticated`; el validador exacto es helper interno y tiene EXECUTE revocado también a `authenticated` (commit `5090bea`).
- `scripts/check-saas-draft-isolation.sh` ahora falla si alguien vuelve a conceder EXECUTE del validador interno a roles API (commit `5bd7f62`).
- Casos de verificación negativos y positivos documentados.

**Límite:** sigue siendo un borrador transaccional con `ROLLBACK`. No está instalado en Supabase. Las RPC de negocio aún deben recibir y validar el perfil seleccionado; App.js todavía no consume este contrato. No se habilita el selector hasta completar y probar ese corte coordinado.


## RPC v2 inicial para asignaciones por perfil explícito (29 de noviembre)

Se añadió `supabase/drafts/migrations/20261129130000_assignment_rpc_v2_selected_actor_draft.sql` (commit `21304af`).

Incluye tres wrappers versionados:
- `soundteam_postularse_servicio_v2(servicio_id, integrante_id, rol)`: auto-postulación del perfil seleccionado; valida Auth, contraseña temporal, organización, sede, membresía activa y rol musical. Bloquea el servicio para serializar cupos de coros y deja que los índices únicos protejan puestos exclusivos.
- `soundteam_retirar_asignacion_servicio_v2(servicio_id, actor_integrante_id, objetivo_integrante_id, rol)`: exige actor admin/propietario o líder de la sede, y elimina por ID exacto, no por nombre.
- `soundteam_listar_asignaciones_servicio_v2(servicio_id, integrante_id)`: devuelve solo ID, nombre visible y rol; requiere gestor o participante efectivo del servicio.

El helper de autorización es interno, tiene EXECUTE revocado a PUBLIC/anon/authenticated; solo los tres wrappers se conceden a authenticated. El borrador termina en `ROLLBACK`.

**Límites:** no se ejecutó ni compiló en PostgreSQL. Depende de la fundación tenant, FKs compuestas y tabla `servicio_asignaciones`. Todavía no reemplaza las RPC legacy ni se conecta a App.js. Faltan las RPC v2 de edición de setlist/orden, chat, invitaciones y lecturas de integrantes; también falta RLS tenant-aware y baseline local reproducible. No se modificó Supabase remoto, producción, App.js ni despliegues.


## RPC v2 para setlist y orden de bloques (29 de noviembre)

Se añadió `supabase/drafts/migrations/20261129150000_setlist_order_rpc_v2_selected_actor_draft.sql` (commit `55b6378`).

Incluye:
- `soundteam_actualizar_setlist_servicio_v2(servicio_id, actor_integrante_id, observaciones, setlist)`: valida que el setlist sea un arreglo JSON de hasta 100 canciones y que cada elemento sea un objeto con título; bloquea el servicio y autoriza al perfil actor exacto.
- `soundteam_actualizar_orden_bloques_servicio_v2(servicio_id, actor_integrante_id, orden)`: acepta únicamente `lenta-rapida` o `rapida-lenta`, bloquea el servicio y exige autorización del perfil actor.
- Los gestores autorizados pueden operar; los músicos requieren una asignación efectiva en ese servicio para `vozPrincipal`, `piano`, `guitarra`, `bajo` o `bateria`. Tener el instrumento en el catálogo del perfil no basta. Coros no obtiene permiso de edición por sí solo.
- Los wrappers solo modifican observaciones/setlist u orden; no reciben título, cupos, sede, organización ni rol desde el cliente. El helper interno queda sin EXECUTE para roles API.
- El script de aislamiento añade comprobaciones estáticas para evitar exponer helpers y para exigir perfil actor y asignación efectiva.

**Límite importante:** sigue siendo un borrador con `ROLLBACK`; no se ha compilado ni ejecutado contra el baseline PostgreSQL. Depende de la fundación tenant, de `servicio_asignaciones` y de las RPC/helpers del borrador anterior. La columna `orden_bloques_setlist` y los tipos exactos deben confirmarse contra el baseline reproducible antes de considerar la migración ejecutable. App.js aún no llama estas RPC; no se modificó el frontend ni se sustituyeron las rutas legacy.

No se modificó Supabase remoto, producción, Auth, Storage, RLS, cron ni Vercel. No se fusionó ni desplegó. Sin pagos ni servicios nuevos.


## Auditoría remota de seguridad y compatibilidad — 29 de noviembre de 2026

Se completó una inspección de solo lectura del esquema remoto y Security Advisors, y se guardó evidencia reproducible:

- `docs/SAAS_REMOTE_SECURITY_COMPATIBILITY_AUDIT_20261129.md`
- `supabase/verification/20261129_remote_saas_preflight_readonly.sql`

Hallazgos confirmados:
- El esquema remoto sigue siendo legacy: aún no existen `organizaciones`, `sedes`, `organizacion_miembros`, `administradores_plataforma` ni `servicio_asignaciones`; tampoco hay `organizacion_id` en las tablas legacy inspeccionadas.
- La compatibilidad puntual de setlist/orden sí está confirmada: `orden_bloques_setlist` es text, el frontend usa `lenta-rapida` / `rapida-lenta`, y las canciones usan `titulo`.
- App.js sigue llamando las RPC legacy, usa `claim_soundteam_profile()`, resuelve un solo perfil con `maybeSingle()`, y crea servicios con INSERT directo. No está conectado al contrato multiperfil ni a los wrappers v2.
- Se observaron 16 policies permisivas en `integrantes`, `servicios`, `repertorio` y `mensajes`, basadas en helpers de sede y administrador global. Añadir policies SaaS sin retirar estas policies en el mismo corte deja rutas de autorización legacy por la combinación OR.
- Security Advisors reportó 9 tablas con RLS sin policies y 15 funciones SECURITY DEFINER ejecutables por authenticated; también reportó deshabilitada la protección de contraseñas filtradas.
- Los triggers históricos `soundteam_proteger_integrantes` y `soundteam_bloquear_servicio_clave_temporal` siguen presentes y deben preservarse durante la migración.
- El draft de invitaciones conserva buenos controles criptográficos, pero sigue bloqueado por constraints de auditoría incompletas, falta de actor perfil explícito, falta de comprobación ROW_COUNT, ACL directa de tabla no cerrada y ausencia de canal seguro de entrega.

El archivo SQL añadido contiene únicamente SELECT de catálogos y puede usarse como manifiesto de preflight; no contiene cambios de esquema ni consultas de filas personales. La auditoría remota no ejecutó DDL/DML ni RPC de negocio.

**Decisión:** no merge ni despliegue SaaS. No modificar App.js hasta que la fundación, RPC, RLS y pruebas tenant-aware estén validadas contra un baseline reproducible. Producción y Supabase remoto permanecen intactos. Costo incremental: $0.


## Invitaciones v2 y primera puerta SQL en CI — 29 de noviembre de 2026

Se endureció el draft de invitaciones existente (commit `6dc4b32`):
- Crear/revocar requieren el ID del perfil actor y verifican que ese perfil exacto es owner/admin activo de la organización.
- Se elimina el bypass ordinario de administrador de plataforma.
- Se auditan los perfiles actor creador y revocador.
- Constraints de estado/metadata son mutuamente consistentes.
- Aceptación valida email Auth confirmado, token de 64 caracteres hexadecimales, organización activa, perfil no reclamado, y comprueba `ROW_COUNT = 1` tanto al vincular perfil como al consumir invitación.
- La invitación siempre crea rol `miembro`; no hereda privilegios desde `integrantes.rol_acceso`.
- Tabla interna sin grants API, con RLS y FORCE RLS.
- La expiración queda solo para service_role.

Bloqueo explícito: el borrador aún devuelve el token al administrador que crea la invitación. Se requiere un canal de entrega confiable (por ejemplo, Edge Function y proveedor de correo) antes de producción. La UI de invitaciones no debe activarse todavía.

Se añadió `docs/SAAS_INVITATIONS_V2_SECURITY_CONTRACT.md` (commit `6dc4b32 / CI commits`) y primera puerta de sintaxis PostgreSQL:
- `scripts/validate-saas-sql-syntax.py` usa pglast para parsear sentencias SQL exteriores de todos los drafts.
- GitHub Actions instala pglast y ejecuta el parser antes del build web.
- El parser no compila PL/pgSQL ni verifica objetos, ACL o runtime; siguen pendientes pruebas PostgreSQL reales como rol authenticated no-superusuario.

Los drafts siguen aislados en `supabase/drafts/migrations` y terminan en ROLLBACK. No se modificó App.js, Supabase remoto, Auth, Storage, cron ni producción. Sin merge ni despliegue; costo incremental $0.


## RPC v2 para creación y metadatos de servicios — 29 de noviembre de 2026

Se añadió `supabase/drafts/migrations/20261129180000_service_management_rpc_v2_selected_actor_draft.sql` (commit `45ba551`), con:
- creación de servicio usando organización y perfil actor explícitos;
- actualización de título/cupos separada de la edición musical;
- autorización server-side: propietario/admin en cualquier sede activa de su organización; líder solo en su sede; miembro sin capacidad de gestión;
- validación de fecha ISO, título, setlist, cupos y orden;
- sede legacy `text` vinculada a `sedes.clave`;
- múltiples servicios por fecha/sede permitidos.

La revisión detectó y corrigió un error de alcance en el helper de asignaciones: el admin de organización ahora puede gestionar otras sedes; el líder continúa limitado a su sede y el miembro solo puede auto-postularse en su propia sede. Correcciones en commits `22b9878` y `6ac7a38`.

Se amplió el control estático para estas RPC. Sigue pendiente validar los drafts con PostgreSQL real; el parser pglast en CI solo valida sintaxis exterior, no compila cuerpos PL/pgSQL ni resuelve dependencias. App.js aún hace INSERT/UPDATE directo de servicios y no envía perfil actor. No se conectará hasta completar pruebas SQL y el reemplazo coordinado de RLS.

No hubo cambios en producción, Supabase remoto, Auth, Storage, cron, ni despliegues. Sin merge ni costos incrementales.


## Matriz completa de integración App.js — 29 de noviembre de 2026

Se añadió `docs/SAAS_APPJS_SUPABASE_CALLSITE_MIGRATION_MATRIX.md` (commit `3d1e5e9`) tras recorrer todos los callsites Supabase de App.js.

La matriz cubre:
- login/claim y consulta de perfil único;
- lecturas de servicios, repertorio y chat;
- CRUD de repertorio e importación masiva;
- envío, edición y limpieza del chat;
- postulación y retiro de asignaciones;
- edición de setlist, orden, creación, actualización y borrado de servicios;
- CRUD de integrantes;
- Storage privado de avatares y canales Realtime de proyección.

Hallazgos funcionales añadidos:
- El chat permite al cliente falsificar autor, user_id y sede si la política/RPC no los deriva del servidor.
- Importación de repertorio tiene una carrera entre SELECT previo e INSERT.
- Borrados físicos de servicios/integrantes necesitan política de retención y reglas FK.
- Realtime debe aplicar autorización por recurso; el nombre del canal no es una frontera de seguridad.
- El líder debe poder crear perfiles de miembros de su sede, pero no elevarlos a admin/líder ni asignarles Auth IDs.
- Múltiples servicios por fecha/sede deben mantenerse permitidos.

No se modificó App.js todavía. Se migrará después de las pruebas backend y del reemplazo coordinado de RLS; así se evita dejar el frontend apuntando a RPC que no existen en el proyecto real.


## Estado de cierre de bloque — 29 de noviembre de 2026

La comparación GitHub al cierre muestra `saas-multiiglesia` 180 commits adelante y 0 detrás de `soundteam-2.0`; el conjunto de cambios comparado contiene 74 archivos. Este número refleja todo el historial acumulado de la rama, no el grado de validación para producción.

La última actualización generó previews automáticas de Vercel para commits de la rama SaaS. Son previews de desarrollo; no cambian el alias ni el despliegue de producción. El estado consultado del commit más reciente muestra el contexto Vercel pendiente, por lo que no se registra aún un build final exitoso de este último bloque. No se afirma que el parser SQL o el build web hayan pasado hasta recibir ese resultado.

Entregables nuevos de esta tanda:
- Auditoría remota de seguridad y compatibilidad.
- Preflight SQL remoto de solo lectura.
- Invitaciones v2 con actor explícito y auditoría.
- RPC v2 para creación/edición de metadatos de servicios.
- Corrección de alcance de administrador de organización vs líder por sede en autorización de asignaciones.
- Parser pglast y controles estáticos de invitaciones/servicios en CI.
- Matriz de llamadas Supabase de App.js y contratos documentados.

Pendiente crítico: baseline PostgreSQL reproducible, ejecución real de SQL/PLpgSQL con rol authenticated no-superusuario, reemplazo transaccional de policies legacy, RPC de lectura/chat/repertorio/integrantes/baja, entrega segura de invitaciones, integración App.js y regresión. Producción permanece en la rama estable y no se ha tocado Supabase remoto.


## Revisión adicional de invitaciones y corrección de CI — 30 de noviembre de 2026

Se endureció el flujo de invitaciones:
- El correo de invitación debe coincidir con `integrantes.email` del perfil destino.
- Se rechazan perfiles con rol legado privilegiado (admin/administrador/lider/líder) en el flujo de invitación de miembro.
- El hash del token tiene constraint de 64 caracteres hexadecimales.
- Las claves compuestas de creador y revocador exigen que los perfiles de auditoría pertenezcan a la misma organización.
- CI añade guardas estáticas para correo, rol y formato del digest.

La ejecución GitHub Actions #35 (commit `8435220`) pasó instalación npm y controles estáticos, pero falló porque `pglast==7.7` no existe en el índice disponible del runner. Se corrigió el pin a `pglast==7.20` en commit `6265a039`; la nueva ejecución está pendiente. Por tanto, parser y build Expo todavía no están certificados.

Detalle: `docs/SAAS_INVITATIONS_V2_INTEGRITY_REVIEW.md`.

Todos los drafts siguen aislados y con ROLLBACK. Sin cambios en App.js, Supabase remoto, Auth, Storage, cron ni producción.


## Aislamiento de soporte de plataforma y cuarentena legacy — 30 de noviembre de 2026

Se detectó un bypass de soporte de plataforma en los helpers tenant anteriores. Se eliminó de visibilidad/gestión de sede y acceso al chat: ser admin de plataforma ya no concede acceso ordinario a los datos de una iglesia.

El draft `20261128190000_tenant_rpc_trigger_replacements_draft.sql` quedó marcado SUPERSEDED / QUARANTINED:
- El resolver implícito de perfil falla cerrado.
- Se revocan los endpoints legacy sin actor explícito.
- Los clientes deberán usar perfil seleccionado y RPC v2.
- No debe aplicarse como parte de una migración futura.

Se añadieron controles CI para impedir reintroducir bypass de plataforma o grants a RPC legacy. Documento: `docs/SAAS_PLATFORM_SUPPORT_TENANT_ISOLATION_REVIEW.md`.

Este hallazgo confirma que aún no se debe aplicar ningún draft ni conectar el frontend. El acceso de soporte de plataforma requiere flujo independiente, temporal, limitado y auditado.


## PostgreSQL 17 desechable y CI verde — 30 de noviembre de 2026

La ejecución GitHub Actions **#46345985218** terminó con ambos jobs en SUCCESS:
- `npm ci`
- controles estáticos de aislamiento
- parser PostgreSQL `pglast 7.20` para los 12 drafts y los SQL de fixture/pruebas
- build web Expo y comprobación de `dist/index.html`
- ejecución de la cadena de 11 drafts seleccionados en PostgreSQL 17 efímero, excluyendo el artefacto legacy en cuarentena.

Las pruebas de runtime comprobaron:
- aislamiento Alpha/Beta;
- permisos de administrador, líder y miembro por sede;
- listado y validación de perfil seleccionado;
- RPC de creación de servicios, incluyendo dos servicios en la misma fecha/sede;
- postulación musical, lectura de asignaciones y edición de setlist/orden;
- creación de invitación con hash y auditoría;
- rechazo de correo diferente y de perfil legacy privilegiado;
- aceptación con email confirmado, membresía siempre `miembro`, auditoría y rechazo de reutilización del token.

El fixture se corrigió para reflejar que `servicios.id` es `GENERATED BY DEFAULT AS IDENTITY`, confirmado mediante introspección de solo lectura en Supabase.

**Alcance real:** son pruebas sintéticas contra una base desechable con forma compatible con Supabase. No son una copia completa de producción, no ejecutan las políticas RLS reales ni sustituyen pruebas de migración con los datos productivos. El éxito no autoriza despliegue.

## Bloqueo de corte RLS identificado

La inspección de solo lectura de `pg_policies` confirmó que las políticas activas de `integrantes`, `servicios`, `repertorio` y `mensajes` siguen basadas en funciones legacy de sede y administración global. Como las claves de sede pueden repetirse entre organizaciones, esas políticas no certifican aislamiento entre tenants. También hay operaciones directas del frontend que deben migrarse antes de revocar DML.

Contrato de corte y secuencia: `docs/SAAS_RLS_CUTOVER_CONTRACT.md`.

## Próximo bloque

1. Completar RPC de lectura, chat, repertorio y equipo con perfil actor explícito.
2. Migrar los callsites de `App.js` a esas RPC y eliminar escrituras directas no autorizadas.
3. Construir pruebas RLS con rol `authenticated` no privilegiado, incluyendo perfiles múltiples y DML cross-tenant.
4. Preparar migración de corte RLS y rollback, todavía sin aplicarla.
5. Sólo después de aprobación explícita, planificar staging/producción.

Sin cambios en Supabase remoto, Auth, Storage, cron, rama de producción ni despliegue productivo.


## Verificación chat y preflight de integración frontend — 30 de noviembre de 2026

### CI confirmado

Los runs GitHub Actions #93 (commit `24f3d1041f9d76da8d8fc9de6bafd734b82935b1`) y #94 (commit `d7545ab4d055c07cb41480409abb4789e586245e`) finalizaron con ambos jobs en SUCCESS:
- Static safety checks and Expo web build.
- Disposable PostgreSQL tenant authorization tests.

Quedan validados en PostgreSQL 17 desechable los cuatro RPC de chat: lectura tenant-scoped, envío con autor/Auth/sede derivados en servidor, edición propia/moderación y limpieza autorizada con auditoría. El run #94 también volvió a pasar el build web y controles estáticos después de incorporar el contrato del chat.

### Preflight App.js

Se volvió a inspeccionar el App.js de `saas-multiiglesia` (3671 líneas; blob SHA `24268067a744af182a01fad410490a6f595dafe6`). Sigue usando `claim_soundteam_profile()`, consulta de perfil único por `user_id`, lecturas directas de servicios/repertorio/mensajes y escrituras directas de chat, repertorio, servicios e integrantes.

La integración del selector no debe ser un cambio visual aislado: la RPC `soundteam_listar_mis_perfiles_v2()` exige que la fundación SaaS esté instalada, y los datos de negocio deben cargarse sólo después de seleccionar el par organización+integrante. Los RPC de lectura de servicios, repertorio y equipo, y los cuatro RPC de chat, ya tienen drafts y pruebas; todavía no están instalados en Supabase remoto. Tampoco están completas las mutaciones v2 de repertorio/equipo/baja y el tratamiento seguro de Storage/Realtime.

**Decisión técnica:** no conectar todavía el selector a las tablas legacy ni permitir que un perfil elegido ejecute escrituras directas. Primero completar los RPC de mutación pendientes y después hacer un corte de App.js coherente, con el frontend pasando organización y actor explícitos a cada operación. Dejar una mezcla de lecturas v2 y escrituras legacy abriría una brecha de autorización entre tenants.

No se ejecutó SQL remoto, no se cambió Auth/Storage/RLS/cron, no hubo merge ni despliegue productivo. Costo incremental: $0.


## RPC de repertorio/equipo y administrador por sede — 30 de noviembre de 2026

### CI aprobado
GitHub Actions run #121 (commit `9d9e0e6290a7434699a683aafee75b8ca09442d3`) terminó con ambos jobs SUCCESS:
- Static safety checks and Expo web build.
- Disposable PostgreSQL tenant authorization tests.

La fase anterior de repertorio/equipo también quedó aprobada en run #109 (commit `323fa04613f026935f985e01a4839bf724be5c61`).

### Nuevas operaciones versionadas
- `soundteam_guardar_cancion_v2`: alta para gestores o músicos con asignación vigente; edición sólo para gestores; sede y organización derivadas del perfil actor.
- `soundteam_importar_repertorio_v2`: importación transaccional por lote, normaliza espacios y evita duplicados existentes y dentro del mismo lote.
- `soundteam_eliminar_cancion_v2`: eliminación limitada a organización y sede del actor gestor.
- `soundteam_guardar_integrante_v2`: alta de perfil como miembro no vinculado; edición limitada por organización/sede y sin cambiar Auth ID ni correo de perfiles vinculados.
- `soundteam_asignar_rol_membresia_v2`: elevación controlada de membresía, sólo propietario/admin; sólo propietario puede nombrar admin de organización.

### Administrador por sede
Se incorporó el rol explícito `admin_sede` en la membresía:
- Administra servicios, equipo e invitaciones de su sede.
- No ve ni administra otras sedes de la organización.
- No puede elevar roles ni convertirse en administrador de organización.
- Puede invitar perfiles sin vincular, únicamente dentro de su sede.
- Los miembros normales conservan lectura de su propia sede; no se restringió su visibilidad al introducir el rol nuevo.

La migración `20261130020000_site_admin_role_scope_draft.sql` y las migraciones relacionadas siguen siendo drafts aislados con `ROLLBACK`. Las pruebas usan PostgreSQL efímero; no son una aplicación al proyecto remoto.

### Pendiente antes de integrar App.js
- Selector obligatorio de organización/perfil y contexto activo.
- Sustituir lecturas y escrituras directas de App.js por los RPC v2.
- Implementar baja lógica de integrantes y cierre seguro de servicios sin borrar historial.
- Terminar el flujo de invitación/entrega segura del token.
- Asegurar Storage privado y ciclo de vida Realtime.
- Regresión funcional completa antes del corte RLS.

No hubo cambios en Supabase remoto, merge ni despliegue de producción. Costo incremental: $0.


## Integración SaaS de App.js — actualización 30 de noviembre de 2026

### Migración frontend incorporada en `saas-multiiglesia`

- Login descubre perfiles con `soundteam_listar_mis_perfiles_v2` y exige selección explícita de organización + perfil, incluso cuando sólo hay uno.
- Se añadió registro Auth, aceptación de invitación con token y cambio de perfil.
- Equipo, servicios y repertorio se leen con RPC tenant-scoped.
- Chat usa RPC v2 para lectura, envío, edición y limpieza; la propiedad del mensaje usa `es_mio`, no el Auth UUID del participante.
- Repertorio usa RPC v2 para alta/edición, importación transaccional y eliminación.
- Equipo usa RPC v2 para crear/editar perfiles, asignar roles y generar invitaciones. La asignación de `admin_sede` y `admin` queda controlada por membresía y rol actor.
- Servicios y asignaciones usan RPC v2; se preserva la posibilidad de varios servicios en una misma fecha/sede.
- Datos personales y avatar se actualizan por perfil seleccionado. Los nuevos paths de avatar incluyen Auth UID/organización/perfil y conservan el primer segmento requerido por las políticas privadas actuales de Storage.
- La Edge Function de claves temporales ya no busca un perfil único por Auth UID: solicita autorización server-side con organización, actor y objetivo.
- La baja de integrantes es lógica y auditada; se revoca su membresía sin borrar integrante ni historial. Los perfiles suspendidos salen del directorio activo.

### Estado CI

- Run #149, commit `cfe4820b`: ambos jobs SUCCESS (build web y pruebas PostgreSQL desechables).
- Run #150, commit `e745cba1`: validación en curso al momento de esta actualización.

### Pendientes antes de producción

1. Terminar y aprobar el CI del último commit.
2. Implementar archivo/archivo lógico de servicios y el flujo de revocación de invitaciones pendientes desde el directorio.
3. Revisar Realtime/proyección y cualquier canal compartido; el nombre de canal no es autorización.
4. Completar pruebas con rol `authenticated` y RLS/grants reales, revisar Storage y preparar corte RLS atómico con rollback.
5. Aplicar las migraciones remotas, hacer merge y desplegar sólo después de autorización explícita.

Todos los SQL SaaS siguen en drafts aislados con `ROLLBACK`. No se aplicó nada en Supabase remoto, no hubo merge ni despliegue productivo. Costo incremental: $0.


## Retención, invitaciones y archivo lógico — 30 de noviembre de 2026

Se añadieron dos operaciones para evitar eliminaciones físicas:
- `soundteam_suspender_integrante_v2`: suspende la membresía de un integrante, registra auditoría y conserva perfil, asignaciones y mensajes.
- `soundteam_archivar_servicio_v2`: archiva el servicio y lo oculta de las listas activas; conserva fila, setlist y relaciones históricas.
- `soundteam_revocar_invitacion_perfil_v2`: revoca la invitación pendiente por perfil, sin exponer el ID interno de invitación al frontend.

App.js ya presenta acciones de suspender integrante, archivar servicio, renovar/generar invitación y revocar invitación. El flujo de invitación sigue usando entrega manual del token; el administrador debe compartirlo directamente. El registro Auth requiere confirmar el correo cuando Supabase tenga confirmación habilitada.

GitHub Actions run #158 aprobó build web y pruebas PostgreSQL antes del último bloque de invitaciones. Run #162 contiene la integración completa de archivo lógico e invitaciones y está pendiente de resultado.

No se aplicaron migraciones en Supabase remoto, no hubo merge ni despliegue de producción. Costo incremental: $0.


## Corte RLS fail-closed preparado — 30 de noviembre de 2026

Se creó `supabase/drafts/migrations/20261130080000_rls_tenant_cutover_draft.sql`. En una sola transacción:
- elimina políticas legacy de las tablas SaaS objetivo;
- activa y fuerza RLS;
- revoca acceso directo de `anon` y `authenticated` a tablas y secuencias de negocio;
- revoca funciones legacy y conserva sólo el chequeo de acceso temporal requerido por Auth;
- deja las operaciones de negocio disponibles mediante RPC v2 con `SECURITY DEFINER` y actor explícito.

El runner PostgreSQL ya ejecuta el corte en base desechable y prueba el rol real `authenticated`: las RPC tenant-scoped siguen funcionando, el SELECT/DML directo falla y la autorización sensible de claves temporales queda reservada a `service_role`.

Run #185 pasó build y pruebas PostgreSQL con el corte RLS. Run #186 valida el ajuste final de privilegios del helper de acceso temporal y sigue en curso.

La migración sigue en `drafts` y termina en `ROLLBACK`. No se ha aplicado a Supabase remoto, no se ha hecho merge ni despliegue productivo. Costo incremental: $0.


## Resultado final de CI del corte RLS — 30 de noviembre de 2026

GitHub Actions run #186 terminó con ambos jobs SUCCESS:
- Static safety checks and Expo web build.
- Disposable PostgreSQL tenant authorization tests.

El run valida el draft RLS final con grants revisados, llamadas tenant-scoped bajo `authenticated`, denegación de SELECT/DML directo y restricción del RPC sensible de claves temporales a `service_role`.

### Vercel: previews vs producción

Se inspeccionaron los deployments del proyecto:
- Los deployments recientes de `saas-multiiglesia` aparecen con `target: null`: son previews independientes generadas por la integración GitHub–Vercel.
- El deployment más reciente marcado `target: production` corresponde a la rama `soundteam-2.0`, commit `fadab11c`; no corresponde a `saas-multiiglesia`.
- No se hizo merge ni promoción a producción desde este trabajo.

Las previews SaaS no deben usarse como producción todavía: el esquema SQL sigue en drafts y no se ha instalado en Supabase remoto.

### Estado real

Frontend SaaS, RPCs y corte RLS draft están aprobados por CI. Quedan el backfill/validación del esquema real, revisión de políticas Storage/Realtime y el procedimiento de respaldo/rollback para aplicar el cambio en Supabase. La liberación requiere autorización explícita.


## Decisión confirmada: sede legacy principal → general — 30 de noviembre de 2026

El usuario confirmó unificar la antigua clave `principal` dentro de `general`.

Se añadió `supabase/drafts/migrations/20261130090000_legacy_principal_site_normalization_draft.sql`, idempotente y conservadora de registros:
- crea `general` si aún no existe;
- cambia únicamente las claves de sede de integrantes, servicios, repertorio y mensajes;
- conserva IDs, nombres, contenido, setlists, asignaciones, autores y marcas de tiempo;
- elimina la clave redundante `principal` de `sedes` después de mover referencias;
- comprueba que no queden referencias a `principal`.

El runner CI incluye un fixture aislado que vuelve a insertar registros legacy con `principal`, ejecuta de nuevo la migración y verifica que todos terminan en `general`, sin perder contenido. Se está validando en GitHub Actions run #195.

La migración es sólo draft y se ejecuta en PostgreSQL efímero en CI. No se ha ejecutado en Supabase remoto ni se han alterado datos reales.


## Verificación del mapeo legacy contra Supabase — 30 de noviembre de 2026

Auditoría remota read-only de filas con sede `principal`:
- Integrantes: 0.
- Servicios: 1 — ID `1794287940865`, “Culto. Martes Principal”, fecha 2026-11-03.
- Canciones: 2 — IDs `1794289757882` y `1794289766081` (título visible: “Digno” para la segunda).
- Mensajes: 0.

La normalización mantiene esos tres IDs y sus demás columnas; sólo cambia `sede_id` a `general` (y el campo textual `sede` del servicio si conserva el valor antiguo). No se elimina contenido ni se reconstruyen los registros.

GitHub Actions run #197 aprobó ambos jobs: build web y pruebas PostgreSQL. En el job PostgreSQL se ejecutó el fixture de regresión con registros legacy, la migración por segunda vez y las aserciones de que integrantes/servicios/repertorio/mensajes terminan en `general`, la clave `principal` desaparece y el contenido permanece. Run #198 está validando el último commit de la rama.

Supabase remoto sigue intacto: consulta read-only solamente. La migración continúa en draft.


## Unificación aplicada en los datos legacy remotos — 30 de noviembre de 2026

Con confirmación del usuario, se aplicó una transacción limitada al proyecto Supabase remoto:
- Servicio ID `1794287940865` → `sede_id='general'`.
- Canción ID `1794289757882` (“1”) → `sede_id='general'`.
- Canción ID `1794289766081` (“Digno”) → `sede_id='general'`.

No se cambió ningún ID, título, letra, tono, BPM, setlist, fecha ni otra columna de contenido. No existían integrantes ni mensajes con sede `principal`.

Verificación posterior:
- Registros restantes con `principal`: 0 integrantes, 0 servicios, 0 canciones, 0 mensajes.
- Las dos canciones antiguas aparecen en `general`.
- El 2026-11-03 hay dos servicios en `general`; ambos se conservaron (IDs `1794287940865` y `1794287944736`).

La unificación puntual de datos quedó aplicada y verificada. Esto NO equivale a instalar el esquema SaaS: las tablas tenant, RPC v2 y el corte RLS siguen sin aplicarse en Supabase remoto. No hubo merge ni despliegue de producción.

La migración idempotente y la regresión siguen en la rama de trabajo. GitHub Actions run #198 aprobó ambos jobs (build web y PostgreSQL tenant + principal→general).


## Preflight de backfill tenant después de unificar — 30 de noviembre de 2026

Auditoría remota read-only de la estructura legacy:
- 5 perfiles, todos vinculados a una cuenta Auth y con email: 3 miembros, 1 admin y 1 líder.
- Distribución de perfiles: 4 en `general`, 1 en `norte`.
- Servicios: `general` 70, `norte` 69, `occidente` 69, `sur` 69 (277 total).
- Repertorio: 40 canciones, todas en `general`.
- Los cuatro grupos de servicios tienen 52 registros futuros cada uno al momento de la auditoría.
- No existen todavía `organizaciones`, `sedes`, `organizacion_miembros` ni `organizacion_invitaciones` en el proyecto remoto.

Todos los perfiles tienen identidad Auth disponible, por lo que el backfill no requiere inventar ni crear cuentas. Los roles legacy deben mapearse con mínimo privilegio; no se debe promover ningún perfil a propietario sin una asignación explícita. La sede del líder se conserva como `norte`.

El cambio puntual `principal`→`general` está aplicado. El resto del backfill SaaS y las migraciones de esquema siguen sin ejecutarse en remoto.


## Backfill tenant endurecido y pruebas específicas — 30 de noviembre de 2026

Se endureció el draft de fundación `20261128150000_saas_tenant_foundation_draft.sql`:
- Crea siempre las cuatro sedes canónicas `general`, `norte`, `sur` y `occidente`, incluso si alguna no tiene perfiles/canciones en el momento del backfill.
- Conserva además cualquier clave legacy adicional representada en los datos, sin inventar asignaciones.
- Antes de crear membresías, aborta si un `user_id` de integrante no existe en `auth.users`, si el correo del perfil y Auth discrepa cuando ambos están presentes, o si una membresía existente apunta a otra cuenta Auth.
- Mapea `admin` legacy a `admin`, `lider` a `lider` y los demás a `miembro`. Nunca asigna `propietario` automáticamente.
- En una repetición, conserva una membresía ya creada para la misma identidad Auth; no transfiere su cuenta.

Se añadió `scripts/saas-postgres-backfill-assertions.sql` y se integró al runner CI inmediatamente después de la fundación. Verifica la organización IPUC M3, las cuatro sedes canónicas, las membresías Auth coincidentes, los roles mínimos y que ningún perfil haya sido promovido a propietario. Estas pruebas se ejecutan únicamente en PostgreSQL desechable.

**Designación confirmada por el usuario:** el propietario inicial de IPUC M3 será el perfil Alex que ya tiene el rol legacy `admin` en la sede `general`. La migración no selecciona por nombre (hay nombres repetidos): exige exactamente un perfil legacy `admin`/`administrador` vinculado a Auth en `general`, verifica que no exista otro propietario y eleva únicamente esa membresía a `propietario`. Los demás administradores conservan `admin`. La prueba de backfill comprueba que existe exactamente un propietario y que corresponde al perfil de General confirmado. Si el perfil no es único, no tiene Auth válido o hay conflicto con otro propietario, la migración aborta.

El backfill sigue siendo un borrador. No se ha aplicado en Supabase remoto, no hay merge ni despliegue de producción y el costo incremental sigue en $0.


## Designación explícita del propietario inicial — 30 de noviembre de 2026

El usuario confirmó que el propietario inicial de IPUC M3 será el perfil Alex que ya tiene rol legacy `admin` en `general`. Se implementó el selector seguro por organización + sede canónica + rol legacy + cuenta Auth, nunca por nombre visible. La migración exige exactamente un candidato y aborta ante ambigüedad, Auth no válido o propietario previo distinto. El resto de administradores conserva su rol. El fixture PostgreSQL desechable ahora modela al administrador confirmado en General y las assertions exigen un propietario único, los otros roles esperados y la identidad Auth coincidente. Esta designación permanece en el draft; no se ha aplicado al proyecto Supabase remoto.
