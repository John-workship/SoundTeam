# Contrato consolidado de RPC SaaS v2

Fecha: 2026-11-28
Rama: `saas-multiiglesia`
Estado: especificación de diseño. No implementada ni ejecutada.

## 1. Principios no negociables

1. La identidad autenticada procede exclusivamente de `auth.uid()`; nunca aceptar un UUID de usuario como autoridad desde el cliente.
2. Toda operación dependiente de un perfil recibe el `p_integrante_id` seleccionado y valida la membresía exacta de ese perfil.
3. No combinar permisos de perfiles distintos aunque pertenezcan a la misma cuenta Auth.
4. El tenant se deriva del recurso (servicio, mensaje, invitación o perfil). Si una firma recibe `p_organizacion_id` por conveniencia, se compara con el tenant derivado y nunca se usa como única prueba.
5. La sede y el rol se consultan en la base de datos. No confiar en `p_sede_id`, `p_rol`, `p_rol_acceso`, nombre, correo ni datos de localStorage.
6. Las comprobaciones de autorización y la mutación ocurren dentro de la misma transacción/RPC.
7. RLS permanece activa como segunda barrera. Ocultar botones en App.js no es seguridad.
8. Ninguna fase habilita pagos, planes, checkout, pasarela, servicios de correo de pago ni proyectos remotos adicionales.

## 2. Contexto de perfil

### RPC de listado

`soundteam_listar_mis_perfiles_v2()` no recibe parámetros. Requiere sesión Auth válida y acceso habilitado. Devuelve una fila por membresía activa perteneciente a `auth.uid()`, unida al perfil y organización coincidentes y activa.

Campos permitidos: `organizacion_id`, nombre/slug de organización, `integrante_id`, nombre visible del perfil, `sede_id`, roles musicales visibles, rol de organización y estado necesario para presentación.

No devuelve correo, UUID Auth, PIN, token, hash, datos de contraseña temporal ni secretos. No devuelve invitaciones pendientes como si fueran perfiles accesibles. No selecciona un perfil en servidor.

### Validador interno común

La implementación debe tener un helper interno equivalente a:

- sesión: `auth.uid() IS NOT NULL`;
- acceso: `soundteam_acceso_habilitado()`;
- membresía: `auth_user_id = auth.uid()`, `integrante_id = p_integrante_id`, estado activo;
- coherencia: organización de membresía = organización del perfil = organización del recurso;
- sede: perfil autorizado para la sede del recurso;
- estado: organización activa y perfil/membresía no suspendidos.

El helper no puede buscar “el perfil del usuario” con `LIMIT 1`, `MIN()`, nombre, correo ni orden. Si el esquema final exige una relación distinta, se documentará antes de implementar; no se relajará la validación.

## 3. Firmas y autorización por dominio

Las firmas son contratos orientativos; deben cotejarse con tipos y nombres reales del baseline local antes de escribir migraciones.

### Organizaciones y perfiles

- `soundteam_listar_mis_perfiles_v2()`: sin parámetros; lectura propia derivada de Auth.
- Las RPC de actualización de perfil reciben `p_integrante_id` y validan que el actor sea ese perfil o un administrador autorizado de la misma organización, según la acción.
- Administrar usuarios, roles e invitaciones es exclusivo del administrador de la organización. Un líder no obtiene esa capacidad por defecto.
- La administración de plataforma es independiente y no crea membresías de iglesia.

### Invitaciones

Crear invitación:
- Solo administrador activo de la organización.
- El perfil objetivo debe pertenecer a esa organización y no estar vinculado a otra cuenta.
- Token aleatorio criptográficamente seguro de al menos 32 bytes; persistir solo SHA-256.
- Correo normalizado, creador, perfil, organización, vencimiento y auditoría.
- Vencimiento propuesto: 72 horas. Un token, un perfil, un solo uso.

Aceptar invitación:
- Sesión Auth válida y correo Auth confirmado.
- Comparar correo normalizado de Auth con el destinatario.
- Bloquear la invitación con `FOR UPDATE`; comprobar pendiente, no vencida, no revocada y no consumida.
- Comprobar que el perfil aún pertenece a la organización y no está vinculado a otra cuenta.
- Vincular exactamente el perfil invitado y consumir invitación atómicamente.
- No reemplazar ni borrar otras membresías de la cuenta.
- No intentar actualizar estado a vencida y luego lanzar excepción: la excepción revierte toda la transacción. La aceptación devuelve error; un proceso de mantenimiento separado marca vencidas.
- No desactivar ni debilitar el trigger histórico de protección de `integrantes.user_id`. Diseñar una ruta de vinculación estrecha, auditable y no reutilizable, y probarla localmente.
- No exponer token ni hash en logs, tablas consultables por cliente o respuestas posteriores.

Revocación y mantenimiento:
- Revocar solo invitaciones de la propia organización y con permiso de administrador.
- El mantenimiento de expiración es una función separada, no invocable por `anon` ni `authenticated`; si requiere `service_role`, su ejecución queda fuera de la app cliente.

### Asignaciones musicales

- Fuente de verdad: `servicio_asignaciones`, identificada por `servicio_id`, `organizacion_id`, `integrante_id` y rol normalizado.
- Los nombres solo son etiquetas de presentación, nunca claves de identidad.
- `soundteam_postularse_servicio_v2(p_servicio_id, p_integrante_id, p_rol)`: valida perfil, organización, sede y rol musical; bloquea el servicio `FOR UPDATE`; valida puesto/cupo e inserta en la misma transacción.
- `soundteam_retirar_asignacion_servicio_v2(p_servicio_id, p_actor_integrante_id, p_objetivo_integrante_id, p_rol)`: valida actor y objetivo por IDs; actor administrador/líder autorizado según la acción; no acepta nombres.
- `soundteam_listar_asignaciones_servicio_v2(p_servicio_id, p_integrante_id)`: valida acceso al servicio y devuelve solo datos mínimos de presentación.
- Puestos exclusivos: una sola asignación activa por servicio/rol mediante constraint o índice único parcial.
- Coros: cupo validado bajo bloqueo transaccional del servicio; no depender de un COUNT sin lock.
- La base debe rechazar duplicados y ocupaciones simultáneas; las constraints son la última barrera.
- No convertir los JSON legacy `voces`/`instrumentos` en una segunda fuente de verdad. Conservarlos en solo lectura durante una transición controlada y retirar su uso después de comprobar equivalencia.

### Setlist y orden

- `soundteam_actualizar_servicio_asignado_v2(p_servicio_id, p_integrante_id, p_observaciones, p_setlist)`.
- `soundteam_actualizar_orden_bloques_v2(p_servicio_id, p_integrante_id, p_orden)`.
- La autorización se comprueba dentro de cada mutación: administrador de organización, líder de sede, voz principal asignada a ese servicio o rol instrumental que tenga permiso explícito y asignación efectiva a ese servicio.
- Tener un instrumento en el catálogo personal no concede permiso si el perfil no está asignado al servicio.
- Validar forma, tamaño y número máximo de elementos del setlist con límites definidos antes de implementar.
- No aceptar que estas RPC cambien tenant, sede, fecha, cupos o asignaciones.

### Chat por servicio

Separar permisos de:
- leer mensajes;
- publicar;
- editar mensaje propio;
- borrar mensaje propio;
- moderar o borrar mensajes ajenos.

Cada acción valida perfil exacto, membresía, tenant y acceso al servicio. Editar/borrar propio exige comprobar autoría del mensaje y perfil autor original; moderar exige administrador/líder autorizado en el alcance correcto. No basta con conocer `servicio_id` ni con pertenecer a la sede en otro perfil.

Conservar autoría histórica durante la migración. No resolver participantes por nombre.

## 4. Reglas de implementación PostgreSQL

- Preferir helpers internos en esquema no expuesto por PostgREST (por ejemplo `private`), solo después de comprobar que el esquema existe y que los grants/API settings son compatibles.
- Exponer únicamente wrappers RPC indispensables.
- Para cada función `SECURITY DEFINER`: propietario confiable, `SET search_path = ''`, referencias completamente cualificadas, ACL mínima, validación interna de `auth.uid()` y revisión de todas las rutas de error.
- Revocar EXECUTE a `PUBLIC` y `anon`; conceder a `authenticated` solo las RPC de usuario que correspondan. Las funciones de mantenimiento se reservan al rol operativo apropiado.
- No asumir que mover funciones a `private` es suficiente: comprobar propietario, privilegios del esquema, dependencias, llamadas desde policies y exposición real.
- No conceder acceso directo a tablas sensibles para evitar la RPC.
- No debilitar RLS ni triggers existentes para facilitar el frontend.
- Evitar cascadas que borren mensajes/historial al borrar un servicio o perfil; decidir retención y nulabilidad con FK tenant-aware.
- Toda FK entre tablas tenant debe impedir referencias cruzadas entre organizaciones.
- Las mutaciones de cupos/puestos deben tener bloqueo y constraints; tratar conflictos de constraint como errores de negocio claros sin filtrar SQL.

## 5. Compatibilidad y despliegue

1. Capturar baseline fiel y reproducible desde migraciones históricas más manifiesto estructural; no reconstruir a partir de suposiciones.
2. Aplicar borradores únicamente en Supabase local desechable.
3. Añadir esquema tenant, FKs y RLS cerrada por defecto.
4. Crear tabla de asignaciones y validar backfill manualmente; ambiguos van a revisión, nunca asignar por coincidencia aproximada.
5. Implementar helpers privados y wrappers RPC versionados.
6. Probar invitación, perfil múltiple, aislamiento, RLS, concurrencia y rollback.
7. Adaptar frontend en rama SaaS para enviar perfil explícito y limpiar cachés al cambiarlo.
8. Ejecutar regresión funcional de las funciones actuales de SoundTeam.
9. Preparar plan de corte, respaldo y rollback.
10. Solo con autorización explícita, planificar migración remota, despliegue y eventual merge. No está autorizado por este documento.

Las RPC legacy permanecen intactas hasta que todos sus consumidores estén migrados y exista una ventana de corte coordinada. No ejecutar migraciones parciales en producción.

## 6. Criterios de aceptación

- Un perfil miembro no hereda permisos del perfil líder de la misma cuenta.
- Un perfil de Alfa no lee ni modifica datos de Beta, aunque conozca IDs.
- Una cuenta con dos perfiles en la misma organización debe seleccionar exactamente uno.
- Una invitación vencida no se acepta y su estado se actualiza por proceso independiente.
- Dos aceptaciones simultáneas consumen una sola invitación.
- Un perfil vinculado no puede reasignarse a otra cuenta por una RPC administrativa.
- Dos postulaciones simultáneas a un puesto exclusivo: una sola prospera.
- Dos postulaciones simultáneas al último cupo de coros: solo una prospera.
- Un instrumentista no asignado al servicio no edita setlist ni orden.
- Un participante no edita ni borra mensajes ajenos.
- La suspensión de una membresía corta el acceso en la siguiente operación.
- Los servicios múltiples por día se admiten sin colisión indebida.
- Ninguna prueba necesita datos personales de producción, servicios de pago ni envío real de correos.

## 7. Fuera de alcance

No define precios ni activa planes; no implementa pasarela, suscripciones o cobros; no crea una administración pública de iglesias; no modifica producción; no autoriza despliegue, merge ni cambios remotos.
