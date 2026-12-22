BEGIN;

-- Trigger-only SECURITY DEFINER functions: remove direct RPC execution.
REVOKE ALL ON FUNCTION public.soundteam_notificar_asignacion_insertada()
  FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.soundteam_notificar_cambios_servicio()
  FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.soundteam_sincronizar_retiro_asignacion()
  FROM PUBLIC, anon, authenticated, service_role;

-- Service deletion remains available to authenticated app users, not anon.
REVOKE ALL ON FUNCTION public.soundteam_eliminar_servicio_v1(bigint,bigint)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.soundteam_eliminar_servicio_v1(bigint,bigint)
  TO authenticated;

-- Block notification responses until mandatory temporary-password change is complete.
CREATE OR REPLACE FUNCTION public.soundteam_responder_notificacion_servicio_v1(
  p_notificacion_id uuid,
  p_actor_integrante_id bigint,
  p_respuesta text
) RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_notificacion public.notificaciones%rowtype;
  v_user_id uuid := (SELECT auth.uid());
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Debes iniciar sesión.';
  END IF;

  IF NOT public.soundteam_acceso_habilitado() THEN
    RAISE EXCEPTION 'Debes completar el cambio de contraseña antes de continuar.';
  END IF;

  IF p_respuesta NOT IN ('aceptado','no_puede_asistir') THEN
    RAISE EXCEPTION 'Respuesta no válida.';
  END IF;

  SELECT * INTO v_notificacion
  FROM public.notificaciones n
  WHERE n.id=p_notificacion_id
    AND n.destinatario_integrante_id=p_actor_integrante_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Notificación no encontrada.';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.integrantes i
    JOIN public.organizacion_miembros om
      ON om.organizacion_id=i.organizacion_id
     AND om.integrante_id=i.id
     AND om.auth_user_id=v_user_id
     AND om.estado='activo'
    WHERE i.organizacion_id=v_notificacion.organizacion_id
      AND i.id=p_actor_integrante_id
      AND i.user_id=v_user_id
  ) THEN
    RAISE EXCEPTION 'No puedes responder esta notificación.';
  END IF;

  IF v_notificacion.tipo<>'nueva_asignacion'
     OR v_notificacion.asignacion_id IS NULL THEN
    RAISE EXCEPTION 'Esta notificación no requiere confirmación.';
  END IF;

  UPDATE public.servicio_asignaciones
  SET respuesta=p_respuesta, respondido_en=now()
  WHERE id=v_notificacion.asignacion_id
    AND organizacion_id=v_notificacion.organizacion_id
    AND integrante_id=p_actor_integrante_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'La asignación ya no está disponible.';
  END IF;

  UPDATE public.notificaciones
  SET respuesta=p_respuesta,
      respondida_en=now(),
      leida_en=coalesce(leida_en,now())
  WHERE id=p_notificacion_id;

  RETURN true;
END;
$function$;

COMMIT;
