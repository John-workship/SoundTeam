# Revisión RLS y triggers — SoundTeam multiiglesia

**Solo lectura sobre producción. No se modificó Supabase.**

## Policies actuales observadas

### integrantes
- SELECT: acceso habilitado y admin global o pertenencia a la sede; muestra perfiles de miembros de esa sede y el perfil propio.
- INSERT/UPDATE/DELETE: dependen de admin global y líder de sede, con restricciones de rol.
- Riesgo SaaS: todas las comprobaciones se basan en `sede_id`, sin comprobar `organizacion_id`. Además, DELETE contiene una excepción por correo literal del administrador actual.

### servicios
- SELECT: admin global o pertenencia a sede.
- INSERT/UPDATE/DELETE: gestión de sede.
- Riesgo SaaS: un usuario de otra organización con una sede coincidente no debe poder pasar las funciones de autorización.

### repertorio
- SELECT: admin global o pertenencia a sede.
- INSERT/UPDATE/DELETE: `soundteam_puede_gestionar_repertorio(sede_id)`.
- Riesgo SaaS: la función de autorización debe recibir/derivar organización y sede desde membresía verificada en servidor.

### mensajes
- Todas las operaciones exigen `servicio_id` no nulo.
- SELECT/INSERT validan acceso al chat mediante el servicio.
- UPDATE/DELETE permiten ciertas operaciones a líder/admin y al autor/participante.
- Riesgo SaaS: la comprobación del servicio debe verificar explícitamente el tenant de la membresía; no confiar solo en el ID de servicio enviado por cliente.

## Triggers actuales
- `integrantes.soundteam_proteger_integrantes`: BEFORE INSERT y UPDATE.
- `servicios.soundteam_bloquear_servicio_clave_temporal`: BEFORE INSERT, UPDATE y DELETE.
- No se observó trigger directo en repertorio o mensajes en este inventario.

## Cambios obligatorios antes de onboarding multiiglesia
1. Crear helpers seguros como `soundteam_es_miembro_organizacion(org_id)`, `soundteam_pertenece_a_sede(org_id, sede_id)` y `soundteam_puede_gestionar_sede(org_id, sede_id)`.
2. Helpers SECURITY DEFINER con `search_path = ''`, referencias totalmente calificadas, mínimo privilegio y sin confiar en organización suministrada por el cliente.
3. Reescribir policies de las cuatro tablas activas para validar organización y sede. Mantener control de contraseña temporal.
4. Revisar todas las RPC que aceptan IDs de servicio, perfil o sede: resolver organización desde la fila y verificar membresía dentro de esa organización.
5. Eliminar el correo hardcodeado de las policies y separar administración de plataforma mediante tabla protegida y procedimiento de alta controlado.
6. Mantener policies de Storage privadas y extenderlas a tenant sin romper rutas de avatar existentes.
7. Probar con dos organizaciones y la misma clave de sede ('general') que no exista lectura, escritura, chat, RPC ni acceso a avatar cruzado.

## No hacer todavía
- No desactivar RLS.
- No borrar ni reemplazar policies en producción.
- No eliminar el índice único global de email ni la unicidad de user_id.
- No desplegar la rama ni aplicar la migración borrador.
- No crear planes, trial, suscripciones, facturación ni pagos.
