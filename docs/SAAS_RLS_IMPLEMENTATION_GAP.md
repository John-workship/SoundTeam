# Brecha de implementación RLS — SoundTeam SaaS

Fecha: 2026-11-28
Rama: `saas-multiiglesia`
Estado: inventario estático del repositorio y documentación de producción observada. Sin ejecución SQL.

## Dictamen

La matriz RLS actual es una propuesta de permisos, no una implementación. Los ocho borradores SQL SaaS versionados no contienen un reemplazo completo de las policies de `integrantes`, `servicios`, `repertorio` y `mensajes`. El propio borrador de helpers tenant indica que no crea ni elimina policies.

Por tanto, **no se puede afirmar que el aislamiento RLS multiiglesia esté implementado**. Los helpers y contratos documentados no cambian por sí solos las 16 policies históricas observadas en producción.

## Estado por tabla

| Tabla | Estado conocido | Trabajo pendiente |
|---|---|---|
| integrantes | Policies históricas basadas en admin global/sede y reglas de perfil | Policies tenant-aware por organización + perfil actor explícito; conservar restricciones de rol y vínculo Auth |
| servicios | Policies históricas basadas en sede/gestión de sede | Derivar organización desde la fila y validar perfil/sede/rol exactos |
| repertorio | Policies históricas mediante helper de gestión de sede | Autorizar organización + perfil + sede, respetar capacidad de repertorio |
| mensajes | Policies históricas mediante acceso al servicio y reglas de autor/participante | Separar SELECT/INSERT/UPDATE/DELETE; autoría y moderación por IDs y servicio padre |
| Storage avatars | Bucket privado y policies actuales limitadas a carpeta del usuario | Mantener privado; probar lectura/escritura fuera de carpeta y no abrir el bucket |
| Logos organización | No se confirma implementación SaaS | Definir bucket/ruta/ACL tenant-aware solo cuando exista requisito y prueba |

## Riesgos que permanecen hasta reemplazar policies

1. Un usuario de otra organización podría alcanzar una fila por sede homónima si una policy/helper sigue comparando solo `sede_id`.
2. Un usuario con varios perfiles puede recibir permisos agregados si las policies llaman helpers que consultan todas sus membresías.
3. Una RPC SECURITY DEFINER puede eludir protecciones esperadas de RLS según propietario y contexto; debe validar internamente.
4. Ocultar botones en App.js no bloquea acceso directo a tablas/RPC.
5. Abrir policies nuevas sin cerrar las antiguas puede dejar rutas permisivas; el reemplazo debe hacerse en transacción y probarse con una sesión de dos tenants.
6. Cerrar policies sin validar todos los callsites puede romper funcionalidades actuales; se requiere regresión de SoundTeam.

## Requisitos para la futura migración RLS

- Una migración específica y versionada para las policies, no solo helpers.
- Mantener RLS activa en todas las tablas tenant.
- Separar permisos de lectura/escritura por operación.
- Derivar tenant desde fila o recurso padre; no confiar en IDs de organización del cliente.
- Validar el perfil actor explícito y su estado en cada operación que dependa de membresía.
- No conceder a admin plataforma acceso ordinario a todas las iglesias.
- Para mensajes, resolver organización desde servicio padre y verificar autor/participante.
- Para tablas internas de invitaciones/asignaciones, RLS cerrada por defecto y acceso mediante wrappers mínimos.
- Para Storage, mantener avatar privado y separar logos por tenant.
- Revisar ACL de funciones llamadas por policies, incluyendo SECURITY DEFINER, owner y grants.
- Preparar rollback que restaure policies previas si la suite falla.

## Pruebas obligatorias

- Alfa no lee ni modifica Beta por SELECT directo, filtros, IDs conocidos o RPC.
- Mismo valor `sede_id = 'general'` en Alfa y Beta no produce acceso cruzado.
- Perfil miembro no hereda permisos de perfil admin/líder.
- Perfil suspendido, organización suspendida o contraseña temporal pendiente deniegan acceso.
- Usuario no participante no lee chat; participante no modifica mensajes ajenos.
- Líder no administra usuarios/roles si esa capacidad no está expresamente aprobada.
- Storage no permite leer avatar ajeno ni objetos de otro tenant.
- Regresión de operaciones actuales dentro de un tenant.

## Límite de este hallazgo

El inventario del repositorio permite afirmar que no existe aún una migración RLS SaaS completa entre los ocho drafts identificados. No se ha ejecutado una comparación funcional contra el PostgreSQL local porque el baseline local aún no está disponible.

No ejecutar ni aplicar policies en producción. No retirar policies históricas hasta que el reemplazo esté probado localmente y exista autorización expresa.
