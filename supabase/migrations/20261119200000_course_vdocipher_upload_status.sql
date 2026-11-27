ALTER TABLE public.course_lessons
  ADD COLUMN vdocipher_video_status text NOT NULL DEFAULT 'ready'
  CONSTRAINT course_lessons_vdocipher_video_status_check
  CHECK (vdocipher_video_status IN ('processing', 'ready'));
