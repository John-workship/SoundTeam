# Brechas de seguridad para la migración multiiglesia

Fecha: 2026-11-28  
Proyecto: SoundTeam  
Rama de trabajo: `saas-multiiglesia`

## Hallazgos confirmados en la base actual

Consulta de solo lectura. No se modificó producción.

### 1. Administrador global codificado en una función

`soundteam_es_admin_global()` reconoce un UUID y un correo escritos directamente en el código SQL. Este mecanismo no sirve como modelo de administración de una plataforma SaaS.

Cambio requerido:

- Sustituir la excepción codificada por una tabla controlada de administradores de plataforma.
- Separar claramente el administrador de plataforma del administrador de una organización.
- Los administradores de una iglesia solo tendrán autoridad dentro de su propia organización.
- No asignar automáticamente el rol de administrador de plataforma a ningún usuario nuevo.

### 2. Helpers de autorización basados únicamente en sede

Los helpers actuales consultan `integrantes.user_id` y `integrantes.sede_id`. Los permisos futuros deben comprobar, como mínimo:

1. Identidad autenticada.
2. Membresía vigente en la organización propietaria del recurso.
3. Rol dentro de esa organización.
4. Pertenencia a la sede cuando la acción dependa de una sede.

El ID de organización enviado por el cliente nunca será suficiente por sí solo para conceder acceso.

### 3. Vinculación de cuenta por correo

`claim_soundteam_profile()` vincula una cuenta autenticada a todos los perfiles disponibles con el mismo correo. Esto presupone una sola organización y debe rediseñarse antes de permitir múltiples perfiles.

El nuevo proceso debe evitar reclamaciones masivas o ambiguas. Debe vincular una invitación/perfil concreto y verificar organización, correo confirmado y estado de la invitación.

### 4. Funciones SECURITY DEFINER

Las funciones SECURITY DEFINER actuales deben revisarse individualmente. Las operaciones de escritura deben validar organización y membresía dentro de la propia función, no depender de que el frontend haya filtrado correctamente.

Funciones identificadas para adaptación:

- `claim_soundteam_profile`
- `postularse_servicio`
- `retirar_postulacion_servicio`
- `soundteam_actualizar_orden_bloques`
- `soundteam_actualizar_perfil`
- `soundteam_actualizar_servicio_asignado`
- `soundteam_es_admin_global`
- `soundteam_es_lider_de_sede`
- `soundteam_es_participante_servicio`
- `soundteam_listar_integrantes_visibilidad`
- `soundteam_mantener_servicios_meses`
- `soundteam_pertenece_a_sede`
- `soundteam_puede_acceder_chat_servicio`
- `soundteam_puede_gestionar_repertorio`
- `soundteam_puede_gestionar_sede`

### 5. Storage de avatares

Las cuatro políticas actuales del bucket `avatars` limitan cada carpeta al UUID del usuario autenticado. Esto mantiene el aislamiento de los avatares personales.

No cambiar estas políticas sin necesidad. Si se agregan logos o recursos compartidos de una organización, deben tener una ruta y políticas separadas que comprueben la membresía de esa organización. No permitir que un usuario cambie el ID de carpeta para acceder a archivos de otra iglesia.

### 6. Trigger de integrantes

`soundteam_proteger_integrantes` protege cambios de rol, usuario vinculado, sede y PIN, pero su autorización de líder está basada en sede. Debe validar también que el integrante y el líder pertenecen a la misma organización. El trigger debe conservar las protecciones actuales y evitar que un administrador local se eleve a administrador de plataforma.

### 7. Trigger de servicios y contraseñas temporales

El trigger `soundteam_bloquear_servicio_clave_temporal` debe revisarse para conservar el bloqueo actual durante la migración. No retirar ni debilitar la protección de contraseña temporal al introducir el nuevo modelo.

### 8. Generación y limpieza de servicios

La función `soundteam_mantener_servicios_meses()` recorre una lista fija de cuatro sedes y elimina servicios anteriores al mes actual. Debe cambiarse para:

- Iterar sobre sedes activas registradas en cada organización.
- Insertar servicios con la organización y sede correctas.
- Evitar duplicados con una clave única que incluya organización, sede y fecha (si el modelo de negocio confirma un solo servicio por día y sede).
- No borrar ni modificar servicios pertenecientes a otra organización.
- Definir explícitamente la política de retención histórica antes de ejecutar cualquier limpieza.

La limpieza histórica es especialmente sensible y no se debe migrar automáticamente sin una política aprobada y pruebas.

## Controles obligatorios antes de producción

- Pruebas positivas y negativas con dos organizaciones aisladas.
- Intentos de acceso cruzado por SELECT, INSERT, UPDATE y DELETE.
- Pruebas de chat por servicio y de RPC SECURITY DEFINER.
- Pruebas de acceso cruzado a Storage.
- Pruebas de usuarios que pertenecen a varias organizaciones.
- Pruebas de administradores locales y administradores de plataforma.
- Backup restaurable y plan de reversión probado.
- Validación de cron y retención de servicios.

## Fuera de alcance

No se implementan pagos, planes, suscripciones, pruebas comerciales, facturación ni pasarelas. No se ejecuta esta revisión en producción ni se aplican cambios de base de datos.
