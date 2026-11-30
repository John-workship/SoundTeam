# Inventario técnico para migración SaaS

Fecha: 2026-11-28  
Rama: `saas-multiiglesia`  
Estado: análisis estático del repositorio y revisión estructural de solo lectura previamente documentada.

## 1. Fuentes revisadas

- `App.js` actual en la rama.
- `package.json` y `README.md`.
- SQL histórico `supabase/pendiente_aislamiento_y_claves_temporales.sql`, `pendiente_chat_por_servicio.sql`, `pendiente_perfil_usuario.sql`.
- Migraciones de hardening del 27 de noviembre.
- Borradores SaaS del 28 de noviembre.
- `docs/SAAS_PRODUCTION_SCHEMA_READONLY_REVIEW.md`.
- `docs/SAAS_RPC_TRIGGER_REVIEW.md`.
- `docs/SAAS_FRONTEND_AUDIT.md`.

Este documento no ejecuta consultas ni SQL. La revisión de producción citada en los documentos fuente fue de solo lectura.

## 2. Inventario de tablas de negocio

| Tabla/objeto | Uso actual conocido | Relación/aislamiento requerido |
|---|---|---|
| `integrantes` | Perfiles de músicos, roles, sede, correo, Auth user, avatar | Pertenece a organización y sede; el perfil es la unidad seleccionada explícitamente |
| `servicios` | Servicios/fechas, asignaciones, setlist, orden, observaciones | Pertenece a organización y sede; IDs deben validarse en RPC/RLS |
| `repertorio` | Canciones por sede | Pertenece a organización; sede puede ser alcance de catálogo |
| `mensajes` | Chat asociado a servicio | Hereda organización del servicio; no confiar en tenant enviado por cliente |
| `soundteam_claves_temporales` | Bloqueo de acceso por contraseña temporal | Relacionada con usuario Auth; debe conservar controles actuales |
| Storage `avatars` | Avatares de integrantes | Carpeta actual por UUID Auth; mantener privacidad/propiedad |

Objetos heredados o no confirmados como activos: `"Integrantes"`, `usuarios`, `teams`, `team_members`, `events`, `songs`, `setlists`, `assignments`. No borrar ni migrar sin verificar consumidores y dependencias.

## 3. Inventario de accesos desde App.js

Se localizaron las siguientes llamadas en la versión actual. La lista es un mapa de trabajo; cada una debe revisarse en contexto antes de cambiarla.

### RPC

| Línea aproximada | Llamada | Cambio requerido |
|---:|---|---|
| 248 | `soundteam_listar_integrantes_visibilidad` | Crear v2 tenant-aware y perfil explícito |
| 313 | `claim_soundteam_profile` | Retirar claim automático solo cuando exista flujo nuevo completo |
| 1230 | `soundteam_actualizar_perfil` | Recibir `p_integrante_id` y validar pertenencia |
| 1635 | `postularse_servicio` | v2 con perfil seleccionado y tenant derivado del servicio |
| 1657 | `retirar_postulacion_servicio` | v2; validar perfil, servicio y rol |
| 2792 | `soundteam_actualizar_servicio_asignado` | v2 tenant-aware |
| 2820 | `soundteam_actualizar_orden_bloques` | v2 tenant-aware |

### Lecturas/escrituras directas

| Líneas aproximadas | Tabla/servicio | Operaciones observadas | Cambio requerido |
|---:|---|---|---|
| 321 | `integrantes` | SELECT por `user_id` y `maybeSingle()` | Sustituir por lista de membresías/perfiles |
| 427, 455, 2803, 2816, 2901 | `servicios` | SELECT, UPDATE, INSERT, DELETE | Filtrar por organización y sede; RLS valida en servidor |
| 1017, 1372, 1403, 1494, 1533 | `repertorio` | SELECT, INSERT, UPDATE, DELETE | Añadir contexto de organización y RLS tenant-aware |
| 1074, 1426, 1443, 1461 | `mensajes` | SELECT, UPDATE, INSERT, DELETE | Acceso derivado de servicio y participantes |
| 3234, 3237, 3284 | `integrantes` | UPDATE, INSERT, DELETE | El backend debe validar organización, sede y rol; no confiar en filtros de UI |
| 341, 1226, 1253 | Storage `avatars` | URL firmada, upload | Mantener propiedad por UUID y revisar lectura firmada |

## 4. Consecuencias para el diseño

1. El cambio no es solo un selector visual. Hay al menos siete RPC y múltiples consultas directas que dependen de un perfil único o de `sede_id`.
2. Añadir filtros de `organizacion_id` en App.js no es una medida de seguridad suficiente. RLS y RPC deben impedir acceso cruzado incluso si se manipulan IDs desde el navegador.
3. El chat debe derivar el tenant del servicio y comprobar participación/rol en ese mismo servicio.
4. La consulta de integrantes debe devolver varios perfiles autorizados; no usar `maybeSingle()` para la identidad de negocio.
5. Los cambios de perfil deben limpiar datos en memoria y volver a cargar todos los recursos bajo el nuevo contexto.
6. Las operaciones de escritura de integrantes no pueden permitir que un líder cambie `user_id`, rol elevado o sede mediante payload manipulado.
7. Los avatares personales pueden conservar el UUID Auth como namespace; logos de organización requerirían bucket/ruta y políticas separadas.

## 5. Orden de implementación recomendado

### Bloque A — Base y modelo
- Obtener baseline estructural fiel.
- Crear modelo tenant y relaciones/constraints.
- Resolver índices globales de `email` y `user_id` mediante pruebas.
- Mantener `principal` como valor histórico, sin convertirlo a `general`.

### Bloque B — Identidad e invitaciones
- Retirar reclamación automática solo después de implementar listado de membresías.
- Invitación de perfil concreto con token hash, caducidad y un solo uso.
- Aceptación atómica con email Auth confirmado.
- Selección explícita de organización y perfil.

### Bloque C — Autorización
- Helpers privados tenant-aware.
- Policies RLS de todas las tablas y Storage.
- Trigger de integrantes y funciones SECURITY DEFINER.
- RPC v2 para operaciones que hoy asumen un solo perfil.
- Chat validado por servicio y organización.

### Bloque D — Frontend coordinado
- Estado de organización y perfil activo.
- Selector y estados sin membresías/una/múltiples/suspendidas.
- Migrar cada acceso de la tabla de este documento.
- Retirar llamadas antiguas después de verificar que no quedan clientes.

### Bloque E — Regresión y salida
- Pruebas negativas con IDs cruzados.
- Pruebas funcionales de servicios, repertorio, asignaciones, chat, proyección y Storage.
- Backup/restauración y plan de reversión.
- Revisión independiente de seguridad.
- Despliegue solo con aprobación explícita.

## 6. Riesgos críticos que no deben normalizarse

- **Claim masivo por email:** la función histórica puede vincular varias filas coincidentes.
- **Perfil arbitrario:** RPC histórica usa `LIMIT 1` para obtener un perfil.
- **Perfil global único:** índice actual impide una cuenta con varios perfiles.
- **Autorización por sede:** no separa dos iglesias que usen nombres de sede iguales.
- **Escrituras directas:** los filtros del frontend no reemplazan RLS.
- **SECURITY DEFINER:** cada función debe validar `auth.uid()`, perfil concreto y organización propietaria del recurso.
- **Cron:** el generador actual usa sedes fijas y limpia históricos; no migrar sin rediseño y política de retención.
- **Trigger de perfiles:** no debilitarlo para facilitar invitaciones.

## 7. Estado y límites

- Análisis estático de App.js completado para los callsites listados.
- No se modificó App.js.
- No se creó ni ejecutó baseline SQL.
- No se ejecutó Docker/Supabase CLI.
- No se cambió Supabase, Storage, Auth, RLS, datos ni Vercel.
- No hay planes, cobros, pagos ni pasarelas implementados.

## Aclaraciones confirmadas en el catálogo real

- `integrantes_email_key` es una constraint UNIQUE global; `integrantes_user_id_unique` es un índice UNIQUE parcial global.
- `mensajes_servicio_id_fkey` actualmente usa `ON DELETE CASCADE`; el diseño SaaS propone conservar mensajes históricos con `servicio_id=NULL` y mantener `organizacion_id`.
- El bucket `avatars` es privado, con límite 5 MiB y MIME JPEG/PNG/WebP. Las cuatro políticas de Storage limitan por UUID Auth y acceso habilitado.
- El archivo histórico `pendiente_perfil_usuario.sql` propone hacer público el bucket; no corresponde al estado actual y no debe reutilizarse.
- Cron activo `soundteam-generar-servicios`: `0 5 * * *`, ejecuta `soundteam_mantener_servicios_meses()`. Requiere rediseño tenant-aware y política de retención.
