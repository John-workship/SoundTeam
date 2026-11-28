# Revisión estática del modelo tenant y asignaciones

Fecha: 2026-11-28
Estado: diseño documental; no ejecutado en PostgreSQL.

## 1. Semilla IPUC M3 mezclada con fundación genérica

El borrador `20261128150000_saas_tenant_foundation_draft.sql` crea el esquema tenant, pero también inserta/actualiza una organización fija `IPUC M3` con slug `ipuc-m3` y asigna a esa organización todos los registros actuales sin `organizacion_id`.

Riesgo:
- El esquema SaaS queda acoplado a una denominación/cliente.
- La cláusula `ON CONFLICT (slug) DO UPDATE SET nombre` podría cambiar el nombre de una organización existente si el slug ya está ocupado.
- Una base local vacía y una base piloto existente requieren inicializaciones distintas.

Corrección de diseño:
1. Separar la fundación genérica (tablas, columnas, constraints, RLS fail-closed) de la migración de tenant piloto.
2. La migración de datos existentes debe tener un tenant destino explícito y prevalidado, no crear/renombrar uno por slug de manera implícita.
3. El slug y nombre del tenant se confirman mediante inventario previo; conflicto debe detenerse, no actualizar nombre automáticamente.
4. Fixtures Alfa/Beta se crean solo en local por script separado.
5. El primer cliente piloto puede ser IPUC M3, pero el producto, schema, seeds y textos comerciales permanecen neutrales.

## 2. Auditoría de actor en asignaciones normalizadas

El borrador `20261128235000_service_assignments_normalized_draft.sql` registraba `creado_por` como Auth user, pero no registraba el perfil seleccionado que ejecutó la acción. Una cuenta puede tener varios perfiles; el Auth user no permite demostrar qué membresía ejerció el permiso.

Se actualizó el borrador para añadir `actor_integrante_id` con FK compuesta tenant-aware a `integrantes`. La RPC futura debe:
- derivar `creado_por` de `auth.uid()`, nunca del cliente;
- exigir `actor_integrante_id` explícito;
- validar que ese perfil pertenece a `auth.uid()`, está activo y tiene permiso en el servicio;
- validar que el integrante objetivo pertenece al mismo tenant;
- guardar actor y objetivo en la misma transacción.

El borrador continúa con `ROLLBACK;`, sin grants ni policies, y no se ejecutó.

## 3. Riesgos de integridad que dependen del baseline local

- La FK compuesta a `(organizacion_id, id)` requiere constraint/índice único exactamente compatible.
- La FK de sede a `(organizacion_id, sede_id)` requiere que toda clave histórica exista en la tabla `sedes`; el diagnóstico de huérfanos debe dar cero antes de crearla.
- La restricción `ON DELETE SET NULL (servicio_id)` depende de versión PostgreSQL y nulabilidad real de la columna; verificar localmente.
- Las constraints de integridad no deben instalarse hasta resolver duplicados, nulos y filas históricas sin tenant.
- El nombre `sede_id` es texto histórico; no convertirlo a UUID ni normalizar claves como `principal` sin migración deliberada.
- La tabla de asignaciones requiere una estrategia de backfill con reporte de filas ambiguas. No usar coincidencia por nombre ni elegir automáticamente duplicados.
- El índice único parcial de puestos debe reflejar roles realmente exclusivos; validar reglas de negocio antes de fijarlo.
- El cupo de coros necesita lock sobre servicio y una regla de capacidad guardada/derivada inequívocamente.

## 4. Orden corregido

1. Separar DDL genérico de seed/migración del tenant piloto.
2. Obtener baseline local fiel y probar reconstrucción limpia.
3. Crear fixtures Alfa/Beta independientes.
4. Diagnosticar nulos, huérfanos y duplicados; no corregir automáticamente datos ambiguos.
5. Aplicar constraints tenant-aware localmente.
6. Probar RPC v2 y actor explícito por perfil.
7. Probar asignaciones concurrentes y backfill.
8. Solo entonces adaptar frontend.

## 5. Límites

No se modificó producción, Supabase remoto, Auth, Storage, RLS, cron ni Vercel. No se ejecutó SQL. No se habilitaron pagos ni se añadieron servicios con costo.
