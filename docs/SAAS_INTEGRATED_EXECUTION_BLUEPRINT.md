# Plan maestro de ejecución integrada — SoundTeam SaaS

Fecha: 2026-11-28  
Rama: saas-multiiglesia  
Estado: blueprint técnico. No implementado ni ejecutado.

## 1. Alcance

Este documento agrupa en una sola ruta de trabajo los dominios que faltan para pasar del diseño SaaS a una implementación local verificable: baseline, grants/RLS, identidad multiperfil, invitaciones, asignaciones, servicios, repertorio, chat, Storage, cron, frontend, regresión y rollback.

No autoriza cambios en Supabase remoto, Auth, Storage, RLS, cron, Vercel ni producción. No activa pagos, servicios externos ni proyectos adicionales. El objetivo sigue siendo costo incremental $0.

## 2. Orden de dependencias

| Orden | Paquete | Dependencia de entrada | Resultado exigido |
|---|---|---|---|
| 0 | Congelar baseline | migraciones históricas + manifiesto remoto de solo lectura ya documentado | esquema local reproducible, objetos desconocidos identificados |
| 1 | Roles, grants y RLS | baseline | manifiestos exactos de policies, grants, owners y exposición |
| 2 | Modelo tenant | baseline limpio | organización/sede/membresía con integridad compuesta |
| 3 | Identidad multiperfil | modelo tenant | listado de perfiles Auth sin claim automático |
| 4 | Invitaciones | identidad + trigger probado | aceptación atómica, segura y de un solo uso |
| 5 | Asignaciones normalizadas | modelo tenant + perfil actor | puestos por ID, cupos concurrentes y backfill auditado |
| 6 | Servicios y repertorio | RLS/RPC aprobadas | múltiples servicios por día y catálogos aislados |
| 7 | Chat y Storage | perfiles + asignaciones + RLS | chat por servicio, autoría exacta, avatar privado |
| 8 | Cron y retención | tenant model + reglas de negocio | generación idempotente, sin borrar históricos |
| 9 | Frontend | todos los contratos anteriores probados | selector, contexto actor y callsites migrados |
| 10 | Regresión y liberación | backend/frontend compatibles | evidencia completa, rollback repetible y aprobación separada |

No se adelanta una fase saltando sus dependencias.

## 3. Baseline y manifiestos

El baseline debe reconstruirse en Supabase local a partir de migraciones históricas y los manifiestos estructurales disponibles. Si una función, trigger, policy, extensión o tabla no se puede reconstruir fielmente, se marca como bloqueo; no se inventa una definición.

Manifiestos obligatorios:
- objetos y columnas;
- constraints, índices y secuencias;
- RLS y políticas exactas, incluyendo USING y WITH CHECK;
- roles, membresías, owners y atributos BYPASSRLS;
- grants directos y por defecto;
- funciones, argumentos, retorno, owner, SECURITY DEFINER, search_path y ACL;
- triggers y dependencias;
- configuración de esquemas expuestos por PostgREST;
- buckets y policies Storage;
- cron/jobs y funciones ejecutadas.

No incluir filas personales, correos, tokens, hashes ni contenido de negocio.

## 4. RLS y privilegios

El inventario anterior confirmó 16 policies históricas, pero el manifiesto exacto policy-by-policy sigue pendiente. No generar DROP POLICY por nombres supuestos.

Reglas:
1. Policies permisivas se combinan con OR. Una policy SaaS nueva no neutraliza una policy legacy permisiva.
2. Sustituir todas las policies afectadas en un corte transaccional local.
3. Mantener RLS activa; no usar DISABLE ROW LEVEL SECURITY como atajo.
4. Tablas sensibles de tenant, invitaciones, asignaciones, claves temporales y auditoría no tendrán escritura directa de roles API.
5. Helpers internos deben vivir fuera del esquema expuesto, con ACL mínima; comprobar USAGE, EXECUTE, owner y dependencias.
6. Toda SECURITY DEFINER debe tener owner confiable, search_path seguro, referencias cualificadas y autorización completa dentro de la función.
7. No usar administrador de plataforma como bypass de autorización ordinaria.
8. Las lecturas directas solo permanecen si RLS expresa toda la regla y pasa pruebas negativas. Operaciones transaccionales usan RPC dedicadas.

## 5. Identidad y autorización

- auth.uid() identifica la cuenta.
- p_actor_integrante_id identifica el perfil concreto que actúa.
- El servidor valida que ese perfil pertenece a auth.uid(), está activo, pertenece al tenant derivado del recurso y tiene la capacidad requerida.
- No sumar permisos de otros perfiles de la misma cuenta.
- No confiar en localStorage, claims editables, rol enviado por el cliente, nombre, correo o sede enviada como autoridad.
- No usar LIMIT 1, maybeSingle() ni claim por coincidencia de email para resolver identidad.
- La RPC de listado de perfiles es de solo lectura y devuelve cero, uno o varios perfiles elegibles; nunca selecciona uno automáticamente.
- El trigger histórico de integrantes no se desactiva ni debilita.

## 6. Invitaciones

Crear/revocar exige perfil administrador explícito en la organización. Aceptar invitación es una ruta separada porque el destinatario todavía no tiene perfil vinculado.

Controles:
- token CSPRNG de al menos 32 bytes; almacenar solo SHA-256;
- destinatario normalizado y correo Auth confirmado;
- vencimiento propuesto 72 horas;
- FOR UPDATE y consumo transaccional;
- validar perfil destino, organización y ausencia de vínculo previo;
- UPDATE de vínculo debe afectar exactamente una fila;
- consumir token y vincular perfil en la misma transacción;
- conservar auditoría de Auth y actor cuando aplique;
- no exponer tokens, hashes ni existencia de invitaciones;
- mantenimiento de expiración separado, no invocable por anon/authenticated;
- no cambiar otros perfiles del mismo usuario;
- no entregar token por canales de correo externos hasta definir una opción gratuita, segura y autorizada.

## 7. Asignaciones, servicios y repertorio

Asignaciones:
- fuente de verdad normalizada por servicio_id + integrante_id + rol + organización;
- nombres solo para presentación;
- puestos exclusivos protegidos por constraint/índice;
- cupos de coros validados con lock transaccional;
- edición de setlist/orden requiere asignación efectiva al servicio o capacidad administrativa;
- backfill desde JSON legacy con informe de ambiguos; nunca resolver por coincidencia aproximada;
- no mantener sincronización bidireccional entre JSON y tabla nueva.

Servicios:
- permitir varios servicios legítimos por fecha y sede;
- idempotencia debe distinguir servicio lógico de otro servicio del mismo día;
- organización y sede se derivan y validan en servidor;
- cancelar/archivar antes que borrar;
- conservar históricos y claves temporales.

Repertorio:
- tenant derivado de la fila;
- canción identificada por ID, no título;
- catálogo compartido solo dentro de organización según regla aprobada;
- mismo título puede existir en organizaciones distintas;
- mutaciones autorizadas por perfil actor y alcance.

## 8. Chat, Realtime y Storage

Chat:
- audiencia determinada por servicio, no por pertenecer a toda la iglesia;
- permisos separados para leer, publicar, editar propio, borrar propio y moderar;
- autoría validada por perfil original y Auth;
- no usar nombres ni JSON legacy como identidad;
- mensajes huérfanos quedan inaccesibles hasta reconciliación;
- al cambiar perfil se cierran suscripciones y cachés del perfil anterior;
- filtro Realtime no sustituye autorización.

Storage:
- mantener avatars privado, 5 MiB, JPEG/PNG/WebP según configuración observada;
- propietario de avatar es UUID Auth, no perfil activo;
- no hacer público el bucket;
- URLs firmadas solo tras autorización;
- logos de organización quedan fuera de alcance hasta definir lectura, escritura, MIME, tamaño y retención;
- no crear buckets nuevos sin necesidad y confirmación de capacidad gratuita.

## 9. Cron y retención

La función actual soundteam_mantener_servicios_meses() trabaja con sedes fijas y elimina globalmente servicios anteriores al mes actual. No se reutiliza tal cual.

Rediseño requerido:
- recorrer organizaciones/sedes activas desde datos, no listas codificadas;
- idempotencia sin impedir dos servicios legítimos el mismo día;
- zona horaria por sede/organización;
- aislar fallos por tenant;
- no borrar históricos automáticamente;
- tareas separadas para generar servicios, expirar invitaciones y retención;
- ACL mínima; anon/authenticated no ejecutan mantenimiento;
- logs sin tokens, hashes, PIN ni datos personales innecesarios.

## 10. Frontend y transición

App.js permanece sin cambios hasta que backend local pase las pruebas P0/P1.

Cuando llegue el momento:
1. cargar lista de perfiles;
2. permitir selección explícita;
3. pasar actor_integrante_id a cada operación que actúe como perfil;
4. limpiar consultas, estado, chat, servicios y repertorio al cambiar de perfil;
5. migrar cada callsite del inventario;
6. retirar claim_soundteam_profile() del login solo después de que invitaciones y selector estén operativos;
7. desplegar frontend/backend coordinados, nunca incompatibles.

## 11. Pruebas maestras

Todos los casos están pendientes hasta ejecutarse localmente.

### Seguridad P0
- Alfa no lee/modifica Beta por SELECT, RPC, IDs conocidos, Storage o Realtime.
- Dos sedes General en organizaciones distintas permanecen aisladas.
- Perfil miembro no hereda permisos de perfil admin de la misma cuenta.
- Perfil suspendido, tenant suspendido o contraseña temporal pendiente quedan bloqueados.
- SELECT/INSERT/UPDATE/DELETE directos respetan grants y RLS.
- Helpers privados no son invocables por roles API.
- RPC con perfil actor falso se deniega.
- Invitación incorrecta, vencida, revocada, consumida o email no confirmado se deniega.
- Dos aceptaciones simultáneas producen un solo vínculo.
- Puesto exclusivo y último cupo de coros resisten concurrencia.
- Instrumentista sin asignación efectiva no edita setlist.
- Participante no edita ni borra mensajes ajenos.
- Avatar ajeno no es accesible.
- anon/authenticated no ejecutan cron.

### Integridad P1
- dos servicios el mismo día persisten;
- generación repetida no duplica servicios lógicos;
- fallo en Alfa no contamina Beta;
- servicios históricos se conservan;
- backfill no asigna registros ambiguos;
- rollback restaura exactamente el estado previo.

### Regresión P2
- login y cambio de contraseña temporal;
- servicios y asignaciones;
- repertorio, tonalidades, setlist y orden;
- chat por servicio;
- proyección externa;
- metronomo/click;
- PWA y menú móvil;
- tema claro/oscuro;
- avatares.

## 12. Evidencias de aceptación

Cada lote debe registrar commit, versiones, hash del baseline, manifiestos antes/después, resultados por ID de prueba, pruebas concurrentes, rollback y resumen de objetos modificados. Nunca incluir datos reales.

No marcar como aprobado un caso no ejecutado. Una auditoría estática o un SQL terminado en ROLLBACK no demuestra sintaxis ni funcionamiento.

## 13. Puertas de producción

Solo tras baseline fiel, P0/P1 aprobados, regresión, backup restaurable, rollback ensayado y revisión independiente se puede preparar una propuesta de cambio remoto. Producción requiere autorización explícita separada. No se despliega ni fusiona automáticamente.

## 14. Restricciones económicas y estado

- Costo incremental objetivo: $0.
- Sin proyectos remotos adicionales.
- Sin pagos, pasarelas, suscripciones ni trial con tarjeta.
- Sin servicios externos de pago.
- Si el plan gratuito limita capacidad, se limita el producto; no se activa cobro.
- Estado actual: diseño y borradores; no hay implementación SaaS ejecutada.
- Producción, Supabase remoto, Auth, Storage, RLS, cron, App.js y Vercel siguen sin cambios.
