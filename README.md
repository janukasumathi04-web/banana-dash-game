# Banana Zombie Dash

Banana Zombie Dash is a 2D endless-runner game made with Godot. Players jump over zombies, solve timed banana puzzles and try to earn a place on the leaderboard.

This repository contains the Godot game, its ASP.NET Core API and the supporting database/authentication code.

## Main features

- Endless-runner gameplay with three phases and increasing speed.
- Jump controls for keyboard, mouse and touch.
- Zombie collisions trigger a timed banana puzzle.
- Puzzles are requested from the Banana API, with an offline arithmetic fallback.
- Firebase email/password registration, email verification and login.
- Server-managed sessions, logout and score submission.
- Persistent player leaderboard.
- Server-side role checks for the admin API.

## Technology

| Area | Technology |
| --- | --- |
| Game | Godot 4.7.2 Standard, GDScript |
| API | ASP.NET Core Minimal API, .NET 10 |
| Authentication | Firebase Authentication |
| Database | PostgreSQL, Npgsql |
| External puzzle service | Banana API |

## Run the game locally

### Play the game

1. Install **Godot 4.7.2 Standard** (not the .NET/Mono editor).
2. Clone or download this repository.
3. Open the repository folder in Godot by selecting `project.godot`.
4. Press **F6** to run the current scene or **F5** to run the project.

The game starts with the registration/login flow. To use accounts, saved sessions and the leaderboard, start the API as described below.

### Run the API and account features

The API runs locally. No Render, Cloudflare or Supabase account is required.

Requirements:
- .NET 10 SDK.
- PostgreSQL running on your computer.
- A Firebase project with the **Email/Password** sign-in provider enabled.

1. Create a local PostgreSQL database named `banana_dash` (for example: `createdb -U postgres banana_dash`).
2. Copy `backend/BananaDash.Api/.env.example` to `backend/BananaDash.Api/.env`.
3. Set `FIREBASE_API_KEY` to the Web API key from Firebase Console → Project settings → General.
4. Set `DATABASE_URL` to your local PostgreSQL connection URI. Example:

   ```text
   postgresql://postgres:YOUR_PASSWORD@localhost:5432/banana_dash?sslmode=disable
   ```

   Replace `YOUR_PASSWORD`. URL-encode reserved characters in the password.
5. Start the API:
   - Windows: run `backend/BananaDash.Api/run_backend.bat`.
   - macOS/Linux: run `backend/BananaDash.Api/run_backend.sh`.
6. Keep the API terminal open, then run the game in Godot.

The API listens on `http://127.0.0.1:5080`. The game client uses that address by default. Database tables are created automatically when the API starts; the PostgreSQL database itself must already exist.

Keep `.env` private. It is ignored by Git and must never be committed.

## Project structure

| Path | Responsibility |
| --- | --- |
| `scripts/main.gd` | Main game flow, screens, registration/login, puzzles, leaderboard and game-over handling |
| `scripts/game_view.gd` | Runner movement, jumping, phases, obstacles, collision detection and game rendering |
| `scripts/backend.gd` | HTTP requests, API calls and saved client session token |
| `scripts/banana_api.gd` | External banana-puzzle request and response handling |
| `scripts/ui.gd`, `scripts/sprites.gd` | Reusable interface styling and game sprites |
| `backend/BananaDash.Api/Program.cs` | API routes, Firebase account flow, sessions, scores and authorization |
| `backend/BananaDash.Api/Database.cs` | PostgreSQL tables and data operations |
| `backend/BananaDash.Api/FirebaseAuthClient.cs` | Firebase Authentication REST requests |

## Important API endpoints

| Method | Endpoint | Purpose |
| --- | --- | --- |
| GET | `/health` | Check that the API is running |
| POST | `/api/auth/register` | Start account registration |
| POST | `/api/auth/verify-email` | Complete email verification |
| POST | `/api/auth/login` | Authenticate and create a game session |
| POST | `/api/auth/logout` | End the current session |
| GET | `/api/me` | Validate the current session |
| GET | `/api/leaderboard` | Read player rankings |
| POST | `/api/scores` | Store a completed run |
| GET | `/api/admin/users` | Admin-only player summary |
| GET | `/api/admin/runs` | Admin-only run summary |

Protected requests use a bearer session token. The API checks the token and the player's role; hiding an admin button in the game is not the security boundary.

## Development workflow

- `main` is the stable branch.
- `develop` is the integration branch.
- Work on a focused `feature/<name>` branch.
- Push changes and open a pull request into `develop`.
- Test and review the changes before merging.
- Promote a tested `develop` version to `main`.

GitHub Actions checks the .NET API build and launches the Godot project in headless mode on pull requests to `main` or `develop`.

## Assessment walkthrough

See [docs/ASSESSMENT_DEMO.md](docs/ASSESSMENT_DEMO.md) for a suggested 10-minute demonstration and the important files to show.

## References

See [CODE_REFERENCES.md](CODE_REFERENCES.md) for the main technical references and project attribution notes.
