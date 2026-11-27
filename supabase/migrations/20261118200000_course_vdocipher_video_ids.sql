ALTER TABLE public.course_lessons
  ADD COLUMN vdocipher_video_id text;

CREATE INDEX course_lessons_vdocipher_video_id_idx
  ON public.course_lessons (vdocipher_video_id)
  WHERE vdocipher_video_id IS NOT NULL;
