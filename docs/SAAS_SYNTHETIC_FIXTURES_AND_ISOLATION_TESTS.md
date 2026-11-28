# Fixtures sintéticos y pruebas de aislamiento SaaS

Fecha: 2026-11-28
Rama: `saas-multiiglesia`
Estado: plan y guion de pruebas. No ejecutado. Diseñado exclusivamente para Supabase local desechable.

## 1. Objetivo

Demostrar que el tenant y el perfil exacto son límites reales de autorización, no simples filtros de interfaz. Las pruebas deben ser repetibles y no depender de datos personales, UUIDs Auth reales ni producción.

## 2. Organizaciones sintéticas

| Organización | Slug ficticio | Sede | Uso |
|---|---|---|---|
| Iglesia Alfa | `alfa-demo` | General | Tenant A |
| Comunidad Beta | `beta-demo` | General | Tenant B |

Ambas organizaciones tienen una sede llamada General a propósito: permite detectar policies que filtran solo por nombre o ID de sede global en lugar de validar tenant + sede.

## 3. Identidades de prueba

Crear usuarios Auth ficticios en el Supabase local mediante el flujo local de Auth o fixtures soportados por el entorno. No inventar ni reutilizar UUIDs de usuarios reales.

- Cuenta A: perfil Admin Alfa.
- Cuenta B: dos perfiles dentro de Alfa: Líder Alfa y Miembro Alfa. Debe elegir uno explícitamente.
- Cuenta C: perfil Miembro Beta.
- Cuenta D: perfiles en Alfa y Beta para probar cambio entre organizaciones.
- Cuenta E: perfil suspendido en Alfa.
- Cuenta F: cuenta sin membresías.
- Cuenta G: invitado destinatario de una invitación de prueba.

Los correos deben usar dominios reservados para pruebas, por ejemplo `example.invalid`, sin enviar mensajes reales. Si Auth local exige confirmación, confirmar solo en el entorno local de pruebas.

## 4. Datos de negocio sintéticos

- Dos servicios de Alfa en la misma fecha y sede, con IDs distintos.
- Un servicio de Beta en la misma fecha y con sede General.
- Un servicio histórico por organización para verificar que no se borra por mantenimiento.
- Repertorio independiente por organización, incluyendo títulos repetidos intencionalmente.
- Mensajes separados por servicio, con autores de perfiles distintos.
- Asignaciones de voz principal, piano, guitarra, bajo, batería y coros; incluir un servicio con el último cupo de coros disponible.
- Una invitación pendiente, otra revocada, otra vencida y otra consumida.
- Un perfil de prueba con rol instrumental en su catálogo pero sin asignación al servicio.

Los IDs de filas de negocio se generan dentro del entorno local. Los fixtures no contienen nombres, correos, tokens ni UUIDs copiados de producción.

## 5. Matriz de pruebas

### A. Aislamiento tenant

1. Cuenta A puede listar recursos de Alfa según su rol.
2. Cuenta A no puede leer repertorio, servicios, mensajes ni asignaciones de Beta.
3. Cuenta C no puede leer ni modificar Alfa.
4. Manipular IDs de servicio, mensaje, integrante o repertorio de otro tenant no amplía acceso.
5. Tener el mismo nombre de sede en ambos tenants no permite acceso cruzado.
6. Un administrador de Alfa no se convierte en administrador de Beta.

### B. Perfil seleccionado

1. Cuenta B lista dos perfiles distintos de Alfa.
2. La RPC de listado no selecciona uno silenciosamente.
3. Como Líder Alfa puede ejecutar las acciones permitidas a ese perfil.
4. Al seleccionar Miembro Alfa, las mismas acciones privilegiadas son denegadas.
5. Cambiar de perfil no conserva permisos ni datos en caché del perfil anterior.
6. Cuenta D cambia entre Alfa y Beta; cada llamada valida el perfil exacto y el tenant del recurso.
7. Perfil suspendido y organización suspendida no pueden operar.
8. Cuenta sin membresía no obtiene perfil por coincidencia de correo.

### C. Invitaciones

1. Token aleatorio válido, correo Auth confirmado y perfil disponible: aceptación exitosa una sola vez.
2. Correo distinto: rechazo.
3. Correo no confirmado: rechazo.
4. Token incorrecto: rechazo sin filtrar si existe una invitación.
5. Invitación vencida, revocada o consumida: rechazo.
6. Dos aceptaciones concurrentes: una sola vinculación.
7. Perfil vinculado a otra cuenta: rechazo y sin cambio de propietario.
8. La aceptación no elimina otros perfiles de la misma cuenta.
9. La función de aceptación no intenta persistir `vencida` antes de lanzar una excepción.
10. El mantenimiento de expiración no es ejecutable por `anon` ni `authenticated`.

### D. Asignaciones y concurrencia

1. Perfil sin el rol musical solicitado no puede postularse.
2. Perfil de otra sede/tenant no puede postularse.
3. Dos perfiles intentan ocupar el mismo puesto exclusivo simultáneamente: solo uno gana.
4. Dos perfiles intentan ocupar el último cupo de coros simultáneamente: solo uno gana.
5. Un retry duplicado no crea filas duplicadas.
6. Retirar asignación exige actor autorizado y objetivo exacto por ID.
7. No se identifica ni retira una asignación por nombre.
8. Los datos JSON legacy no se alteran durante la fase de backfill de prueba.

### E. Setlist y chat

1. Voz principal asignada puede editar solo el setlist del servicio autorizado.
2. Instrumentista con asignación efectiva puede editar solo si la política de producto lo permite.
3. Instrumentista no asignado, aunque tenga el rol en su perfil, no edita.
4. Participante autorizado lee y publica en el chat del servicio.
5. Autor edita/elimina su mensaje según política.
6. Participante no edita ni elimina mensajes ajenos.
7. Moderación de mensajes ajenos requiere rol y alcance correctos.
8. IDs de mensajes de otro tenant se rechazan.

### F. Retención y servicios

1. Dos servicios en una misma fecha/sede pueden coexistir.
2. El mantenimiento no elimina servicios históricos.
3. Un servicio de Alfa no altera el calendario de Beta.
4. El borrado de un servicio no elimina mensajes históricos sin una política explícita y probada.

## 6. Aserciones de seguridad

Para cada prueba negativa, comprobar tanto:
- respuesta de la RPC (denegación sin filtrar datos);
- lectura/escritura directa mediante PostgREST bajo el rol Auth correspondiente (RLS/grants).

No aceptar como prueba suficiente que la interfaz oculte botones. Registrar SQLSTATE esperado de forma general, sin acoplar pruebas a mensajes internos sensibles.

## 7. Ejecución local prevista

1. Arrancar Supabase local solo cuando Docker y CLI estén disponibles.
2. Aplicar baseline reproducible y migraciones de desarrollo en el orden documentado.
3. Crear usuarios Auth ficticios en local.
4. Cargar fixtures sintéticos.
5. Ejecutar pgTAP si está disponible localmente; si no, usar assertions SQL transaccionales.
6. Ejecutar pruebas concurrentes desde dos sesiones independientes.
7. Exportar resultados y registrar versión/commit.
8. Destruir el entorno local al terminar si ya no se necesita.

No instalar dependencias, iniciar contenedores ni ejecutar nada en este momento. No usar proyecto remoto.

## 8. Condiciones de aprobación

El bloque no se considera aprobado hasta que todas las pruebas A-F pasen en un entorno local reconstruido desde cero, incluidas las pruebas concurrentes. Una revisión estática o que los archivos terminen en `ROLLBACK` no cuenta como prueba ejecutada.

No ejecutar contra producción ni staging. No usar cuentas ni datos reales. No habilitar pagos.
