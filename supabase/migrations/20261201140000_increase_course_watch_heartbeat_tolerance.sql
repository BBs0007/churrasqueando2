-- Leave headroom for network timing jitter while videos play at 2x.
CREATE OR REPLACE FUNCTION public.record_course_lesson_watch(
  p_session_id uuid,
  p_position_seconds double precision,
  p_duration_seconds double precision,
  p_is_playing boolean,
  p_ended boolean DEFAULT false
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_session public.course_lesson_watch_sessions%ROWTYPE;
  v_elapsed double precision := 0;
  v_delta double precision := 0;
  v_watched double precision;
  v_duration double precision;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Inicia sesión para registrar el avance';
  END IF;
  IF p_position_seconds IS NULL OR p_duration_seconds IS NULL
    OR p_position_seconds < 0 OR p_duration_seconds <= 0
    OR p_position_seconds > p_duration_seconds + 2
    OR p_position_seconds IN ('Infinity'::double precision, '-Infinity'::double precision)
    OR p_duration_seconds IN ('Infinity'::double precision, '-Infinity'::double precision)
    OR p_position_seconds = 'NaN'::double precision
    OR p_duration_seconds = 'NaN'::double precision THEN
    RAISE EXCEPTION 'El avance del video no es válido';
  END IF;

  SELECT *
  INTO v_session
  FROM public.course_lesson_watch_sessions
  WHERE id = p_session_id
    AND user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND OR v_session.ended_at IS NOT NULL
    OR v_session.created_at < now() - interval '24 hours' THEN
    RAISE EXCEPTION 'La sesión de reproducción expiró; vuelve a iniciar el video';
  END IF;

  v_duration := COALESCE(v_session.duration_seconds, p_duration_seconds);
  IF abs(v_duration - p_duration_seconds) > greatest(v_duration * 0.02, 2) THEN
    RAISE EXCEPTION 'La duración del video cambió durante la reproducción';
  END IF;

  IF v_session.last_ping_at IS NOT NULL THEN
    v_elapsed := least(
      greatest(extract(epoch FROM now() - v_session.last_ping_at), 0),
      30
    );
    v_delta := p_position_seconds - v_session.last_position_seconds;
    IF v_session.last_is_playing AND v_delta > 0 THEN
      v_watched := v_session.watched_seconds + least(v_delta, v_elapsed * 2.5);
    ELSE
      v_watched := v_session.watched_seconds;
    END IF;
  ELSE
    v_watched := v_session.watched_seconds;
  END IF;

  IF p_ended THEN
    IF p_position_seconds < v_duration - 2
      OR v_watched < v_duration * 0.95 THEN
      RAISE EXCEPTION 'Reproduce el video hasta el final para completar la lección';
    END IF;
  END IF;

  UPDATE public.course_lesson_watch_sessions
  SET duration_seconds = v_duration,
      watched_seconds = v_watched,
      last_position_seconds = p_position_seconds,
      last_is_playing = p_is_playing AND NOT p_ended,
      last_ping_at = now(),
      ended_at = CASE WHEN p_ended THEN now() ELSE NULL END
  WHERE id = p_session_id;

  RETURN p_ended;
END;
$$;

REVOKE ALL ON FUNCTION public.record_course_lesson_watch(uuid, double precision, double precision, boolean, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_course_lesson_watch(uuid, double precision, double precision, boolean, boolean) TO authenticated;
