-- SoundTeam SaaS: tenant-aware daily service maintenance.
-- DRAFT ONLY. Preserves historical services by logical archive; never deletes rows.
-- The cron job is switched separately after the full SaaS cutover is validated.
begin;

create or replace function public.soundteam_mantener_servicios_meses_v2(p_hoy date)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_inicio date;
  v_fin date;
  v_fecha date;
  v_dia integer;
  v_titulo text;
  v_fecha_texto text;
  v_org record;
  v_sede record;
begin
  if p_hoy is null then
    raise exception 'La fecha base es obligatoria.';
  end if;

  -- Prevent overlapping executions from racing to create the same baseline services.
  perform pg_catalog.pg_advisory_xact_lock(731204, 20261130);

  v_inicio := pg_catalog.date_trunc('month', p_hoy)::date;
  v_fin := (v_inicio + interval '4 months - 1 day')::date;

  -- Retire expired services only inside active organizations. Keep all history and relations.
  update public.servicios s
     set archivado_at = pg_catalog.now()
   where s.archivado_at is null
     and s.organizacion_id in (
       select o.id from public.organizaciones o where o.estado = 'activa'
     )
     and s.fecha ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
     and s.fecha::date < v_inicio;

  for v_fecha in
    select gs::date
      from pg_catalog.generate_series(v_inicio::timestamp, v_fin::timestamp, interval '1 day') gs
  loop
    v_dia := extract(isodow from v_fecha)::integer;
    if v_dia in (2,4,6,7) then
      v_titulo := case v_dia
        when 2 then 'Culto Martes'
        when 4 then 'Culto Jueves'
        when 6 then 'Culto Sábado'
        when 7 then 'Culto Dominical'
      end;
      v_fecha_texto := pg_catalog.to_char(v_fecha,'YYYY-MM-DD');

      for v_org in
        select o.id
          from public.organizaciones o
         where o.estado = 'activa'
      loop
        for v_sede in
          select sd.clave, sd.nombre
            from public.sedes sd
           where sd.organizacion_id = v_org.id
             and sd.activa = true
        loop
          -- One generated baseline per active org/site/date; additional manually
          -- created services on that same date remain supported and untouched.
          if not exists (
            select 1
              from public.servicios s
             where s.organizacion_id = v_org.id
               and s.sede_id = v_sede.clave
               and s.fecha = v_fecha_texto
               and s.archivado_at is null
          ) then
            insert into public.servicios (
              organizacion_id, fecha, titulo, observaciones, setlist,
              voces, instrumentos, paleta_seleccionada, sede, sede_id
            ) values (
              v_org.id, v_fecha_texto, v_titulo, 'Sin observaciones', '[]'::jsonb,
              '{"principal":"Sin asignar","coros":"Sin asignar"}'::jsonb,
              '{"piano":"Sin asignar","guitarra":"Sin asignar","bajo":"Sin asignar","bateria":"Sin asignar"}'::jsonb,
              null, v_sede.nombre, v_sede.clave
            );
          end if;
        end loop;
      end loop;
    end if;
  end loop;
end;
$function$;

create or replace function public.soundteam_mantener_servicios_meses_v2()
returns void
language sql
security definer
set search_path = ''
as $function$
  select public.soundteam_mantener_servicios_meses_v2(
    (pg_catalog.now() at time zone 'America/Bogota')::date
  );
$function$;

revoke all on function public.soundteam_mantener_servicios_meses_v2(date)
  from public, anon, authenticated;
revoke all on function public.soundteam_mantener_servicios_meses_v2()
  from public, anon, authenticated;
grant execute on function public.soundteam_mantener_servicios_meses_v2()
  to service_role;

rollback;
