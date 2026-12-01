# Welcome to your Lovable project

This project was built with [Lovable](https://lovable.dev).

## Build with Lovable

Open your project in the [Lovable editor](https://lovable.dev) and keep building.

- **Ship faster**: describe what you want to build and Lovable handles the code.
- **Stay in sync**: connect the project to GitHub and every change made in Lovable is committed straight to your repository.
- **Full ownership**: this code is yours. Push to your repository and your changes sync back into Lovable, ready for your next prompt.

## Development

Prefer working locally? You need Node.js and npm — [install with nvm](https://github.com/nvm-sh/nvm#installing-and-updating).

```sh
git clone <this-repository-url>
cd <repository-name>
npm i
npm run dev
```

## Built with

- TanStack Start
- TypeScript
- React
- Tailwind CSS

## Course videos

In Admin > Cursos, upload lesson videos directly to Supabase Storage (MP4, WebM, or OGG, up to 1 GB). Videos are played in the browser's native player. Replace any lesson video that was previously hosted by an external provider with its original file and save it before applying `supabase/migrations/20261201120000_remove_vdocipher_course_videos.sql`. That migration stops with an error if any old provider video still lacks a Supabase URL. Then apply `supabase/migrations/20261201130000_fix_course_watch_heartbeat_tolerance.sql` and `supabase/migrations/20261201140000_increase_course_watch_heartbeat_tolerance.sql` in order. The latter allows extra heartbeat timing jitter at 2x while preserving the 95% watch requirement.

The theoretical course exam allows one attempt per member and subcourse. Admins can inspect submitted answers and authorize one additional attempt at a time from the subcourse's "Intentos teóricos" panel. Apply `supabase/migrations/20261201150000_course_assessment_single_attempt.sql` to enable this restriction and retry grants.
