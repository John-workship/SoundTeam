# RPC v2 de servicios: creación y metadatos

## Contrato añadido

El draft `20261129180000_service_management_rpc_v2_selected_actor_draft.sql` incorpora:

- `soundteam_crear_servicio_v2`: creación con organización, perfil actor explícito, sede, fecha, título, observaciones, setlist, cupos de coros y orden.
- `soundteam_actualizar_datos_servicio_v2`: actualización acotada a título y cupos; no permite cambiar tenant, sede, fecha, setlist ni asignaciones.
- Helper interno `soundteam_v2_actor_gestiona_sede`, sin EXECUTE para roles API.
- Sede de transición validada contra `sedes.clave`, porque `servicios.sede_id` todavía es texto en el esquema legado.
- Admin/propietario pueden gestionar sedes activas de su organización; líder solo su propia sede; miembro no puede crear ni modificar metadatos.
- Fecha ISO, título, setlist, cupos y orden se validan en servidor.
- No existe restricción única por fecha+sede: se permiten múltiples servicios el mismo día.

## Corrección de alcance de roles en asignaciones

La revisión detectó que el helper de asignaciones v2 restringía accidentalmente al admin de organización a la sede de su perfil. Se corrigió:
- propietario/admin pueden administrar servicios de cualquier sede de su organización.
- líder administra únicamente su sede.
- miembro/músico solo puede auto-postularse en su propia sede.
- El tenant y la membresía siguen derivándose y verificándose en servidor.

## Límites

Ambos archivos son borradores con `ROLLBACK`; no se compilaron ni ejecutaron en PostgreSQL. La validación de sede por `sedes.clave` debe verificarse con todos los valores reales del catálogo y con el trigger legacy. Falta reemplazar en App.js:
- INSERT directo de `servicios` por `soundteam_crear_servicio_v2`.
- UPDATE directo de título/cupos por `soundteam_actualizar_datos_servicio_v2`.
- Envío del perfil actor seleccionado a las RPC v2 de setlist, orden y asignaciones.

No integrar todavía en el frontend: primero deben pasar las pruebas SQL y el corte RLS.
