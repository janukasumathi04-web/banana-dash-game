# Banana Zombie Dash

Banana Zombie Dash is the original 2D Godot endless-runner game. The player jumps over zombies, answers timed banana puzzles and tries to reach a high score.

## Features

- Player registration/login and Firebase email verification.
- Three gameplay difficulty phases with increasing speed and shorter puzzle timers.
- Keyboard and mouse/touch-friendly jump controls.
- Banana API puzzles with an offline arithmetic-puzzle fallback.
- Saved player sessions, score submissions and leaderboard.

## Technology

- **Game client:** Godot 4.7.2 Standard, GDScript.
- **Authentication:** Firebase Authentication (Email/Password).
- **Hosted API:** Cloudflare Pages Functions.
- **Hosted database:** Cloudflare D1 (SQLite).
- **Hosting:** Cloudflare Pages + Pages Functions + D1 (free-tier setup).

The original game UI and sprite drawing have been retained. No new image assets, animation libraries, shaders or heavy UI frameworks are required for the hosted setup.

## Local development

Requirements: Godot 4.7 (compatible with the project) and .NET 10 SDK.

1. Configure the local Firebase API key in backend/BananaDash.Api/.env using .env.example.
2. Run the local ASP.NET Core API using backend/BananaDash.Api/run_backend.bat (Windows) or run_backend.sh (macOS/Linux).
3. Open project.godot in Godot and run the project.

Without res://config/api_config.cfg, the Godot client uses http://127.0.0.1:5080 for the local backend.

## Cloudflare hosting

The same-origin API runs as Pages Functions. It uses D1 for the users, pending_registrations, sessions and runs tables. Firebase continues to own password authentication and email verification.

### Pages build settings

- Git repository: janukasumathi04-web/banana-dash-game
- Production branch for the initial setup: feature/cloudflare-hosting-only
- Build command: bash deploy/export_web.sh
- Build output directory: web
- Build environment variable: GAME_API_BASE_URL=https://banana-zombie-dash.pages.dev (change it if your Pages project receives a different pages.dev hostname)

The script downloads Godot 4.7.2 Standard and the official Web export templates, performs a headless Web export and creates a temporary API URL config. That generated config is removed after the build and is ignored by Git.

### D1 binding

The root wrangler.toml binds the existing D1 database named banana-zombie-dash as DB. Its schema is in migrations/0001_initial.sql.

### Required Firebase secret

In Cloudflare Pages > Settings > Variables and Secrets, add FIREBASE_API_KEY as a secret in both Production and Preview environments. Use the Web API key from Firebase Console > Project settings > General for project banana-zombie-dash. Do not commit this key to Git or put it in this README.

### API endpoints

| Method | Endpoint | Purpose |
| --- | --- | --- |
| GET | /api/health | API, Firebase and D1 health |
| POST | /api/auth/register | Start registration and send Firebase verification |
| POST | /api/auth/resend-verification | Resend Firebase verification email |
| POST | /api/auth/verify-email | Complete registration after email verification |
| POST | /api/auth/login | Log in and create a saved session |
| POST | /api/auth/logout | End the session |
| GET | /api/me | Retrieve the signed-in player |
| GET | /api/leaderboard | Retrieve leaderboard entries |
| POST | /api/scores | Submit a completed run |

Protected requests include a session token in the Authorization: Bearer header. Session tokens are random, and only their SHA-256 hashes are stored in D1.

## Important account/data note

The new hosted D1 database starts empty. It does not include player rows from the local SQLite database on your laptop. Existing Firebase accounts can register again in the hosted game using the same verified email/password and a username; the hosted API can sign in to that existing Firebase identity and create a new player row. Historical local scores are not migrated automatically.

## Free-tier limits

Cloudflare Free currently includes 100,000 Workers requests/day and D1 limits of 5 million rows read/day, 100,000 rows written/day and 5 GB total storage across the account. Static Pages assets are served without Workers request charges. Limits are shared across eligible projects in the same account; exceeding a daily D1 limit stops D1 queries until reset.

## Security

- The Firebase Web API key is stored as a server-side Pages secret for the Functions API.
- User passwords are sent directly to Firebase Authentication over HTTPS; the game database does not store user passwords.
- Session tokens are hashed before being stored.
- The API rejects cross-origin browser requests; the game and API share the Pages origin.
