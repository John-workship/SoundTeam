# Invitaciones v2: contrato de seguridad y límites

## Cambios aplicados al borrador

El draft `20261128200000_organization_invitations_draft.sql` fue sustituido por un flujo v2 con perfil actor explícito.

- Crear y revocar requieren `p_actor_integrante_id` y validan que ese perfil pertenece al usuario autenticado, a la organización solicitada y a una membresía activa owner/admin.
- El administrador de plataforma no obtiene bypass implícito en operaciones ordinarias de la organización.
- El creador y el perfil creador quedan registrados; la revocación también registra el perfil actor.
- Constraints obligan a que los metadatos de aceptación y revocación correspondan exactamente con el estado.
- La aceptación exige email confirmado coincidente, organización activa, token hexadecimal de 32 bytes, perfil aún no reclamado y locks transaccionales.
- Se verifica `ROW_COUNT = 1` al vincular el perfil y consumir la invitación.
- El rol de la nueva membresía es siempre `miembro`; el rol legado del perfil no puede elevar privilegios por invitación.
- La tabla interna queda sin privilegios directos para PUBLIC/anon/authenticated, con RLS y FORCE RLS.
- La expiración es una operación de mantenimiento service_role, no una RPC disponible al navegador.

## Bloqueo que permanece

La RPC de creación devuelve el token una sola vez al administrador autorizado. Aunque el token solo se almacena como SHA-256 y no se devuelve en listados, **la entrega segura del token aún no está resuelta**. Antes de producción debe reemplazarse ese retorno por un endpoint de entrega confiable (por ejemplo, Edge Function con secreto de proveedor y registro de entrega sin token en logs). No se habilitará la interfaz de invitaciones hasta que ese canal exista y tenga pruebas.

El SQL sigue terminando en `ROLLBACK`. No está compilado ni ejecutado en PostgreSQL. La fundación SaaS y las restricciones de integridad deben validarse primero en un baseline desechable. La suite debe probar invitaciones concurrentes, reuso, expiración, revocación, email incorrecto/no confirmado, perfil ya vinculado, organización suspendida, perfil actor equivocado y rollback atómico.

## CI

Se añadieron:
- `scripts/validate-saas-sql-syntax.py`: parser PostgreSQL para las sentencias SQL exteriores de todos los drafts.
- Un paso en `.github/workflows/saas-branch-validation.yml` que instala pglast y parsea todos los drafts.
- Nuevas comprobaciones estáticas en `scripts/check-saas-draft-isolation.sh` para actor explícito, auditoría, rol miembro, ACL y ausencia de bypass de plataforma.

El parser no compila cuerpos PL/pgSQL, no resuelve objetos ni sustituye pruebas de ejecución. Es una primera puerta de CI, no una certificación de migración.
