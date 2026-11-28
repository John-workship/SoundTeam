# Revisión estática complementaria de borradores SQL SaaS

Fecha: 2026-11-28
Rama: `saas-multiiglesia`
Estado: revisión de texto remoto; no es validación PostgreSQL. Ningún SQL fue ejecutado.

## Alcance

Se revisaron los ocho archivos de `supabase/drafts/migrations/`, los contratos RPC, el plan de migración y el plan de pruebas. Los ocho borradores terminan en `ROLLBACK;`. Esto evita persistencia accidental al ejecutar el bloque tal como está, pero no valida sintaxis, dependencias, permisos, comportamiento ni seguridad.

## Hallazgos bloqueantes

### 1. El helper de perfil seleccionado aún no está integrado

`20261128213000_selected_profile_authorization_helpers_draft.sql` crea helpers privados que reciben `p_integrante_id`, pero el borrador de reemplazos de RPC de `20261128190000_tenant_rpc_trigger_replacements_draft.sql` sigue definiendo `soundteam_tenant_perfil_usuario(p_organizacion_id)` y las RPC legacy sin perfil explícito.

Consecuencia: el nuevo helper privado no corrige por sí mismo las rutas públicas existentes. No habilitar ninguna RPC de negocio hasta versionar/reemplazar cada firma y demostrar que todas las llamadas validan el mismo perfil explícito.

### 2. Crear/revocar invitaciones agrega permisos de perfiles

En `20261128200000_organization_invitations_draft.sql`, las funciones de crear y revocar invitaciones comprueban si existe cualquier membresía admin/propietario activa de la cuenta dentro de la organización; no reciben ni validan un `p_actor_integrante_id` seleccionado.

Consecuencia: si una cuenta tiene varios perfiles en la misma iglesia, el perfil miembro podría invocar la RPC y aprovechar el perfil admin de esa cuenta. Esto contradice el principio de no sumar permisos entre perfiles.

Corrección requerida: crear/revocar deben recibir el perfil actor explícito y validar la membresía exacta, rol, estado, organización y alcance del perfil. El administrador de plataforma no debe actuar como bypass implícito para administrar invitaciones de cualquier iglesia; si se necesita soporte de plataforma, diseñar una operación separada, auditable y limitada.

### 3. Las RPC de reemplazo no son todavía RPC v2

El borrador `20261128190000_tenant_rpc_trigger_replacements_draft.sql` conserva firmas públicas sin `p_integrante_id` y el helper de perfil único por organización. El documento de contrato v2 no modifica el SQL automáticamente.

Corrección requerida: no reutilizar estas funciones como API SaaS final. Crear nombres/versiones v2 con perfil explícito y autorización dentro de cada transacción; mantener las legacy fuera de uso hasta un corte coordinado.

### 4. Seguridad de funciones y esquema privado incompleta

El borrador de helpers privados ya usa `search_path = ''` y revoca acceso a los roles API. Sin embargo, los borradores anteriores siguen creando varios helpers y RPC SECURITY DEFINER en `public`.

Corrección requerida: inventario función por función de propietario, ACL, grants heredados, esquema expuesto, dependencias desde RLS y capacidad real de invocación. Mover lógica interna a `private` solo después de verificar que los wrappers propietarios pueden llamarla sin conceder USAGE a los roles API. Mantener públicos únicamente los wrappers necesarios.

### 5. Excepción del trigger al aceptar invitación sigue sin estar probada

La aceptación actualiza `integrantes.user_id` desde una RPC SECURITY DEFINER. El trigger histórico concede tratamiento especial a propietarios privilegiados. El borrador no demuestra todavía que el propietario efectivo de la función y la cadena de llamadas permitan exactamente esa operación y ninguna otra.

Corrección requerida: probar en entorno desechable con los propietarios/roles reales del esquema. La aceptación debe vincular solo el perfil de la invitación y nunca permitir cambiar un vínculo existente. No desactivar el trigger ni ampliar sus excepciones.

### 6. Administración de plataforma debe mantenerse separada

El borrador de invitaciones permite que `soundteam_es_admin_plataforma()` satisfaga la autorización para crear/revocar invitaciones. Esto puede ser una capacidad de soporte deliberada, pero no está definida ni auditada como tal en el modelo de producto.

Corrección requerida: eliminar ese bypass de las RPC ordinarias de organización. Si se requiere soporte de plataforma, documentar una RPC separada, con motivo obligatorio, auditoría y alcance mínimo. Nunca crear membresía de iglesia por ser administrador de plataforma.

## Hallazgos importantes que requieren cotejo local

- Confirmar tipos reales de `sede_id`, `rol_acceso`, roles de membresía, columnas y constraints antes de compilar los borradores.
- Confirmar si `extensions.gen_random_bytes` y `extensions.digest` están disponibles con esos nombres y permisos en el baseline.
- Confirmar visibilidad de `auth.users.email_confirmed_at` bajo el propietario real de la función.
- Revisar si el `ON CONFLICT (organizacion_id, integrante_id)` coincide exactamente con una constraint/índice único existente y cómo se comporta si el perfil ya pertenece a otra cuenta.
- Definir si el perfil objetivo debe tener email de contacto igual al email invitado, además de almacenar el destinatario normalizado.
- Revisar el trigger `soundteam_proteger_integrantes` y las excepciones para postgres/service_role en todas las funciones SECURITY DEFINER.
- Comprobar que cada policy RLS no llama a helpers públicos que agreguen permisos de todas las membresías.
- Confirmar que la tabla de asignaciones normalizada tiene constraints tenant-aware y que todos los escritores bloquean el servicio.
- La detección estática por patrones no sustituye parseo SQL, pruebas de permisos ni pruebas concurrentes.

## Elementos que sí están mejor encaminados

- Los borradores permanecen fuera de `supabase/migrations/` y terminan en `ROLLBACK;`.
- El helper privado nuevo usa `search_path = ''` y revoca privilegios a roles API.
- La aceptación de invitaciones ya no intenta actualizar a vencida y después lanzar una excepción; la expiración se separó a una función de mantenimiento.
- El flujo de invitación exige correo Auth confirmado y token hash.
- La migración de asignaciones normalizadas está aislada como borrador y no altera JSON legacy.

## Puerta para avanzar

No retirar `ROLLBACK`, no ejecutar borradores, no modificar App.js y no tocar producción hasta que:
1. todas las RPC de negocio y administración reciban perfil actor explícito;
2. se elimine la agregación de permisos entre perfiles;
3. se cierre el bypass de administrador de plataforma en invitaciones ordinarias;
4. trigger, owner, ACL y esquema privado estén probados localmente;
5. exista baseline local reproducible y pasen las pruebas A-F de `SAAS_SYNTHETIC_FIXTURES_AND_ISOLATION_TESTS.md`.

Producción, Supabase remoto, Auth, Storage, RLS, cron y Vercel no se modificaron. Sin costos ni pagos.
