CREATE TABLE IF NOT EXISTS public.course_assessment_retry_grants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  subcourse_id uuid NOT NULL REFERENCES public.club_subcourses(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  granted_by uuid NOT NULL REFERENCES public.profiles(id),
  granted_at timestamptz NOT NULL DEFAULT now(),
  used_at timestamptz
);

CREATE UNIQUE INDEX IF NOT EXISTS course_assessment_retry_grants_one_pending_idx
  ON public.course_assessment_retry_grants (subcourse_id, user_id)
  WHERE used_at IS NULL;

CREATE INDEX IF NOT EXISTS course_assessment_attempts_subcourse_user_created_idx
  ON public.course_assessment_attempts (subcourse_id, user_id, created_at DESC);

ALTER TABLE public.course_assessment_retry_grants ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.course_assessment_retry_grants FROM PUBLIC, anon, authenticated;
GRANT ALL ON public.course_assessment_retry_grants TO service_role;

CREATE OR REPLACE FUNCTION public.enforce_course_assessment_attempt_limit()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_attempt_count bigint;
  v_retry_grant_id uuid;
BEGIN
  PERFORM pg_advisory_xact_lock(
    hashtext(NEW.subcourse_id::text),
    hashtext(NEW.user_id::text)
  );

  SELECT count(*)
  INTO v_attempt_count
  FROM public.course_assessment_attempts
  WHERE subcourse_id = NEW.subcourse_id
    AND user_id = NEW.user_id;

  IF v_attempt_count > 0 THEN
    SELECT id
    INTO v_retry_grant_id
    FROM public.course_assessment_retry_grants
    WHERE subcourse_id = NEW.subcourse_id
      AND user_id = NEW.user_id
      AND used_at IS NULL
    ORDER BY granted_at, id
    LIMIT 1
    FOR UPDATE;

    IF v_retry_grant_id IS NULL THEN
      RAISE EXCEPTION 'Ya realizaste este examen. Solicita al administrador que autorice otro intento.';
    END IF;

    UPDATE public.course_assessment_retry_grants
    SET used_at = now()
    WHERE id = v_retry_grant_id;
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.enforce_course_assessment_attempt_limit() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS course_assessment_attempts_enforce_attempt_limit
  ON public.course_assessment_attempts;
CREATE TRIGGER course_assessment_attempts_enforce_attempt_limit
  BEFORE INSERT ON public.course_assessment_attempts
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_course_assessment_attempt_limit();
