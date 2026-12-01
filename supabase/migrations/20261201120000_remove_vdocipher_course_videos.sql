DO $$
DECLARE
  v_unreplaced_lessons integer;
BEGIN
  SELECT count(*)
  INTO v_unreplaced_lessons
  FROM public.course_lessons
  WHERE vdocipher_video_id IS NOT NULL
    AND (video_url IS NULL OR btrim(video_url) = '');

  IF v_unreplaced_lessons > 0 THEN
    RAISE EXCEPTION
      'Hay % lecciones con videos de VdoCipher sin reemplazar. Sube y guarda los videos originales en Supabase antes de aplicar esta migración.',
      v_unreplaced_lessons;
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.start_course_lesson_watch(p_lesson_id uuid)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_session_id uuid;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Inicia sesión para ver esta lección';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = v_user_id
      AND membership_status = 'active'
      AND (membership_expires_at IS NULL OR membership_expires_at > now())
  ) THEN
    RAISE EXCEPTION 'Necesitas una membresía activa para ganar Puntos de Brasa';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.course_lessons AS lessons
    JOIN public.club_subcourses AS subcourses ON subcourses.id = lessons.subcourse_id
    JOIN public.club_courses AS courses ON courses.id = lessons.course_id
    WHERE lessons.id = p_lesson_id
      AND lessons.video_url IS NOT NULL
      AND btrim(lessons.video_url) <> ''
      AND subcourses.active
      AND courses.active
  ) THEN
    RAISE EXCEPTION 'No se encontró un video disponible para completar';
  END IF;

  INSERT INTO public.course_lesson_watch_sessions (user_id, lesson_id)
  VALUES (v_user_id, p_lesson_id)
  RETURNING id INTO v_session_id;

  RETURN v_session_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.complete_course_lesson(p_lesson_id uuid)
RETURNS TABLE (lesson_points integer, course_bonus integer, course_completed boolean)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_course_id uuid;
  v_profile_points integer;
  v_new_progress integer := 0;
  v_new_course_reward integer := 0;
  v_lesson_points integer := 0;
  v_course_bonus integer := 0;
  v_course_completed boolean := false;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Inicia sesión para guardar tu avance';
  END IF;

  SELECT profiles.points
  INTO v_profile_points
  FROM public.profiles
  WHERE profiles.id = v_user_id
    AND profiles.membership_status = 'active'
    AND (profiles.membership_expires_at IS NULL OR profiles.membership_expires_at > now())
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Necesitas una membresía activa para ganar Puntos de Brasa';
  END IF;

  SELECT lessons.course_id
  INTO v_course_id
  FROM public.course_lessons AS lessons
  JOIN public.club_subcourses AS subcourses ON subcourses.id = lessons.subcourse_id
  JOIN public.club_courses AS courses ON courses.id = lessons.course_id
  WHERE lessons.id = p_lesson_id
    AND lessons.video_url IS NOT NULL
    AND btrim(lessons.video_url) <> ''
    AND subcourses.active
    AND courses.active;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No se encontró un video disponible para completar';
  END IF;

  INSERT INTO public.course_lesson_progress (user_id, lesson_id)
  VALUES (v_user_id, p_lesson_id)
  ON CONFLICT (user_id, lesson_id) DO NOTHING;

  GET DIAGNOSTICS v_new_progress = ROW_COUNT;
  IF v_new_progress > 0 THEN
    v_lesson_points := 10;
    INSERT INTO public.point_transactions (user_id, points, reason)
    VALUES (v_user_id, v_lesson_points, 'Video de curso completado');
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.course_lessons AS lessons
    JOIN public.club_subcourses AS subcourses ON subcourses.id = lessons.subcourse_id
    WHERE lessons.course_id = v_course_id
      AND lessons.video_url IS NOT NULL
      AND btrim(lessons.video_url) <> ''
      AND subcourses.active
      AND NOT EXISTS (
        SELECT 1
        FROM public.course_lesson_progress AS progress
        WHERE progress.user_id = v_user_id
          AND progress.lesson_id = lessons.id
      )
  ) AND EXISTS (
    SELECT 1
    FROM public.course_lessons AS lessons
    JOIN public.club_subcourses AS subcourses ON subcourses.id = lessons.subcourse_id
    WHERE lessons.course_id = v_course_id
      AND lessons.video_url IS NOT NULL
      AND btrim(lessons.video_url) <> ''
      AND subcourses.active
  ) THEN
    v_course_completed := true;
    INSERT INTO public.course_completion_rewards (user_id, course_id)
    VALUES (v_user_id, v_course_id)
    ON CONFLICT (user_id, course_id) DO NOTHING;

    GET DIAGNOSTICS v_new_course_reward = ROW_COUNT;
    IF v_new_course_reward > 0 THEN
      v_course_bonus := 50;
      INSERT INTO public.point_transactions (user_id, points, reason)
      SELECT v_user_id, v_course_bonus, 'Curso completado: ' || courses.title
      FROM public.club_courses AS courses
      WHERE courses.id = v_course_id;
    END IF;
  END IF;

  UPDATE public.profiles
  SET points = points + v_lesson_points + v_course_bonus
  WHERE id = v_user_id;

  RETURN QUERY
  SELECT v_lesson_points, v_course_bonus, v_course_completed;
END;
$$;

ALTER TABLE public.course_lessons
  DROP COLUMN vdocipher_video_id,
  DROP COLUMN vdocipher_video_status;
