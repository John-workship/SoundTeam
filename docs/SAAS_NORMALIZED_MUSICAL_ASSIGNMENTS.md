# Modelo de asignaciones musicales normalizadas

Fecha: 2026-11-28  
Rama: `saas-multiiglesia`  
Estado: diseño y SQL draft aislado. No aplicado.

## Decisión

Crear `public.servicio_asignaciones` como fuente de verdad para puestos musicales. Una fila representa la asignación de un perfil concreto a un servicio y rol musical. No usar nombres ni correo como identidad.

Campos:
- `id`: identidad de la asignación.
- `organizacion_id`: tenant.
- `servicio_id`: servicio.
- `integrante_id`: perfil musical concreto.
- `rol`: `vozPrincipal`, `coros`, `piano`, `guitarra`, `bajo` o `bateria`.
- `creado_por`: cuenta Auth que ejecutó la operación.
- `creado_en`: auditoría básica.

## Integridad

- FK compuesta `(organizacion_id, servicio_id)` a `servicios(organizacion_id,id)`.
- FK compuesta `(organizacion_id, integrante_id)` a `integrantes(organizacion_id,id)`.
- FK `creado_por` a `auth.users(id)`.
- Único por organización/servicio/integrante/rol para impedir duplicados.
- Índice único parcial por organización/servicio/rol excepto `coros`: solo una voz principal y un ocupante por instrumento.
- Coros permite varias filas. El límite `servicios.cupos_coros` se valida dentro de una RPC transaccional que bloquea la fila del servicio (`FOR UPDATE`) antes de contar e insertar; no se puede garantizar correctamente con un CHECK simple.

La tabla habilita RLS desde su creación. El draft no crea policies ni concede acceso a clientes: queda cerrada por defecto hasta que existan helpers y RPC tenant-aware.

## Contrato de operaciones

### Postularse
Entrada: `p_servicio_id`, `p_integrante_id`, `p_rol`.

1. Validar sesión y `soundteam_acceso_habilitado()`.
2. Leer el servicio y derivar `organizacion_id` y `sede_id`.
3. Validar que el perfil seleccionado pertenece a `auth.uid()`, tiene membresía activa en esa organización y pertenece a la sede del servicio.
4. Validar que el rol solicitado está en `integrantes.roles_musicales`.
5. Bloquear el servicio con `FOR UPDATE`.
6. Comprobar puesto disponible; para coros comprobar cupos y ausencia de asignación duplicada.
7. Insertar asignación con `creado_por=auth.uid()`.
8. Rechazar colisiones mediante constraints; no hacer read-then-write sin lock.

### Retirar asignación
Entrada: `p_servicio_id`, `p_actor_integrante_id`, `p_objetivo_integrante_id`, `p_rol`.

- Validar actor y su membresía seleccionada.
- Autorizar propietario/admin/líder de la sede según la matriz final.
- El objetivo se identifica por ID, no por nombre.
- Borrar únicamente la fila que coincida con organización, servicio, objetivo y rol.
- Auditar actor/fecha en una tabla de eventos antes de producción si el producto requiere historial de cambios.

### Participación y chat
La participación se comprueba con EXISTS sobre `servicio_asignaciones` usando el `integrante_id` seleccionado. Lectura del chat y permisos de publicar/editar/borrar/moderar deben ser operaciones distintas. Ser participante no concede permiso para editar mensajes ajenos.

### Edición de setlist/orden
No basta con que el perfil tenga un instrumento en su catálogo. La autorización debe consultar la asignación efectiva a ese servicio. La matriz debe especificar qué roles pueden editar; propietario/admin/líder conserva su ámbito de gestión.

## Migración de datos actuales

Los campos actuales `servicios.voces` y `servicios.instrumentos` son JSON con nombres; existe `voces.principal_user_id` en algunos flujos. No se hará un backfill ciego.

Proceso:
1. Crear la tabla vacía en entorno local.
2. Extraer JSON histórico de servicios y construir un reporte por cada puesto.
3. Resolver por organización + sede + nombre normalizado solo cuando exista exactamente un integrante coincidente.
4. Para voz principal, contrastar además `principal_user_id` cuando exista; si no coincide con el perfil resuelto, poner en cuarentena.
5. Si hay cero o más de una coincidencia, no insertar: registrar el caso como ambiguo para revisión administrativa.
6. Verificar conteos por servicio/rol, duplicados, capacidad de coros y perfiles fuera de sede.
7. Comparar las asignaciones normalizadas con los JSON originales.
8. Mantener los JSON originales intactos durante toda la etapa de validación y rollback.
9. Cambiar frontend a leer/escribir la tabla mediante RPC v2 solo después de aprobar las pruebas.
10. Retirar JSON legacy en una fase futura independiente, nunca en el mismo corte inicial.

No se sincronizará bidireccionalmente JSON y tabla como dos fuentes de verdad. Durante la transición se define una única fuente por versión de aplicación; las vistas de compatibilidad, si se necesitan, serán de solo lectura.

## Compatibilidad frontend

Hoy App.js interpreta `voces.principal`, `voces.coros`, `instrumentos.piano/guitarra/bajo/bateria` y en algunos casos `principal_user_id`. La carga de servicios, la selección de chat y los permisos de edición dependen de ese formato.

Por eso:
- No cambiar App.js en este bloque.
- No retirar ni renombrar columnas JSON.
- No reemplazar las RPC antiguas.
- Implementar primero un adaptador de lectura para la nueva forma y pruebas de equivalencia.
- Cambiar en una sola fase coordinada las mutaciones a RPC v2.

## Pruebas bloqueantes

1. Dos perfiles homónimos en la misma sede: cada fila conserva el ID correcto.
2. Cambio de nombre del integrante: asignación sigue vinculada.
3. Perfil de otra organización: FK rechaza la asignación.
4. Perfil de otra sede: RPC rechaza la postulación.
5. Un solo puesto de voz principal/instrumento: segunda asignación concurrente falla limpiamente.
6. Coros: varias asignaciones permitidas hasta cupos; la siguiente se rechaza bajo concurrencia.
7. Duplicado del mismo perfil/rol: rechazado.
8. Perfil miembro y perfil líder de una cuenta: permisos no se combinan.
9. Instrumentista no asignado al servicio no edita setlist/orden.
10. Participante de otro servicio no accede al chat.
11. Retiro por ID elimina solo el objetivo exacto.
12. Los JSON legacy permanecen sin cambios durante la migración y rollback.

## Artefacto SQL

`supabase/drafts/migrations/20261128235000_service_assignments_normalized_draft.sql` crea la tabla, las FK tenant-aware, índices y RLS. Termina en `ROLLBACK`, no concede permisos y no contiene backfill.

## Límites

No se ha ejecutado SQL ni modificado App.js, Supabase remoto, Auth, Storage, RLS existente, cron o Vercel. No se han añadido pagos ni servicios de pago.
