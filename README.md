# Banana Zombie Dash

Banana Zombie Dash is a 2D endless-runner game built with Godot. The player jumps over zombies, answers timed banana puzzles and tries to achieve a high score. The game includes player registration, Firebase email verification, saved sessions and a leaderboard.

## Features

- Endless-runner gameplay with three increasingly difficult phases.
- Keyboard, mouse and touch-friendly jump controls.
- Timed banana puzzles from the Banana API with an offline arithmetic fallback.
- Firebase email/password authentication and email verification.
- Server-managed player sessions and score submissions.
- Persistent leaderboard stored in PostgreSQL.
- Admin-only API endpoints for player and run summaries.

## Technology

- **Game client:** Godot 4.7.2 Standard, GDScript.
- **Backend:** ASP.NET Core Minimal API on .NET 10.
- **Authentication:** Firebase Authentication REST API.
- **Hosted database:** PostgreSQL using Npgsql.
- **Free hosting target:** Cloudflare Pages (game), Render (API), Supabase (database).

## Run locally

Requirements: Godot 4.7.2, .NET 10 SDK, a PostgreSQL database and a Firebase project with Email/Password sign-in enabled.

1. Copy `backend/BananaDash.Api/.env.example` to `backend/BananaDash.Api/.env`.
2. Set `FIREBASE_API_KEY` to the Firebase Web API key.
3. Set `DATABASE_URL` to a PostgreSQL connection URI. Supabase's session-pooler URI is used for the hosted configuration.
4. Start the API with `backend/BananaDash.Api/run_backend.bat` on Windows or `backend/BananaDash.Api/run_backend.sh` on macOS/Linux.
5. Open `project.godot` in Godot and run the main scene.

The API defaults to `http://127.0.0.1:5080`. The game client loads an optional `config/api_config.cfg`; local development falls back to the local API URL. Keep `.env` private and never commit it.

## Free web hosting

Follow the deployment steps in [docs/FREE_HOSTING_DEPLOYMENT.md](docs/FREE_HOSTING_DEPLOYMENT.md).

- Render reads `render.yaml` and builds the API using `backend/BananaDash.Api/Dockerfile`.
- Supabase PostgreSQL stores player accounts, pending registrations, sessions and runs. The API container does not store player data on its filesystem.
- Cloudflare Pages runs `bash deploy/export_web.sh` and publishes the `web` directory. Set `GAME_API_BASE_URL` to the deployed API's public HTTPS URL.
- After the first Pages deployment, set Render's `ALLOWED_ORIGINS` to the exact Pages origin.

The hosted PostgreSQL database starts empty. Existing records in a local SQLite database are not migrated automatically. Export any records you need to keep before changing environments. Existing Firebase identities may need to register again to create their player rows in the hosted database.

## Main API endpoints

| Method | Endpoint | Purpose |
| --- | --- | --- |
| GET | `/health` | API and database health |
| POST | `/api/auth/register` | Start registration and verification |
| POST | `/api/auth/resend-verification` | Resend Firebase verification |
| POST | `/api/auth/verify-email` | Complete email verification |
| POST | `/api/auth/login` | Log in and create a session |
| POST | `/api/auth/logout` | End the session |
| GET | `/api/me` | Get the signed-in player |
| GET | `/api/leaderboard` | Get leaderboard entries |
| POST | `/api/scores` | Save a completed run |
| GET | `/api/admin/users` | Admin-only player summary |
| GET | `/api/admin/runs` | Admin-only run summary |

Protected client requests include a session token in the `Authorization: Bearer` header. Admin access is determined on the server through the `ADMIN_EMAILS` environment variable; hiding an admin button in the game is not the security boundary.

## Version control

- `main` is the stable project branch.
- `develop` is the integration branch.
- Create focused `feature/<name>` branches from `develop`.
- Open pull requests, review and test changes, then merge into `develop`.
- Merge a tested `develop` branch into `main` for a stable release.

## Attribution

External references and AI-assisted development notes are listed in [CODE_REFERENCES.md](CODE_REFERENCES.md). Review the project and be ready to explain its code during your assessment.
