begin;

create or replace function public.soundteam_registrar_auditoria()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_org uuid;
  v_target_id bigint;
  v_sede text;
  v_actor uuid := (select auth.uid());
  v_actor_id bigint;
  v_actor_name text := 'Sistema';
  v_actor_role text;
  v_target_name text;
  v_action text;
  v_entity text;
  v_entity_id text;
  v_before jsonb;
  v_after jsonb;
begin
  if tg_table_name = 'integrantes' then
    v_entity := 'integrante';
    if tg_op = 'INSERT' then
      v_org := new.organizacion_id;
      v_target_id := new.id;
      v_sede := new.sede_id;
      v_target_name := new.nombre;
      v_action := 'crear_integrante';
      v_after := jsonb_build_object(
        'nombre',new.nombre,'email',new.email,'sede_id',new.sede_id,
        'rol_acceso',new.rol_acceso,'roles_musicales',coalesce(new.roles_musicales,'[]'::jsonb)
      );
    elsif tg_op = 'UPDATE' then
      if old.nombre is not distinct from new.nombre
        and old.email is not distinct from new.email
        and old.sede_id is not distinct from new.sede_id
        and old.rol_acceso is not distinct from new.rol_acceso
        and old.roles_musicales is not distinct from new.roles_musicales
        and old.user_id is not distinct from new.user_id then
        return new;
      end if;
      v_org := new.organizacion_id;
      v_target_id := new.id;
      v_sede := new.sede_id;
      v_target_name := new.nombre;
      v_action := case
        when old.user_id is distinct from new.user_id then 'vincular_cuenta_integrante'
        when old.sede_id is distinct from new.sede_id then 'trasladar_integrante_sede'
        when old.rol_acceso is distinct from new.rol_acceso then 'cambiar_rol_acceso_integrante'
        else 'editar_integrante'
      end;
      v_before := jsonb_build_object(
        'nombre',old.nombre,'email',old.email,'sede_id',old.sede_id,
        'rol_acceso',old.rol_acceso,'roles_musicales',coalesce(old.roles_musicales,'[]'::jsonb),
        'cuenta_vinculada',(old.user_id is not null)
      );
      v_after := jsonb_build_object(
        'nombre',new.nombre,'email',new.email,'sede_id',new.sede_id,
        'rol_acceso',new.rol_acceso,'roles_musicales',coalesce(new.roles_musicales,'[]'::jsonb),
        'cuenta_vinculada',(new.user_id is not null)
      );
    else
      v_org := old.organizacion_id;
      v_target_id := old.id;
      v_sede := old.sede_id;
      v_target_name := old.nombre;
      v_action := 'eliminar_integrante';
      v_before := jsonb_build_object(
        'nombre',old.nombre,'email',old.email,'sede_id',old.sede_id,
        'rol_acceso',old.rol_acceso,'roles_musicales',coalesce(old.roles_musicales,'[]'::jsonb)
      );
    end if;
    v_entity_id := v_target_id::text;

  elsif tg_table_name = 'organizacion_miembros' then
    v_entity := 'membresia';
    if tg_op = 'INSERT' then
      v_org := new.organizacion_id;
      v_target_id := new.integrante_id;
      v_action := 'crear_membresia';
      v_after := jsonb_build_object('rol',new.rol,'estado',new.estado);
    elsif tg_op = 'UPDATE' then
      if old.rol is not distinct from new.rol and old.estado is not distinct from new.estado then
        return new;
      end if;
      v_org := new.organizacion_id;
      v_target_id := new.integrante_id;
      v_action := case
        when old.estado is distinct from new.estado and new.estado='suspendido' then 'suspender_membresia'
        when old.estado is distinct from new.estado and new.estado='activo' then 'reactivar_membresia'
        when old.estado is distinct from new.estado and new.estado='retirado' then 'retirar_membresia'
        when old.rol is distinct from new.rol then 'cambiar_rol_membresia'
        else 'actualizar_membresia'
      end;
      v_before := jsonb_build_object('rol',old.rol,'estado',old.estado);
      v_after := jsonb_build_object('rol',new.rol,'estado',new.estado);
    else
      v_org := old.organizacion_id;
      v_target_id := old.integrante_id;
      v_action := 'eliminar_membresia';
      v_before := jsonb_build_object('rol',old.rol,'estado',old.estado);
    end if;
    v_entity_id := v_target_id::text;
    select i.sede_id,i.nombre into v_sede,v_target_name
    from public.integrantes i
    where i.organizacion_id=v_org and i.id=v_target_id;

  elsif tg_table_name = 'organizacion_invitaciones' then
    v_entity := 'invitacion';
    if tg_op = 'INSERT' then
      v_org := new.organizacion_id;
      v_target_id := new.integrante_id;
      v_action := 'crear_invitacion';
      v_after := jsonb_build_object('email',new.email_normalizado,'estado',new.estado,'expires_at',new.expires_at);
      v_actor := coalesce(v_actor,new.created_by);
    elsif tg_op = 'UPDATE' then
      if old.estado is not distinct from new.estado
        and old.email_normalizado is not distinct from new.email_normalizado
        and old.expires_at is not distinct from new.expires_at then
        return new;
      end if;
      v_org := new.organizacion_id;
      v_target_id := new.integrante_id;
      v_action := case
        when old.estado is distinct from new.estado and new.estado='revocada' then 'revocar_invitacion'
        when old.estado is distinct from new.estado and new.estado='aceptada' then 'aceptar_invitacion'
        when old.estado is distinct from new.estado and new.estado='vencida' then 'vencer_invitacion'
        else 'actualizar_invitacion'
      end;
      v_before := jsonb_build_object('email',old.email_normalizado,'estado',old.estado,'expires_at',old.expires_at);
      v_after := jsonb_build_object('email',new.email_normalizado,'estado',new.estado,'expires_at',new.expires_at);
      v_actor := coalesce(v_actor,new.revoked_by,new.redeemed_by,new.created_by);
    else
      v_org := old.organizacion_id;
      v_target_id := old.integrante_id;
      v_action := 'eliminar_invitacion';
      v_before := jsonb_build_object('email',old.email_normalizado,'estado',old.estado,'expires_at',old.expires_at);
      v_actor := coalesce(v_actor,old.created_by,old.revoked_by);
    end if;
    v_entity_id := case when tg_op='DELETE' then old.id::text else new.id::text end;
    select i.sede_id,i.nombre into v_sede,v_target_name
    from public.integrantes i
    where i.organizacion_id=v_org and i.id=v_target_id;
  else
    return null;
  end if;

  if v_actor is not null then
    select i.id,i.nombre,om.rol
      into v_actor_id,v_actor_name,v_actor_role
    from public.integrantes i
    join public.organizacion_miembros om
      on om.organizacion_id=i.organizacion_id
     and om.integrante_id=i.id
     and om.auth_user_id=v_actor
     and om.estado='activo'
    where i.organizacion_id=v_org
      and i.user_id=v_actor
    order by case om.rol when 'propietario' then 1 when 'admin' then 2 when 'admin_sede' then 3 else 4 end
    limit 1;
  end if;

  insert into public.soundteam_auditoria(
    organizacion_id,actor_auth_user_id,actor_integrante_id,actor_nombre,actor_rol,
    entidad,entidad_id,objetivo_integrante_id,objetivo_nombre,sede_id,accion,
    datos_antes,datos_despues
  ) values (
    v_org,v_actor,v_actor_id,coalesce(v_actor_name,'Sistema'),v_actor_role,
    v_entity,v_entity_id,v_target_id,v_target_name,v_sede,v_action,
    v_before,v_after
  );

  if tg_op='DELETE' then return old; end if;
  return new;
end;
$function$;

create or replace function public.soundteam_trasladar_integrante_sede_v2(
  p_organizacion_id uuid,
  p_actor_integrante_id bigint,
  p_objetivo_integrante_id bigint,
  p_nueva_sede_id text
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_rol_actor text;
  v_sede_actual text;
  v_rol_acceso_objetivo text;
  v_rol_membresia_objetivo text;
begin
  if not (select public.soundteam_acceso_habilitado()) then
    raise exception 'Debes cambiar tu contraseña temporal antes de continuar.';
  end if;

  if not public.soundteam_validar_perfil_seleccionado(p_organizacion_id,p_actor_integrante_id) then
    raise exception 'El perfil seleccionado no está autorizado.';
  end if;

  select om.rol into v_rol_actor
  from public.organizacion_miembros om
  where om.organizacion_id=p_organizacion_id
    and om.integrante_id=p_actor_integrante_id
    and om.auth_user_id=(select auth.uid())
    and om.estado='activo';

  if v_rol_actor is distinct from 'propietario' then
    raise exception 'Solo el propietario puede trasladar integrantes entre sedes.';
  end if;

  if p_objetivo_integrante_id is null or p_objetivo_integrante_id=p_actor_integrante_id then
    raise exception 'Selecciona un integrante distinto al perfil propietario.';
  end if;

  if p_nueva_sede_id is null or not exists (
    select 1 from public.sedes sd
    where sd.organizacion_id=p_organizacion_id
      and sd.clave=p_nueva_sede_id
      and sd.activa=true
  ) then
    raise exception 'La sede de destino no existe o está inactiva.';
  end if;

  select i.sede_id,i.rol_acceso,om.rol
    into v_sede_actual,v_rol_acceso_objetivo,v_rol_membresia_objetivo
  from public.integrantes i
  left join public.organizacion_miembros om
    on om.organizacion_id=i.organizacion_id
   and om.integrante_id=i.id
   and om.estado='activo'
  where i.organizacion_id=p_organizacion_id
    and i.id=p_objetivo_integrante_id
  for update of i;

  if not found then
    raise exception 'El integrante no existe en esta organización.';
  end if;

  if v_rol_acceso_objetivo='propietario' or v_rol_membresia_objetivo='propietario' then
    raise exception 'El perfil propietario no se puede trasladar.';
  end if;

  if v_sede_actual=p_nueva_sede_id then
    return true;
  end if;

  update public.integrantes
  set sede_id=p_nueva_sede_id
  where organizacion_id=p_organizacion_id
    and id=p_objetivo_integrante_id;

  return true;
end;
$function$;

revoke all on function public.soundteam_trasladar_integrante_sede_v2(uuid,bigint,bigint,text) from public, anon;
grant execute on function public.soundteam_trasladar_integrante_sede_v2(uuid,bigint,bigint,text) to authenticated;

commit;
