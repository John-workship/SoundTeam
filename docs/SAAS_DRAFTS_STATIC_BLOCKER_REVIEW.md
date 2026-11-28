# Revisión adicional de bloqueos de los borradores SaaS

Fecha: 2026-11-28  
Rama: `saas-multiiglesia`  
Tipo: inspección estática; sin ejecución SQL.

## Resultado de integridad del directorio de borradores

Se recuperaron los ocho archivos SQL de `supabase/drafts/migrations/`. Todos terminan en `ROLLBACK;` y ninguno termina en `COMMIT;`. Se mantienen fuera de `supabase/migrations/`. Esta comprobación confirma el cierre del archivo, no demuestra que la sintaxis sea válida ni que la lógica sea segura.

## Bloqueos que requieren corrección antes de probar localmente

### 1. Invitación vencida

En `20261128200000_organization_invitations_draft.sql`, la función de aceptación cambia el estado a `vencida` y después lanza una excepción. PostgreSQL revierte la transacción completa, por lo que el cambio de estado no queda guardado. Corregir el flujo para que la aceptación devuelva un error sin intentar persistir ese estado, y dejar la actualización de vencidas a un proceso de mantenimiento independiente.

### 2. Perfil seleccionado no suficientemente explícito

La función `soundteam_tenant_perfil_usuario(p_organizacion_id)` exige que exista una membresía en esa organización y rechaza si hay varios perfiles en ella. Esto es fail-closed, pero no satisface el contrato de perfil explícito cuando una persona tiene varios perfiles en la misma organización. La API de negocio debe recibir `p_integrante_id` seleccionado y validar la membresía exacta de ese perfil. No debe resolver el perfil por orden, nombre o `LIMIT 1`.

### 3. RPC de asignaciones aún usa nombres como identidad

El borrador de reemplazos conserva parte de la representación legacy `voces`/`instrumentos` y resuelve integrantes por nombre al retirar postulaciones. Esto no puede coexistir como fuente de verdad con `servicio_asignaciones`. Antes de activar asignaciones normalizadas, retirar la dependencia de nombres y hacer que todas las operaciones usen el ID del perfil y el rol normalizado. El JSON legacy se conserva solo durante una transición controlada.

### 4. Funciones SECURITY DEFINER expuestas en public

Los borradores restringen EXECUTE de helpers y RPC, pero siguen colocando funciones privilegiadas en `public`. Antes de habilitar en un proyecto local con API expuesta, revisar si cada helper interno puede vivir en un esquema no expuesto (por ejemplo `private`), y exponer únicamente RPC estrictamente necesarias. Confirmar propietario, ACL, `search_path`, referencias calificadas y validación de `auth.uid()` en cada ruta.

### 5. Compatibilidad de trigger y aceptación

El borrador de invitaciones modifica `integrantes.user_id`. El trigger histórico `soundteam_proteger_integrantes` protege ese campo y tiene excepciones según rol/propietario. No se debe desactivar ni debilitar. La aceptación necesita un mecanismo transaccional verificable que permita solo la vinculación del perfil invitado, con una sola cuenta propietaria y sin permitir que un administrador de organización cambie libremente el propietario.

### 6. Capacidad y concurrencia

Las operaciones de asignación deben bloquear la fila del servicio antes de validar cupos y escribir. La tabla normalizada y sus constraints deben ser la fuente de verdad. Las pruebas deben incluir dos postulaciones concurrentes al último cupo de coros y dos intentos concurrentes de ocupar el mismo instrumento.

## Criterio para seguir

No pasar a App.js hasta que:
- exista un baseline local reconstruible;
- cada función RPC use el perfil exacto seleccionado;
- invitaciones vencidas no intenten guardar cambios dentro de una transacción abortada;
- el trigger histórico tenga una ruta de aceptación estrecha y probada;
- asignaciones normalizadas reemplacen los nombres como identidad;
- ACL y esquema privado estén verificados;
- las pruebas negativas de dos tenants pasen.

## Estado de producción

No se ejecutó SQL, no se cambió Supabase remoto, no se modificó Auth/Storage/RLS, no se desplegó y no se tocó Vercel.
