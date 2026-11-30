# Auditoría integrada RLS, RPC, triggers y ACL — SaaS multiiglesia

Fecha: 2026-11-28
Rama: `saas-multiiglesia`
Estado: auditoría estática documental. No es una prueba ejecutada ni una autorización de migración.

## Alcance

Se consolidaron las revisiones existentes de RLS, autorización multiperfil, RPC, triggers, contratos v2, matriz de permisos y borradores SQL. Se revisaron las definiciones documentadas y los hallazgos ya observados en catálogos de producción mediante consultas de solo lectura. No se ejecutó SQL ni se leyeron filas personales o datos de negocio.

Documentos cotejados:
- `SAAS_RLS_POLICY_MATRIX.md`
- `SAAS_RLS_REVIEW.md`
- `SAAS_RPC_TRIGGER_REVIEW.md`
- `SAAS_RPC_MULTIPROFILE_REVIEW_3.md`
- `SAAS_AUTHORIZATION_PROFILE_REVIEW_2.md`
- `SAAS_DRAFTS_STATIC_REVIEW_2.md`
- `SAAS_PROFILE_PERMISSION_MATRIX.md`
- `SAAS_RPC_V2_FINAL_CONTRACT.md`

## Dictamen

**No existe todavía una ruta segura para habilitar multi-tenant ni para ejecutar los borradores.** La estructura conceptual es coherente, pero las políticas actuales y varios borradores todavía dependen de sede, agregan permisos entre perfiles o exponen lógica privilegiada sin una validación local completa.

Los borradores deben permanecer en `supabase/drafts/migrations/`, con `ROLLBACK;`. No retirar esa protección.

## Hallazgos integrados y corrección requerida

### Críticos — bloquean cualquier migración SaaS

1. **Autorización por sede sin tenant completo.** Las policies y helpers históricos pueden validar `sede_id` sin comprobar organización. Toda operación debe derivar organización del recurso y verificar la relación organización-sede-perfil en la misma transacción.
2. **Permisos agregados entre perfiles.** Los helpers que consultan cualquier membresía de `auth.uid()` no respetan el perfil seleccionado. Eliminar esos resolvers del camino de autorización. Cada RPC de negocio/administración debe recibir el ID del perfil actor y validar exactamente Auth + perfil + organización + recurso + estado.
3. **RPC legacy incompatibles con perfil explícito.** Postulación, retiro, chat, orden, setlist y visibilidad no deben reutilizarse como API SaaS. Crear wrappers versionados v2 y coordinar sus consumidores antes del corte.
4. **Invitaciones con elevación indirecta.** Crear y revocar invitaciones deben recibir `p_actor_integrante_id`; no basta con que cualquier perfil de la cuenta sea admin. La administración de plataforma no puede ser bypass ordinario de una organización.
5. **Asignaciones identificadas por nombres.** El nombre visible no es identidad estable. La participación, chat, retiro y permisos de edición deben basarse en IDs de perfil y asignaciones normalizadas por servicio.
6. **Permisos de setlist/orden demasiado amplios.** Tener un instrumento en el perfil no concede permiso. Debe existir asignación efectiva a ese servicio o rol administrativo autorizado.
7. **SECURITY DEFINER y ACL incompletos.** Inventariar por función propietario, ACL efectiva, grants a PUBLIC/anon/authenticated/service_role, esquema expuesto, dependencias RLS y llamadas anidadas. Lógica interna en esquema no expuesto cuando sea viable; wrappers públicos mínimos. `search_path = ''` y nombres cualificados son necesarios, pero no suficientes.
8. **Trigger de vinculación de perfil no probado.** La aceptación de invitación debe vincular únicamente el perfil objetivo y no permitir cambiar un vínculo existente. Probar con propietarios y roles reales en PostgreSQL local; no desactivar ni ampliar excepciones del trigger histórico.
9. **Índices globales multiperfil.** No retirar unicidad global de email/user_id hasta tener login, selector, RPC v2 y trigger probados. El cambio de índices es una fase posterior y coordinada.
10. **Baseline local no reproducible.** Sin reconstrucción fiel del esquema no se puede certificar sintaxis, tipos, constraints, owners, ACL ni comportamiento de los drafts.

### Altos — requieren diseño y pruebas antes de liberar

11. **RLS y RPC deben ser defensa en profundidad.** Mantener RLS activa; toda SECURITY DEFINER debe autorizar internamente porque sus consultas pueden eludir RLS según propietario/contexto.
12. **Mensajes deben heredar tenant del servicio.** Separar lectura, publicación, edición propia, borrado propio y moderación. Autoría y participación por IDs, no por nombre.
13. **Cupo y puestos exclusivos requieren concurrencia real.** Bloqueo de servicio `FOR UPDATE`, constraints únicas parciales y prueba de dos sesiones para el último cupo de coros.
14. **Cron y retención no son multi-tenant.** La función actual elimina históricos globalmente y usa cuatro sedes fijas. Rediseñar por organización/sede/configuración y aprobar retención; no borrar históricos automáticamente.
15. **Storage requiere matriz propia.** Mantener bucket de avatares privado y ruta limitada al usuario. Logos organizacionales deben tener política separada con tenant, permisos y límites.
16. **Integridad referencial tenant-aware.** FKs compuestas deben impedir referencias cruzadas; validar nulos, huérfanos, duplicados, índices únicos y versión PostgreSQL antes de aplicar.
17. **Backfill de asignaciones no automático ante ambigüedad.** Producir reporte de filas resolubles/no resolubles; nombres ambiguos quedan en revisión manual y JSON legacy se conserva intacto hasta verificar equivalencia.

## Secuencia técnica obligatoria

1. Capturar baseline completo y reproducible en entorno local desechable.
2. Auditar funciones/triggers reales con matriz de propietario, ACL, esquema, grants y dependencias.
3. Separar DDL genérico de tenant del bootstrap específico de la iglesia piloto.
4. Implementar primero listado de perfiles autenticados y selector; no guardar autoridad en localStorage/JWT.
5. Implementar helpers privados y RPC v2 con perfil actor explícito, sin agregación de permisos.
6. Corregir invitaciones y trigger de vinculación; eliminar bypass ordinario de admin plataforma.
7. Implementar asignaciones por ID y reglas de chat/setlist por servicio.
8. Aplicar RLS tenant-aware cerrada por defecto y políticas Storage revisadas.
9. Ejecutar pruebas positivas, negativas, de concurrencia, rollback y regresión funcional con tenants sintéticos Alfa/Beta y sede General en ambos.
10. Adaptar App.js solo después de que backend y contratos superen las pruebas locales.
11. Preparar plan de corte, respaldo y rollback. Cualquier operación remota requiere autorización explícita aparte.

## Matriz mínima de pruebas de autorización

| Caso | Resultado exigido |
|---|---|
| Perfil miembro y perfil líder bajo la misma cuenta | El miembro no hereda permisos del líder |
| Perfil líder en Norte y miembro en Sur | El perfil seleccionado solo opera en su sede |
| Usuario Alfa consulta ID conocido de Beta | Denegado en SELECT, RPC y mutación |
| Dos tenants con sede `general` | Sin colisión ni acceso cruzado |
| Invitación creada desde perfil miembro con otro perfil admin | Denegado |
| Admin de plataforma usa invitación ordinaria | Denegado; soporte separado y auditado si se aprueba |
| Instrumentista no asignado al servicio edita setlist/orden | Denegado |
| Participante modifica mensaje ajeno | Denegado |
| Contraseña temporal pendiente | Lecturas y escrituras protegidas denegadas |
| Dos postulaciones simultáneas al mismo puesto | Solo una prospera |
| Dos postulaciones al último cupo de coros | Solo una prospera |
| Aceptación simultánea de una invitación | Un solo consumo y un solo vínculo |
| Perfil suspendido o tenant inactivo | Acceso denegado inmediatamente |
| Avatar/logo de otro tenant | Acceso denegado |

## ACL / SECURITY DEFINER — checklist por función

Antes de aprobar una función, registrar:
- nombre, firma, esquema y propósito;
- `proowner` efectivo y si es superusuario/rol privilegiado;
- atributo SECURITY DEFINER/INVOKER y configuración `search_path`;
- ACL efectiva, incluyendo privilegios heredados y EXECUTE de PUBLIC;
- exposición PostgREST y necesidad real de ser RPC pública;
- dependencias en policies, triggers y otras funciones;
- uso de `auth.uid()`, validación de acceso temporal, perfil actor y tenant;
- tablas tocadas, columnas modificables y controles contra elevación;
- manejo de errores sin filtración de datos/SQL;
- prueba positiva y negativa reproducible.

No basta con mover una función a `private`: comprobar USAGE del esquema, permisos del propietario y llamadas desde RLS. No conceder EXECUTE a clientes para helpers internos.

## Decisiones que permanecen cerradas por defecto

- No desplegar ni fusionar.
- No ejecutar migraciones ni cambiar RLS, Auth, Storage, cron o datos remotos.
- No modificar App.js todavía.
- No activar pagos, trials que requieran tarjeta, servicios externos ni proyectos remotos nuevos.
- Mantener producción intacta y costo incremental en $0.

## Estado de validación

Esta auditoría consolida evidencia y requisitos, pero **no certifica que el SQL compile ni que la seguridad esté implementada**. La siguiente puerta es baseline local + auditoría ACL por función + pruebas reproducibles.