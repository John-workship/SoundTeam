-- Runtime assertions for the tenant authorization helper draft.
do $tests$
declare
  alpha uuid;
  beta uuid;
  profile_count integer;
  service_a bigint;
  service_b bigint;
  assignment_id bigint;
  failed_as_expected boolean;
  invitation_id uuid;
  invitation_token text;
  invited_membership_id uuid;
  chat_message_id bigint;
  new_member_id bigint;
  new_leader_member_id bigint;
  repertoire_id bigint;
  imported_count integer;
  avatar_path text;
  shared_member_id bigint;
begin
  select id into alpha from public.organizaciones where slug='ipuc-m3';
  select id into beta from public.organizaciones where slug='beta-test';

  -- One Auth user can have independent profiles in multiple organizations.
  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000004',true);
  shared_member_id := public.soundteam_guardar_integrante_v2(
    beta,1004,null,'Shared Alpha/Beta account','leader@alpha.test','[]'::jsonb
  );
  update public.integrantes set user_id='00000000-0000-4000-8000-000000000002'
  where id=shared_member_id;
  insert into public.organizacion_miembros(
    organizacion_id,auth_user_id,integrante_id,rol,estado
  ) values (
    beta,'00000000-0000-4000-8000-000000000002',shared_member_id,'miembro','activo'
  ) on conflict (organizacion_id,integrante_id) do update
    set auth_user_id=excluded.auth_user_id, rol=excluded.rol, estado='activo';

  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
  select count(*) into profile_count from public.soundteam_listar_mis_perfiles_v2();
  if profile_count <> 1 then raise exception 'FAIL: profile discovery did not return exactly one profile'; end if;
  if not public.soundteam_validar_perfil_seleccionado(alpha,1001) then raise exception 'FAIL: selected profile validation rejected owner'; end if;
  if not exists (
    select 1 from public.soundteam_autorizar_reinicio_clave_v2('00000000-0000-4000-8000-000000000001',alpha,1001,1003)
    where target_user_id='00000000-0000-4000-8000-000000000003'
      and target_email='member@alpha.test'
  ) then raise exception 'FAIL: organization owner could not authorize single-organization password reset'; end if;
  failed_as_expected := false;
  begin
    perform * from public.soundteam_autorizar_reinicio_clave_v2('00000000-0000-4000-8000-000000000001',alpha,1001,1002);
  exception when others then failed_as_expected := true;
  end;
  if not failed_as_expected then
    raise exception 'FAIL: tenant admin reset a shared Auth account used by another organization';
  end if;

  -- Personal display name and avatar metadata are bound to the selected profile.
  if not public.soundteam_actualizar_perfil_v2(alpha,1001,'Perfil personal Alpha',
      '00000000-0000-4000-8000-000000000001/' || alpha::text || '/1001/avatar-test.jpg') then
    raise exception 'FAIL: selected profile personal data update failed';
  end if;
  avatar_path := public.soundteam_obtener_avatar_perfil_v2(alpha,1001);
  if avatar_path is distinct from
      '00000000-0000-4000-8000-000000000001/' || alpha::text || '/1001/avatar-test.jpg' then
    raise exception 'FAIL: selected profile avatar path was not returned';
  end if;
  if (select nombre_perfil from public.integrantes where id=1001) <> 'Perfil personal Alpha' then
    raise exception 'FAIL: selected profile display name was not updated';
  end if;
  failed_as_expected := false;
  begin
    perform public.soundteam_actualizar_perfil_v2(alpha,1001,'Nombre inválido',
      '00000000-0000-4000-8000-000000000001/' || alpha::text || '/1002/not-this-profile.jpg');
  exception when others then failed_as_expected := true;
  end;
  if not failed_as_expected then
    raise exception 'FAIL: profile update accepted an avatar path belonging to another profile';
  end if;
  if not public.soundteam_v2_actor_autorizado_servicio(2001,1001,true) then raise exception 'FAIL: selected owner actor rejected'; end if;
  if not public.soundteam_v2_actor_gestiona_sede(alpha,'sur',1001) then raise exception 'FAIL: owner cannot manage another active site'; end if;
  if not public.soundteam_puede_ver_sede(alpha,'norte') then raise exception 'FAIL: admin cannot view own site'; end if;
  if not public.soundteam_puede_ver_sede(alpha,'sur') then raise exception 'FAIL: org admin cannot view another site'; end if;
  if not public.soundteam_puede_gestionar_sede(alpha,'sur') then raise exception 'FAIL: org admin cannot manage another site'; end if;

  -- The same date and site may have multiple distinct services.
  service_a := public.soundteam_crear_servicio_v2(alpha,1001,'norte','2026-12-01','Servicio adicional A',null,'[]'::jsonb,3,'lenta-rapida');
  service_b := public.soundteam_crear_servicio_v2(alpha,1001,'norte','2026-12-01','Servicio adicional B',null,'[]'::jsonb,3,'lenta-rapida');
  if service_a = service_b then raise exception 'FAIL: service IDs were not unique'; end if;
  if (select count(*) from public.servicios where organizacion_id=alpha and sede_id='norte' and fecha='2026-12-01') <> 2 then
    raise exception 'FAIL: multiple services per day/site were not preserved';
  end if;

  -- Self-postulation must use a profile assigned to the service site.
  -- The confirmed organization owner is in General; service 2001 belongs to Norte.
  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000003',true);
  assignment_id := public.soundteam_postularse_servicio_v2(2001,1003,'piano');
  if assignment_id is null then raise exception 'FAIL: self-postulation did not return assignment ID'; end if;
  if (select count(*) from public.soundteam_listar_asignaciones_servicio_v2(2001,1003)) <> 1 then
    raise exception 'FAIL: assigned musician cannot list service assignments';
  end if;
  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
  if not public.soundteam_actualizar_setlist_servicio_v2(2001,1001,'Prueba CI','[{"titulo":"Canción de prueba"}]'::jsonb) then
    raise exception 'FAIL: manager could not update service setlist';
  end if;

  -- Tenant-scoped read RPCs honor the explicitly selected actor profile.
  if (select count(*) from public.soundteam_listar_servicios_v2(alpha,1001)) <> 4 then
    raise exception 'FAIL: owner cannot list services in own organization';
  end if;
  if (select count(*) from public.soundteam_listar_repertorio_v2(alpha,1001)) < 1 then
    raise exception 'FAIL: owner cannot list repertoire in own site';
  end if;
  if (select count(*) from public.soundteam_listar_repertorio_v2(alpha,1001) where sede_id='sur') <> 1 then
    raise exception 'FAIL: organization admin cannot browse repertoire in another site';
  end if;
  if (select count(*) from public.soundteam_listar_servicios_v2(alpha,1001)
      where sede_id='sur') <> 1 then
    raise exception 'FAIL: owner cannot see service in another site of own organization';
  end if;

  -- Team directory is tenant/site scoped; contact details are manager-only.
  if (select count(*) from public.soundteam_listar_integrantes_v2(alpha,1001)) <> 5 then
    raise exception 'FAIL: Alpha admin cannot list the complete organization team';
  end if;
  if exists (
    select 1 from public.soundteam_listar_integrantes_v2(alpha,1001)
    where email is null and id in (1001,1002,1003)
  ) then
    raise exception 'FAIL: manager cannot see team contact details';
  end if;

  -- Repertoire mutations are tenant/sede-scoped and use the selected actor.
  repertoire_id := public.soundteam_guardar_cancion_v2(
    alpha,1001,null,'Nueva canción SaaS','Artista de prueba','G','96',
    array['Prueba','SaaS'],'','lenta','4/4'
  );
  if not exists (select 1 from public.repertorio where id=repertoire_id
      and organizacion_id=alpha and sede_id='general') then
    raise exception 'FAIL: repertoire insert did not derive tenant and site from actor';
  end if;
  if public.soundteam_guardar_cancion_v2(
    alpha,1001,repertoire_id,'Nueva canción SaaS editada','Artista editado','A','100',
    array['Editada'],'Letra de prueba','rapida','4/4'
  ) <> repertoire_id then
    raise exception 'FAIL: repertoire manager could not update own-site song';
  end if;
  imported_count := public.soundteam_importar_repertorio_v2(alpha,1001,
    '[{"titulo":"Importada Única","artista":"Prueba","tono":"C","bpm":"90","etiquetas":["Importada"],"tipo_set":"lenta","compas":"4/4"},{"titulo":"  Importada   Única ","artista":"Duplicado","tono":"D","bpm":"91"}]'::jsonb
  );
  if imported_count <> 1 then
    raise exception 'FAIL: repertoire import did not deduplicate titles atomically';
  end if;
  if not public.soundteam_eliminar_cancion_v2(alpha,1001,repertoire_id) then
    raise exception 'FAIL: repertoire manager could not delete own-site song';
  end if;
  failed_as_expected := false;
  begin
    perform public.soundteam_guardar_cancion_v2(
      alpha,1003,null,'Unauthorized Song','','C','90','{}'::text[],'','lenta','4/4'
    );
  exception when others then failed_as_expected := true;
  end;
  if not failed_as_expected then
    raise exception 'FAIL: unassigned member inserted repertoire';
  end if;

  -- Team management creates unlinked member profiles and never accepts client Auth/role IDs.
  new_member_id := public.soundteam_guardar_integrante_v2(
    alpha,1001,null,'Nuevo integrante SaaS','nuevo.integrante@alpha.test','["piano"]'::jsonb
  );
  if not exists (
    select 1 from public.integrantes i
    where i.id=new_member_id and i.organizacion_id=alpha
      and i.sede_id='general' and i.rol_acceso='miembro'
      and i.user_id is null and i.pin is null
      and i.email='nuevo.integrante@alpha.test'
  ) then
    raise exception 'FAIL: team creation trusted client identity/role or failed to derive site';
  end if;
  if public.soundteam_guardar_integrante_v2(
    alpha,1001,new_member_id,'Integrante actualizado','nuevo.actualizado@alpha.test','["guitarra"]'::jsonb
  ) <> new_member_id then
    raise exception 'FAIL: organization admin could not update unlinked team profile';
  end if;
  failed_as_expected := false;
  begin
    perform public.soundteam_guardar_integrante_v2(
      alpha,1001,new_member_id,'Intento de privilegio','nuevo.actualizado@alpha.test','["piano","piano"]'::jsonb
    );
  exception when others then failed_as_expected := true;
  end;
  if not failed_as_expected then
    raise exception 'FAIL: team mutation accepted invalid musical role payload';
  end if;

  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',true);
  if not exists (
    select 1 from public.soundteam_autorizar_reinicio_clave_v2('00000000-0000-4000-8000-000000000002',alpha,1002,1003)
    where target_user_id='00000000-0000-4000-8000-000000000003'
      and target_email='member@alpha.test'
  ) then raise exception 'FAIL: site leader could not authorize same-site member password reset'; end if;
  failed_as_expected := false;
  begin
    perform * from public.soundteam_autorizar_reinicio_clave_v2('00000000-0000-4000-8000-000000000002',alpha,1002,1001);
  exception when others then failed_as_expected := true;
  end;
  if not failed_as_expected then raise exception 'FAIL: leader reset authorization accepted organization owner'; end if;
  new_leader_member_id := public.soundteam_guardar_integrante_v2(
    alpha,1002,null,'Nuevo miembro por líder','nuevo.por.lider@alpha.test','["coros"]'::jsonb
  );
  if not exists (select 1 from public.integrantes
      where id=new_leader_member_id and sede_id='norte' and rol_acceso='miembro' and user_id is null) then
    raise exception 'FAIL: leader created profile outside safe member-only scope';
  end if;
  if public.soundteam_guardar_integrante_v2(
    alpha,1002,new_leader_member_id,'Miembro actualizado por líder','nuevo.lider@alpha.test','["bajo"]'::jsonb
  ) <> new_leader_member_id then
    raise exception 'FAIL: leader could not update a member in own site';
  end if;
  failed_as_expected := false;
  begin
    perform public.soundteam_guardar_integrante_v2(
      alpha,1002,1001,'Owner takeover','owner@alpha.test','[]'::jsonb
    );
  exception when others then failed_as_expected := true;
  end;
  if not failed_as_expected then
    raise exception 'FAIL: leader modified organization owner profile';
  end if;

  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000003',true);
  failed_as_expected := false;
  begin
    perform public.soundteam_guardar_integrante_v2(
      alpha,1003,1002,'Unauthorized edit','leader@alpha.test','[]'::jsonb
    );
  exception when others then failed_as_expected := true;
  end;
  if not failed_as_expected then
    raise exception 'FAIL: ordinary member managed team profiles';
  end if;

  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);

  -- Chat read/write derives actor identity, tenant, site and author server-side.
  if (select count(*) from public.soundteam_listar_mensajes_servicio_v2(alpha,2001,1001)) <> 1 then
    raise exception 'FAIL: Alpha manager cannot read own service chat';
  end if;
  if (select count(*) from public.soundteam_listar_mensajes_servicio_v2(alpha,2001,1001)
      where es_mio) <> 0 then
    raise exception 'FAIL: chat read incorrectly marks another user message as mine';
  end if;
  failed_as_expected := false;
  begin
    perform * from public.soundteam_listar_mensajes_servicio_v2(alpha,2002,1001);
  exception when others then failed_as_expected := true;
  end;
  if not failed_as_expected then raise exception 'FAIL: chat read crossed tenant boundary'; end if;

  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000003',true);
  assignment_id := public.soundteam_enviar_mensaje_servicio_v2(alpha,2001,1003,'Mensaje desde RPC');
  if not exists (
    select 1 from public.mensajes m
    where m.id=assignment_id and m.autor='Member Alpha'
      and m.user_id='00000000-0000-4000-8000-000000000003'
      and m.organizacion_id=alpha and m.servicio_id=2001
  ) then raise exception 'FAIL: chat send trusted client identity instead of server actor'; end if;
  if not public.soundteam_editar_mensaje_servicio_v2(alpha,2001,1003,assignment_id,'Mensaje corregido') then
    raise exception 'FAIL: author cannot edit own chat message';
  end if;
  select id into chat_message_id from public.mensajes
  where organizacion_id=alpha and servicio_id=2001 and id<>assignment_id
  order by id limit 1;
  failed_as_expected := false;
  begin
    perform public.soundteam_editar_mensaje_servicio_v2(alpha,2001,1003,chat_message_id,'No autorizado');
  exception when others then failed_as_expected := true;
  end;
  if not failed_as_expected then raise exception 'FAIL: member edited another user message'; end if;

  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',true);
  if public.soundteam_limpiar_chat_servicio_v2(alpha,2001,1002) < 1 then
    raise exception 'FAIL: leader cannot moderate own-site chat';
  end if;
  if exists (select 1 from public.mensajes where organizacion_id=alpha and servicio_id=2001) then
    raise exception 'FAIL: chat moderation did not clear service messages';
  end if;
  if not exists (
    select 1 from public.soundteam_chat_moderacion_audit
    where organizacion_id=alpha and servicio_id=2001 and actor_integrante_id=1002
      and accion='limpiar_historial'
  ) then raise exception 'FAIL: chat moderation audit missing'; end if;

  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);

  -- Invitation is bound to the exact profile email and selected owner actor.
  select invitacion_id, token into invitation_id, invitation_token
  from public.soundteam_crear_invitacion_v2(alpha,1001,1005,'invite@alpha.test');
  if length(invitation_token) <> 64 then raise exception 'FAIL: invitation token is not 32-byte hex'; end if;
  if not exists (
    select 1 from public.organizacion_invitaciones oi
    where oi.id=invitation_id
      and oi.created_by_integrante_id=1001
      and oi.token_hash <> invitation_token
      and length(oi.token_hash)=64
      and oi.estado='pendiente'
  ) then raise exception 'FAIL: invitation digest/audit was not stored correctly'; end if;

  failed_as_expected := false;
  begin
    perform * from public.soundteam_crear_invitacion_v2(alpha,1001,1005,'wrong@alpha.test');
  exception when others then
    failed_as_expected := true;
  end;
  if not failed_as_expected then raise exception 'FAIL: invitation accepted an email different from the profile email'; end if;

  failed_as_expected := false;
  begin
    perform * from public.soundteam_crear_invitacion_v2(alpha,1001,1006,'privileged@alpha.test');
  exception when others then
    failed_as_expected := true;
  end;
  if not failed_as_expected then raise exception 'FAIL: invitation flow accepted a privileged legacy profile'; end if;

  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000005',true);
  invited_membership_id := public.soundteam_aceptar_invitacion_v2(invitation_token);
  if invited_membership_id is null then raise exception 'FAIL: invitation acceptance did not create membership'; end if;
  if not exists (
    select 1 from public.organizacion_miembros om
    where om.id=invited_membership_id and om.organizacion_id=alpha
      and om.integrante_id=1005 and om.auth_user_id='00000000-0000-4000-8000-000000000005'
      and om.rol='miembro' and om.estado='activo'
  ) then raise exception 'FAIL: invitation did not create a member-only membership'; end if;
  if not exists (
    select 1 from public.organizacion_invitaciones oi
    where oi.id=invitation_id and oi.estado='aceptada'
      and oi.redeemed_by='00000000-0000-4000-8000-000000000005'
  ) then raise exception 'FAIL: invitation redemption audit is missing'; end if;

  -- Explicit site administrator membership: same-site authority, never organization-wide.
  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
  if not public.soundteam_asignar_rol_membresia_v2(alpha,1001,1005,'admin_sede') then
    raise exception 'FAIL: organization owner could not assign site administrator role';
  end if;
  if (select rol from public.organizacion_miembros where organizacion_id=alpha and integrante_id=1005) <> 'admin_sede' then
    raise exception 'FAIL: site administrator role was not persisted';
  end if;

  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000005',true);
  if not public.soundteam_v2_actor_autorizado_servicio(2001,1005,true) then
    raise exception 'FAIL: site administrator cannot manage own-site service';
  end if;
  if public.soundteam_v2_actor_gestiona_sede(alpha,'sur',1005) then
    raise exception 'FAIL: site administrator managed another site';
  end if;
  if public.soundteam_puede_ver_sede(alpha,'sur') or public.soundteam_puede_gestionar_sede(alpha,'sur') then
    raise exception 'FAIL: site administrator crossed site visibility boundary';
  end if;
  if (select count(*) from public.soundteam_listar_servicios_v2(alpha,1005)) <> 3 then
    raise exception 'FAIL: site administrator did not see exactly its own site services';
  end if;
  if (select count(*) from public.soundteam_listar_repertorio_v2(alpha,1005)) <> 1 then
    raise exception 'FAIL: site administrator did not see only its own site repertoire';
  end if;
  if not exists (
    select 1 from public.soundteam_listar_integrantes_v2(alpha,1005)
    where id=1005 and rol_acceso='admin_sede' and email='invite@alpha.test'
  ) then
    raise exception 'FAIL: site administrator role/contact visibility was not returned correctly';
  end if;
  if not exists (
    select 1 from public.soundteam_crear_invitacion_v2(
      alpha,1005,new_leader_member_id,'nuevo.lider@alpha.test'
    )
  ) then
    raise exception 'FAIL: site administrator could not invite a member in own site';
  end if;
  failed_as_expected := false;
  begin
    perform public.soundteam_asignar_rol_membresia_v2(alpha,1005,1003,'admin_sede');
  exception when others then failed_as_expected := true;
  end;
  if not failed_as_expected then
    raise exception 'FAIL: site administrator could grant elevated membership roles';
  end if;

  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
  if not public.soundteam_asignar_rol_membresia_v2(alpha,1001,1005,'miembro') then
    raise exception 'FAIL: organization owner could not revoke site administrator role';
  end if;
  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000005',true);

  failed_as_expected := false;
  begin
    perform public.soundteam_aceptar_invitacion_v2(invitation_token);
  exception when others then
    failed_as_expected := true;
  end;
  if not failed_as_expected then raise exception 'FAIL: invitation token was accepted more than once'; end if;

  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',true);
  if (select count(*) from public.soundteam_listar_servicios_v2(alpha,1002)) <> 3 then
    raise exception 'FAIL: leader cannot list services in own site';
  end if;
  if (select count(*) from public.soundteam_listar_repertorio_v2(alpha,1002)) <> 1 then
    raise exception 'FAIL: leader cannot list repertoire in own site';
  end if;
  failed_as_expected := false;
  begin
    perform * from public.soundteam_listar_servicios_v2(alpha,1001);
  exception when others then
    failed_as_expected := true;
  end;
  if not failed_as_expected then
    raise exception 'FAIL: leader was able to read using another profile as actor';
  end if;

  if not public.soundteam_puede_ver_sede(alpha,'norte') then raise exception 'FAIL: leader cannot view own site'; end if;
  if public.soundteam_puede_ver_sede(alpha,'sur') then raise exception 'FAIL: leader crossed site boundary'; end if;
  if not public.soundteam_puede_gestionar_sede(alpha,'norte') then raise exception 'FAIL: leader cannot manage own site'; end if;
  if public.soundteam_puede_gestionar_sede(alpha,'sur') then raise exception 'FAIL: leader managed another site'; end if;
  if not public.soundteam_v2_actor_autorizado_servicio(2001,1002,true) then raise exception 'FAIL: leader cannot manage assigned site'; end if;
  if public.soundteam_v2_actor_gestiona_sede(alpha,'sur',1002) then raise exception 'FAIL: leader managed another site through service RPC'; end if;
  if not public.soundteam_actualizar_orden_bloques_servicio_v2(2001,1002,'rapida-lenta') then raise exception 'FAIL: leader could not update assigned service order'; end if;

  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000003',true);
  if (select count(*) from public.soundteam_listar_servicios_v2(alpha,1003)) <> 3 then
    raise exception 'FAIL: member can read services outside own site or cannot read own site';
  end if;
  if (select count(*) from public.soundteam_listar_repertorio_v2(alpha,1003)) <> 1 then
    raise exception 'FAIL: member cannot read own-site repertoire';
  end if;
  if exists (
    select 1 from public.soundteam_listar_integrantes_v2(alpha,1003)
    where email is not null or tiene_cuenta is not null
  ) then
    raise exception 'FAIL: member received other profiles contact or Auth identifiers';
  end if;
  if not public.soundteam_puede_ver_sede(alpha,'norte') then raise exception 'FAIL: member cannot view own site'; end if;
  if public.soundteam_puede_gestionar_sede(alpha,'norte') then raise exception 'FAIL: member can manage site'; end if;
  if public.soundteam_v2_actor_autorizado_servicio(2001,1003,true) then raise exception 'FAIL: member used management actor';
  end if;
  failed_as_expected := false;
  begin
    perform public.soundteam_actualizar_setlist_servicio_v2(service_a,1003,'No autorizado','[]'::jsonb);
  exception when others then
    failed_as_expected := true;
  end;
  if not failed_as_expected then raise exception 'FAIL: unassigned member edited service setlist'; end if;

  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000004',true);
  if not public.soundteam_puede_ver_sede(beta,'beta-central') then raise exception 'FAIL: Beta admin cannot view Beta'; end if;
  if public.soundteam_puede_ver_sede(alpha,'norte') then raise exception 'FAIL: Beta admin crossed organization boundary'; end if;
  if public.soundteam_es_admin_plataforma() then raise exception 'FAIL: ordinary Beta admin treated as platform admin'; end if;
  if (select count(*) from public.soundteam_listar_servicios_v2(beta,1004)) <> 1 then
    raise exception 'FAIL: Beta admin did not see exactly its own service';
  end if;
  if exists (select 1 from public.soundteam_listar_servicios_v2(beta,1004) where id <> 2002) then
    raise exception 'FAIL: Beta read RPC returned a service outside Beta tenant';
  end if;

  -- Logical suspension revokes only the selected organization membership and is audited.
  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
  if not public.soundteam_suspender_integrante_v2(alpha,1001,1003) then
    raise exception 'FAIL: organization owner could not suspend a member';
  end if;
  if not exists (
    select 1 from public.organizacion_miembros
    where organizacion_id=alpha and integrante_id=1003 and estado='suspendido'
  ) then
    raise exception 'FAIL: member suspension did not update membership state';
  end if;
  if not exists (
    select 1 from public.soundteam_membresia_audit
    where organizacion_id=alpha and integrante_id=1003
      and actor_integrante_id=1001 and accion='suspender_membresia'
  ) then
    raise exception 'FAIL: member suspension was not audited';
  end if;
  if exists (
    select 1 from public.soundteam_listar_integrantes_v2(alpha,1001) where id=1003
  ) then
    raise exception 'FAIL: suspended member remained in active team directory';
  end if;
  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000003',true);
  if (select count(*) from public.soundteam_listar_mis_perfiles_v2()) <> 0 then
    raise exception 'FAIL: suspended member retained organization profile discovery';
  end if;
  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000004',true);
  if (select count(*) from public.soundteam_listar_repertorio_v2(beta,1004)) <> 1 then
    raise exception 'FAIL: Beta admin did not see exactly its own repertoire';
  end if;
  if (select count(*) from public.soundteam_listar_mensajes_servicio_v2(beta,2002,1004)) <> 1 then
    raise exception 'FAIL: Beta admin cannot read Beta service chat';
  end if;

  -- Owners can revoke a pending invitation by profile without exposing invitation IDs.
  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
  select invitacion_id into invitation_id
  from public.soundteam_crear_invitacion_v2(
    alpha,1001,new_leader_member_id,'nuevo.por.lider@alpha.test'
  );
  if invitation_id is null or not public.soundteam_revocar_invitacion_perfil_v2(
    alpha,1001,new_leader_member_id
  ) then
    raise exception 'FAIL: organization owner could not revoke a pending invitation by profile';
  end if;
  if not exists (
    select 1 from public.organizacion_invitaciones
    where id=invitation_id and estado='revocada'
      and revoked_by_integrante_id=1001 and revoked_at is not null
  ) then
    raise exception 'FAIL: invitation revocation was not audited';
  end if;

  -- Service archiving hides it from active lists but preserves the row and setlist.
  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
  if not public.soundteam_archivar_servicio_v2(2001,1001) then
    raise exception 'FAIL: organization owner could not archive service';
  end if;
  if exists (
    select 1 from public.soundteam_listar_servicios_v2(alpha,1001) where id=2001
  ) then
    raise exception 'FAIL: archived service remained in active service list';
  end if;
  if not exists (
    select 1 from public.servicios
    where id=2001 and organizacion_id=alpha and archivado_at is not null
      and setlist='[{"titulo":"Canción de prueba"}]'::jsonb
  ) then
    raise exception 'FAIL: service archive removed or modified service history';
  end if;
  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',true);
  failed_as_expected := false;
  begin
    perform public.soundteam_actualizar_setlist_servicio_v2(2001,1002,'No debe editarse','[]'::jsonb);
  exception when others then
    failed_as_expected := true;
  end;
  if not failed_as_expected then
    raise exception 'FAIL: archived service still accepted setlist mutations';
  end if;

end
$tests$;

-- The sensitive password-reset authorization RPC is callable only by the trusted Edge Function role.
select set_config('test.alpha_organization_id',
  (select id::text from public.organizaciones where slug='ipuc-m3'), false);
set role service_role;
select * from public.soundteam_autorizar_reinicio_clave_v2(
  '00000000-0000-4000-8000-000000000001',
  current_setting('test.alpha_organization_id')::uuid,
  1001,
  1005
);
reset role;

set role authenticated;
do $restricted$
declare
  denied boolean := false;
  org_id uuid;
begin
  perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
  select organizacion_id into org_id from public.soundteam_listar_mis_perfiles_v2() limit 1;
  begin
    perform * from public.soundteam_autorizar_reinicio_clave_v2(
      '00000000-0000-4000-8000-000000000001',
      org_id, 1001, 1005
    );
  exception when insufficient_privilege then
    denied := true;
  end;
  if not denied then
    raise exception 'FAIL: authenticated role can call sensitive password reset authorization RPC';
  end if;

  if (select count(*) from public.soundteam_listar_servicios_v2(org_id,1001)) = 0 then
    raise exception 'FAIL: authenticated role cannot use tenant-scoped service read RPC after RLS cutover';
  end if;
  if (select count(*) from public.soundteam_listar_repertorio_v2(org_id,1001)) = 0 then
    raise exception 'FAIL: authenticated role cannot use tenant-scoped repertoire read RPC after RLS cutover';
  end if;
  if (select count(*) from public.soundteam_listar_integrantes_v2(org_id,1001)) = 0 then
    raise exception 'FAIL: authenticated role cannot use tenant-scoped team read RPC after RLS cutover';
  end if;

  denied := false;
  begin
    perform 1 from public.integrantes;
  exception when insufficient_privilege then
    denied := true;
  end;
  if not denied then raise exception 'FAIL: authenticated role can directly read integrantes'; end if;

  denied := false;
  begin
    perform 1 from public.servicios;
  exception when insufficient_privilege then
    denied := true;
  end;
  if not denied then raise exception 'FAIL: authenticated role can directly read servicios'; end if;

  denied := false;
  begin
    insert into public.integrantes(nombre,sede_id,rol_acceso)
    values ('Intento DML directo','norte','miembro');
  exception when insufficient_privilege then
    denied := true;
  end;
  if not denied then raise exception 'FAIL: authenticated role can directly insert integrantes'; end if;

  if not exists (
    select 1 from pg_catalog.pg_class c
    join pg_catalog.pg_namespace n on n.oid=c.relnamespace
    where n.nspname='public' and c.relname='integrantes'
      and c.relrowsecurity and c.relforcerowsecurity
  ) then
    raise exception 'FAIL: integrantes RLS is not enabled and forced';
  end if;
end
$restricted$;
reset role;

select 'OK: organization and site authorization runtime assertions passed' as result;
