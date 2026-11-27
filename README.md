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

## Protected course videos with VdoCipher

Configure these server-side environment variables in the local environment and the deployment:

- `VDOCIPHER_API_SECRET`: the API secret from the VdoCipher dashboard. Never use a `VITE_` prefix.
- `VDOCIPHER_ALLOWED_DOMAIN`: allowed website domains separated by commas, without protocol or paths (for example `courses.example.com`). For local development, add `localhost`; remove it in production.

Apply the migrations `supabase/migrations/20261118200000_course_vdocipher_video_ids.sql` and `supabase/migrations/20261119200000_course_vdocipher_upload_status.sql` to the Supabase project. In Admin > Cursos, edit a lesson and either upload a video there (up to 5 GB) or select an existing ready video from the VdoCipher library. A newly uploaded video is attached to the lesson as processing; once it is ready, search and select it from the library to enable playback.

Playback authorization is generated on the server for the signed-in member or admin and expires after five minutes. Existing lessons that still use a Supabase video URL continue to use the old player until they are reassigned; those legacy videos do not have VdoCipher DRM and should be migrated before removing their source files.
