# SQL drafts — SoundTeam SaaS

**No ejecutar directamente.**

Los archivos de esta carpeta son diseños de migración y pruebas pendientes. Se mantienen fuera de `supabase/migrations/` para que Supabase CLI no los trate como migraciones automáticas al ejecutar `supabase db reset`, `supabase migration up` u otros flujos basados en el directorio de migraciones.

Reglas:
- Ningún archivo aquí es una migración aprobada.
- No copiar a `supabase/migrations/` sin revisión y autorización.
- No ejecutar contra producción ni staging compartido.
- Primero debe existir un baseline local fiel y una base desechable.
- Los archivos con `ROLLBACK` son borradores de revisión; retirar el rollback solo en una copia de prueba controlada.
- Los borradores con `COMMIT` también son no ejecutables hasta autorización: no se deben aplicar por su nombre ni por estar versionados.
- Mantener los controles de RLS, Auth, Storage, contraseñas temporales y triggers.
- Ningún archivo incorpora pagos, cobros, suscripciones o pasarelas.

El directorio de migraciones queda reservado para cambios aprobados y ordenados. Las migraciones históricas existentes se conservan allí.
