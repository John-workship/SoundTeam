-- SoundTeam SaaS: team directory read RPC using the selected profile.
-- DRAFT ONLY. Depends on tenant foundation and selected-profile validation.
-- PIN and private auth credentials are never returned.
begin;

create or replace function public.soundteam_listar_integrantes_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint
)
returns table (
  id bigint,
  nombre text,
  email text,
  tiene_cuenta boolean,
  sede_id text,
  rol_acceso text,
  roles_musicales jsonb
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_sede text;
  v_rol text;
  v_puede_ver_datos_contacto boolean;
begin
  if not public.soundteam_validar_perfil_seleccionado(p_organizacion_id, p_actor_integrante_id) then
    raise exception 'El perfil seleccionado no está autorizado.';
  end if;

  select i.sede_id, om.rol
    into v_sede, v_rol
  from public.integrantes i
  join public.organizacion_miembros om
    on om.organizacion_id = i.organizacion_id
   and om.integrante_id = i.id
   and om.auth_user_id = (select auth.uid())
   and om.estado = 'activo'
  where i.organizacion_id = p_organizacion_id
    and i.id = p_actor_integrante_id;

  v_puede_ver_datos_contacto := v_rol in ('propietario','admin','admin_sede','lider');

  return query
  select i.id, i.nombre,
         case when v_puede_ver_datos_contacto then i.email else null end,
         case when v_puede_ver_datos_contacto then (i.user_id is not null) else null end,
         i.sede_id,
         case
           when om.rol = 'propietario' then 'propietario'
           when om.rol = 'admin' then 'admin'
           when om.rol = 'admin_sede' then 'admin_sede'
           when om.rol = 'lider' then 'lider'
           else 'miembro'
         end,
         coalesce(i.roles_musicales, '[]'::jsonb)
  from public.integrantes i
  left join public.organizacion_miembros om
    on om.organizacion_id = i.organizacion_id
   and om.integrante_id = i.id
   and om.estado = 'activo'
  where i.organizacion_id = p_organizacion_id
    and (om.id is not null or i.user_id is null)
    and (
      v_rol in ('propietario','admin')
      or i.sede_id = v_sede
    )
  order by i.nombre, i.id;
end;
$function$;

revoke all on function public.soundteam_listar_integrantes_v2(uuid,bigint) from public, anon;
grant execute on function public.soundteam_listar_integrantes_v2(uuid,bigint) to authenticated;

rollback;
