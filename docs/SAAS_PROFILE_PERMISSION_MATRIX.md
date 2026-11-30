# Matriz de permisos por perfil — SoundTeam SaaS

Fecha: 2026-11-28
Estado: política propuesta para validar con pruebas locales. No implementada.

## Principio

Los permisos pertenecen al perfil seleccionado dentro de una organización y su alcance de sede/servicio. Una cuenta Auth puede tener varios perfiles, pero no se suman permisos entre ellos. La administración de plataforma es una autoridad separada, no un rol de iglesia.

## Matriz de capacidades

| Capacidad | Propietario/admin de organización | Líder de sede | Miembro | Admin plataforma |
|---|---:|---:|---:|---:|
| Ver recursos autorizados de su organización | Sí | Sí, alcance de sede | Sí, alcance asignado | No automáticamente |
| Crear/editar sedes | Sí | No | No | No automáticamente |
| Invitar/vincular perfiles de su organización | Sí | No | No | No; soporte separado |
| Cambiar roles/permisos de perfiles | Sí | No | No | No; soporte separado |
| Crear/editar servicios | Sí | Sí, su sede | No, salvo acción delegada explícita | No automáticamente |
| Ver chat de un servicio | Según participación/política | Según participación/política | Según participación | No automáticamente |
| Publicar chat | Según participación | Según participación | Según participación | No automáticamente |
| Editar/borrar mensaje propio | Sí, si autor original | Sí, si autor original | Sí, si autor original | No automáticamente |
| Moderar mensajes ajenos | Sí, dentro de organización | Sí, dentro de sede si se aprueba | No | No automáticamente |
| Administrar repertorio | Sí | Sí, dentro de sede | No | No automáticamente |
| Gestionar asignaciones musicales | Sí | Sí, dentro de sede | Solo postularse/retirarse a sí mismo según reglas | No automáticamente |
| Editar setlist/orden | Sí | Sí, dentro de sede | Voz principal asignada y permisos explícitos | No automáticamente |
| Cambiar contraseña propia | Sí | Sí | Sí | Sí, solo cuenta propia |

## Reglas de precedencia

1. La cuenta Auth prueba la sesión; no determina el rol musical.
2. El perfil explícito determina la membresía/rol de iglesia para la operación.
3. El recurso determina organización y sede; el perfil debe coincidir con ambas.
4. La asignación al servicio puede conceder permisos específicos limitados a ese servicio, nunca a toda la sede.
5. El estado suspendido del perfil/membresía/organización deniega acceso.
6. El bloqueo de contraseña temporal se aplica antes de cualquier función protegida.
7. Un permiso de plataforma no crea membresía ni sustituye al perfil de iglesia.
8. En caso de ambigüedad, denegar y registrar evento seguro sin exponer información privada.

## Decisiones que no deben inferirse

- Un líder no administra usuarios por ser líder.
- Tener rol musical de piano/guitarra/bajo/batería en el perfil no permite editar el setlist si no está asignado al servicio y no existe permiso explícito.
- Ser voz principal no da permisos fuera del servicio asignado.
- Un miembro que comparte cuenta Auth con un administrador no hereda sus permisos.
- Ser administrador de una iglesia no convierte al usuario en administrador de plataforma.
- Ser administrador de plataforma no permite consultar libremente datos privados de iglesias.

## Pendientes de producto

- Confirmar si moderación de chat se limita a líderes de sede o solo administradores.
- Definir si miembros pueden auto-retirarse de cualquier asignación o solo de sus postulaciones no confirmadas.
- Definir si músicos asignados pueden editar setlist o solo voz principal.
- Definir si propietario y admin tienen idénticos permisos operativos; mantenerlos separados en esquema aunque inicialmente compartan capacidades.
- Definir política de retención/auditoría para moderación y acciones de soporte.

Hasta cerrar estos puntos, el backend debe aplicar la opción más restrictiva y no inventar permisos por comodidad de interfaz.
