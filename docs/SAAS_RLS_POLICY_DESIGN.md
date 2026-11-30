# Diseño de políticas RLS y acceso por tabla — SoundTeam SaaS

Fecha: 2026-11-28
Rama: `saas-multiiglesia`
Estado: diseño de seguridad para revisión y pruebas locales. No es migración ejecutable ni autorización de cambio remoto.

## 1. Dictamen y decisión arquitectónica

La RLS multiiglesia no está implementada. Las 16 policies históricas observadas siguen siendo las reglas efectivas de producción y se basan principalmente en sede, helpers legacy o identidad de autor/participante. Este documento define el objetivo, no afirma que esté desplegado.

**Decisión clave para multiperfil:** no usar una variable de sesión, `app.*`, `localStorage`, metadata editable ni un claim de cliente como autoridad para determinar el perfil seleccionado. PostgreSQL/PostgREST no ofrece un contexto de perfil seleccionado confiable en las consultas directas actuales.

Por ello, el modelo objetivo es:

1. Las tablas tenant no conceden acceso directo de escritura a `anon` ni `authenticated`.
2. Las lecturas y mutaciones de negocio pasan por RPC públicas versionadas, mínimas y con `p_actor_integrante_id` explícito.
3. Cada RPC valida en servidor `auth.uid()` + perfil exacto + estado + organización derivada del recurso + sede/servicio + capacidad.
4. RLS permanece habilitada y cerrada por defecto como defensa adicional; las policies no deben intentar adivinar el perfil activo consultando todas las membresías.
5. Los helpers internos viven en esquema no expuesto, con ACL mínima. Las RPC SECURITY DEFINER validan autorización internamente y usan `search_path = ''` y nombres cualificados.
6. No se concede bypass ordinario al administrador de plataforma.

La selección de perfil no es una credencial secreta: el usuario puede enviar el ID de uno de sus perfiles, pero el servidor debe demostrar que ese perfil pertenece exactamente a `auth.uid()` y que tiene permiso para el recurso solicitado.

## 2. Reglas comunes de autorización

Toda RPC de negocio debe aplicar, en este orden:

1. Sesión autenticada: `auth.uid() IS NOT NULL`.
2. Acceso habilitado: conservar `soundteam_acceso_habilitado()` y bloquear cualquier operación protegida mientras exista cambio de contraseña temporal pendiente.
3. Perfil actor: existe, está activo y su `user_id = auth.uid()`; no aceptar perfiles suspendidos, invitaciones no aceptadas ni perfiles de otra cuenta.
4. Tenant: obtener `organizacion_id` desde la fila objetivo o su recurso padre. No confiar en el tenant enviado por el cliente.
5. Membresía: el perfil actor está vinculado a la misma organización y la organización está activa.
6. Alcance: comprobar sede, servicio, asignación y capacidad exacta que requiere la operación.
7. Integridad: validar FKs tenant-aware, estado y restricciones de negocio en la misma transacción.
8. Auditoría: registrar Auth user y perfil actor en cada mutación relevante.
9. Fallo seguro: cualquier NULL, ambigüedad, conflicto o referencia cruzada deniega la operación.

No sumar capacidades de otros perfiles de la misma cuenta. No permitir que un admin de otra organización, un administrador de plataforma o un líder de otra sede pase una autorización ordinaria.

## 3. Matriz objetivo por recurso

| Recurso | Lectura | Alta | Modificación | Eliminación |
|---|---|---|---|---|
| organizaciones | Miembros activos de la organización, datos no sensibles | Solo flujo controlado de creación/onboarding | Propietario/admin de esa organización; campos de identidad protegidos | No disponible como borrado ordinario; proceso de cierre/retención aparte |
| sedes | Perfiles autorizados de la organización según alcance | Propietario/admin | Propietario/admin | Propietario/admin, solo si no deja referencias; preferir desactivar |
| integrantes | Perfil propio y directorio permitido por sede/organización | Admin; líder solo si se aprueba alta limitada | Admin; líder solo campos permitidos y alcance de sede. Nunca cambiar Auth, tenant o rol elevado desde payload | Admin; líder solo si política explícita y sin romper historial; preferir suspender |
| servicios | Admin de organización; líder de su sede; miembro según visibilidad aprobada | Admin/líder de sede | Admin/líder de sede; campos sensibles mediante RPC dedicada | Admin/líder según regla de bloqueo temporal; preferir cancelar/archivar y conservar historial |
| repertorio | Perfiles con acceso a catálogo de la organización/sede | Admin/líder autorizado | Admin/líder autorizado | Admin/líder autorizado; validar referencias a setlists |
| asignaciones de servicio | Participantes autorizados y administradores del alcance | Admin/líder; postulaciones mediante RPC propia | Admin/líder; perfil puede modificar solo su postulación si regla lo permite | Admin/líder; usuario solo retira su postulación permitida |
| mensajes | Participantes autorizados del servicio | Participante autorizado; autor derivado de perfil/Auth | Autor original dentro de regla temporal que se defina; moderador autorizado | Autor propio solo si regla aprobada; moderación separada y auditada |
| invitaciones | Admin de organización y destinatario con token válido, sin enumeración | Admin de esa organización | Revocación/expiración por admin actor de esa organización | No borrar físicamente; revocar y conservar auditoría |
| claves temporales | Solo funciones internas/administración acotada | Flujo administrativo autorizado | Flujo de restablecimiento controlado | No acceso directo desde cliente |
| Storage avatars | Acceso privado al avatar propio; lectura compartida solo si la política actual lo permite expresamente | Usuario propio | Usuario propio | Usuario propio o limpieza controlada |
| Storage logos | Lectura pública solo si se decide que el logo es público; de lo contrario membresía | Admin organización | Admin organización | Admin organización; limpieza auditada |

Esta matriz no amplía capacidades históricas. Cuando el permiso exacto no está cerrado, se aplica la opción restrictiva hasta validarlo con regresión funcional.

## 4. Reglas específicas por tabla activa

### 4.1 integrantes

- El tenant se obtiene de la fila y se valida contra la sede.
- Un perfil puede leer su propio registro y los perfiles que el directorio de su sede le permita ver.
- Los listados deben paginar y filtrar en servidor; no usar SELECT directo con filtros de cliente como control de seguridad.
- Alta, cambio de rol, cambio de sede, suspensión, vínculo Auth y eliminación pasan por RPC específicas.
- Un líder no puede crear admin/propietario ni cambiar `user_id`, tenant o privilegios protegidos.
- El trigger `soundteam_proteger_integrantes` no se desactiva ni debilita. Sus excepciones para postgres/service_role obligan a que cada wrapper privilegiado haga autorización completa.
- El índice global de email/user_id no se modifica hasta tener selector, RPC, trigger e invitaciones probados.

### 4.2 servicios

- Tenant y sede se derivan de la fila del servicio.
- Los servicios con la misma sede lógica (por ejemplo, `general`) en organizaciones distintas no comparten acceso.
- Crear múltiples servicios por día debe seguir permitido; la unicidad, si existe, debe incluir la clave de negocio correcta y no solo fecha+sede.
- Edición de setlist/orden no se concede por tener un instrumento en el perfil: requiere asignación efectiva al servicio o capacidad administrativa aprobada.
- Conservar bloqueo por clave temporal y reglas de protección actuales.
- Cancelar/archivar es preferible a borrar servicios históricos.

### 4.3 repertorio

- La organización se deriva de la fila; validar la sede/catálogo dentro de esa organización.
- La lectura sigue el alcance de catálogo autorizado; la escritura requiere permiso de gestión de repertorio del perfil actor exacto.
- No aceptar `sede_id` o `organizacion_id` sin comprobar que la relación existe y pertenece al tenant.
- Validar referencias desde setlists antes de eliminar canciones.

### 4.4 mensajes

- El tenant se deriva exclusivamente de `mensajes.servicio_id → servicios.organizacion_id`; el cliente no puede declarar un tenant alternativo.
- SELECT exige acceso al chat del servicio para el perfil actor.
- INSERT exige participación/autorización en ese servicio; autor Auth y perfil se derivan/validan en servidor.
- UPDATE del autor solo afecta su propio mensaje; moderación ajena es una capacidad separada y auditada.
- DELETE propio y moderación son acciones distintas; no permitir borrar mensajes de terceros por ser participante.
- Mensajes huérfanos o con servicio no resoluble quedan inaccesibles hasta reconciliación explícita.
- No usar nombre visible, correo o JSON legacy como identidad de autor/participante.

## 5. Tablas internas y Storage

### Invitaciones

- RLS habilitada y acceso directo a tablas revocado a roles API.
- Crear/revocar mediante wrappers con actor perfil explícito y tenant derivado.
- Token aleatorio criptográficamente seguro de al menos 32 bytes; almacenar solo hash SHA-256.
- Aceptación: email Auth confirmado coincide exactamente con destinatario; bloqueo de fila; token no expirado/no consumido; actualización del perfil objetivo debe afectar exactamente una fila; consumo y vínculo en una transacción.
- El destinatario solo recibe una respuesta que no permita enumerar organizaciones/correos.
- No registrar token claro en logs ni tablas.
- Revocación/expiración se conserva para auditoría; no se concede acceso directo a `authenticated`.

### Asignaciones

- RLS activa y cerrada a escritura directa.
- Una asignación identifica organización, servicio, integrante y rol por IDs.
- Puestos exclusivos protegidos por índices/constraints parciales.
- Cupo de coros validado con bloqueo transaccional; probar carreras reales de dos sesiones.
- No backfill automático si el nombre/JSON legacy es ambiguo.

### Storage

- Mantener `avatars` privado y límite/MIME existentes; no reutilizar scripts antiguos que vuelven público el bucket.
- Las policies deben validar el UUID Auth propietario para avatar personal. No conceder lectura por conocer una ruta.
- Logos requieren diseño separado: prefijo tenant, tipo/tamaño permitido, ACL de lectura definida y escritura exclusiva de admin organización.
- No crear bucket nuevo hasta confirmar necesidad y que el plan gratuito vigente lo soporta sin costo.

## 6. Sustitución de las 16 policies históricas

El inventario disponible confirma 16 policies históricas en cuatro tablas activas, pero el material documental actual no conserva la definición completa y verificable de cada nombre, comando, rol, USING y WITH CHECK. No inventar nombres ni expresiones.

Antes de preparar el SQL de corte, obtener un manifiesto de `pg_policies` desde el baseline local fiel y producir una tabla con:
- tabla y nombre exacto;
- comando (SELECT/INSERT/UPDATE/DELETE/ALL);
- roles;
- expresión USING;
- expresión WITH CHECK;
- helper/RPC invocada y su ACL;
- consumidores/callsites actuales;
- destino (reemplazar, conservar temporalmente o retirar);
- prueba positiva y negativa asociada.

**Regla PostgreSQL:** policies permisivas se combinan con OR. Añadir una policy SaaS más restrictiva sin retirar la policy histórica permisiva no cierra el acceso.

Secuencia de sustitución local:
1. Restaurar baseline fiel y capturar manifiesto antes del cambio.
2. Ejecutar pruebas de referencia del producto actual.
3. Preparar migración transaccional que revoque grants directos innecesarios y reemplace todas las policies afectadas en el mismo corte.
4. Mantener RLS habilitada durante todo el proceso; nunca usar `DISABLE ROW LEVEL SECURITY` como atajo.
5. Aplicar el nuevo conjunto cerrado por defecto, incluidos roles API y tablas internas.
6. Ejecutar pruebas con dos tenants, sedes homónimas, perfiles múltiples, IDs conocidos, estados suspendidos y llamadas RPC directas.
7. Ejecutar regresión de servicios, repertorio, chat, asignaciones, proyección y Storage.
8. Verificar nuevamente `pg_policies`, grants, ACL, owners y exposición PostgREST.
9. Probar rollback en la base desechable y restaurar exactamente el conjunto anterior.
10. Solo después de evidencias reproducibles, presentar un plan de corte independiente para aprobación explícita. Nunca aplicar a producción automáticamente.

No se debe retirar una policy histórica en producción hasta que el reemplazo esté probado, todos los callsites estén migrados y exista autorización explícita.

## 7. Pruebas obligatorias

### Aislamiento
- Alfa no lee ni modifica Beta con SELECT, filtros, IDs conocidos, RPC ni Storage.
- Dos organizaciones con sede `general` no comparten filas ni permisos.
- Perfil miembro no hereda permiso de perfil admin/líder de la misma cuenta.
- Un perfil de Alfa no puede operar en otra sede de Alfa si su alcance no lo permite.
- Perfil/organización suspendidos y contraseña temporal pendiente deniegan todas las rutas protegidas.

### Chat y asignaciones
- No participante no lee ni publica en chat.
- Participante no edita ni elimina mensajes ajenos.
- Voz principal solo edita el servicio donde está asignada y solo las capacidades aprobadas.
- Instrumentista no asignado no modifica setlist/orden.
- Doble postulación a puesto exclusivo: solo una transacción gana.
- Dos postulaciones al último cupo de coros: solo una gana.

### Invitaciones y perfiles
- Invitación de una organización no puede ser usada para otra.
- Token expirado, revocado, consumido o con correo Auth no confirmado: denegado.
- Dos aceptaciones simultáneas producen un solo vínculo.
- Usuario con varios perfiles ve todos los perfiles elegibles y selecciona uno; no hay claim automático por email ni selección arbitraria `LIMIT 1`.
- Revocar una invitación no suspende ni altera otros perfiles del usuario.

### Regresión
- Mantener login/cambio de contraseña temporal.
- Crear varios servicios el mismo día.
- Mantener repertorio, setlist, orden, chat, proyección y permisos actuales dentro del tenant piloto.
- Mantener avatar privado y URLs firmadas con el comportamiento aprobado.

## 8. Dependencias que bloquean implementación

- Baseline local completo y reproducible.
- Inventario exacto de las 16 policies y grants.
- Inventario ACL/owner/search_path/exposición de todas las funciones llamadas por RLS.
- Diseño final de visibilidad de integrantes y chat.
- Contrato RPC v2 con perfil actor explícito.
- Selector de perfiles e invitaciones probados antes de retirar índices/claim legacy.
- Asignaciones normalizadas y backfill con manifiesto.
- Pruebas PostgreSQL reales, incluidas concurrencia y rollback.

## 9. Límites y estado

- Este archivo es documentación de diseño, no SQL ejecutable.
- No se editaron policies, grants, triggers, funciones ni datos.
- No se ejecutó SQL ni se consultaron filas personales.
- No se modificó App.js, Auth, Storage, cron ni Vercel.
- No se desplegó ni fusionó.
- No se activaron pagos, trials con tarjeta, servicios externos ni proyectos remotos nuevos.
- Costo incremental: $0.

## 10. Próximo bloque

1. Completar inventario policy-by-policy y grants desde el manifiesto reproducible.
2. Diseñar RPC v2 de lectura/escritura para sustituir accesos directos del frontend.
3. Revisar chat, Storage y cron con el mismo contrato de actor/tenant.
4. Preparar fixtures y pruebas SQL automatizadas para Alfa/Beta.
5. No tocar App.js hasta que el backend supere las pruebas locales.
