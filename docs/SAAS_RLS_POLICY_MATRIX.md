# Matriz propuesta de políticas RLS multiiglesia

Estado: diseño pendiente de pruebas; no aplicar todavía.  
Relacionado: `tenant_authorization_helpers_draft.sql`

## Principio de autorización

Cada fila pertenece a una organización. La organización se obtiene de la fila o de su servicio padre y se valida en el servidor. El cliente no puede elegir una organización para ampliar permisos.

La autorización combina:

- Usuario autenticado y acceso habilitado (incluida la protección de contraseña temporal).
- Organización activa.
- Membresía activa del usuario en esa organización.
- Rol dentro de esa organización.
- Sede cuando la operación está limitada por sede.
- Reglas de autor/participante para operaciones de chat.

El administrador de plataforma se gestiona en una tabla independiente. El administrador de una iglesia nunca se convierte por ello en administrador de plataforma.

## Matriz de lectura y escritura propuesta

| Tabla | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| integrantes | Admin de plataforma; propietario/admin de la misma organización; miembro/líder de su sede; perfil propio según regla actual | Admin de plataforma; propietario/admin de la organización; líder de la sede para crear perfiles de miembro | Admin de plataforma; propietario/admin de la organización; líder de la sede sujeto a límites de rol | Admin de plataforma; propietario/admin de la organización; líder de sede sujeto a restricciones actuales |
| servicios | Admin de plataforma; propietario/admin de la organización; miembros/líderes de la sede | Admin de plataforma; propietario/admin; líder de la sede | Igual que INSERT, preservando reglas de servicio asignado y contraseña temporal | Igual que INSERT, preservando bloqueo por clave temporal |
| repertorio | Admin de plataforma; propietario/admin de la organización; miembros de la sede | Admin de plataforma; propietario/admin; líder de sede con permiso de repertorio | Igual que INSERT | Igual que INSERT |
| mensajes | Solo mediante el servicio padre y acceso a su organización/sede | Miembro autorizado del chat; `user_id` debe coincidir con `auth.uid()` | Autor del mensaje o rol autorizado; conservar regla de participante y líder | Líder/admin autorizado del mismo servicio; conservar las reglas actuales |

## Condiciones que no se deben simplificar

1. La coincidencia de `sede_id = 'general'` no concede acceso entre organizaciones.
2. Un usuario con varias membresías debe ser autorizado por la organización dueña de cada fila; una membresía en otra iglesia no concede permisos.
3. Los mensajes heredan el tenant del servicio. No se debe confiar en un `organizacion_id` enviado por el cliente.
4. Las operaciones de líder deben comprobar que el perfil de líder pertenece a la misma organización y sede que el recurso.
5. El perfil propio no debe permitir leer perfiles ajenos ni editar campos protegidos.
6. Los roles `propietario` y `admin` se limitan a una organización. No pueden crear administradores de plataforma.
7. Las políticas de Storage para avatares deben seguir limitando la carpeta al usuario autenticado. Los logos organizacionales tendrán reglas separadas.
8. Todas las RPC SECURITY DEFINER que escriben datos deben repetir la validación de organización y permisos internamente.
9. No retirar la validación de contraseña temporal ni los triggers existentes hasta probar la nueva versión.

## Reglas de chat pendientes

Antes de sustituir las políticas de `mensajes`, hay que portar la lógica actual de participante del servicio a una función tenant-aware. Debe contemplar voz principal, coros e instrumentos, evitando que nombres iguales en iglesias distintas creen participación cruzada. Se recomienda usar IDs de usuario/perfil cuando existan y mantener la compatibilidad histórica solo con una comprobación inequívoca dentro de la misma organización y sede.

## Pruebas negativas obligatorias

Con dos organizaciones A y B que tengan ambas una sede llamada `general`:

- Usuario A no puede listar integrantes, servicios, repertorio ni mensajes de B.
- Usuario A no puede consultar ni modificar filas de B conociendo sus UUID o IDs numéricos.
- Usuario A no puede insertar una fila con `organizacion_id` de B.
- Usuario A no puede usar RPC de B, aunque conozca `servicio_id`.
- Un líder de A no puede administrar sedes o miembros de B.
- Un administrador de A no puede administrar usuarios/roles de B.
- Una membresía activa de A no concede ningún permiso en B.
- Los archivos de avatar y logos de B no son accesibles para A.

## Próxima decisión técnica

Antes de escribir el reemplazo definitivo de políticas, resolver:

- Si una persona puede tener varios perfiles en una misma organización.
- Si un líder puede liderar varias sedes en una misma organización.
- Si el chat permitirá edición del autor por un periodo o sin límite (hoy se mantiene la regla existente).
- Si el administrador/propietario de una organización puede ver y gestionar todas sus sedes.

No se ha ejecutado ninguna política ni función de este documento. No hay cambios en producción. No se han creado planes, pruebas comerciales, suscripciones ni pagos.
