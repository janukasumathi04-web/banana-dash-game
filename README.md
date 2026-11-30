# Banana Zombie Dash

Banana Zombie Dash is a 2D endless-runner game made with Godot. Players jump over zombies, solve timed banana puzzles and try to earn a place on the leaderboard.

This repository contains the Godot game, its ASP.NET Core API and the local database/authentication code.

## Main features

- Endless-runner gameplay with three phases and increasing speed.
- Jump controls for keyboard, mouse and touch.
- Zombie collisions trigger a timed banana puzzle.
- Puzzles are requested from the Banana API, with an offline arithmetic fallback.
- Firebase email/password registration, email verification and login.
- Server-managed sessions, logout and score submission.
- Persistent player leaderboard stored locally in SQLite.
- Server-side role checks for the admin API.

## Technology

| Area | Technology |
| --- | --- |
| Game | Godot 4.7.2 Standard, GDScript |
| API | ASP.NET Core Minimal API, .NET 10 |
| Authentication | Firebase Authentication |
| Local database | SQLite using Microsoft.Data.Sqlite |
| External puzzle service | Banana API |

## Run the game locally

### Play the game

1. Install **Godot 4.7.2 Standard** (not the .NET/Mono editor).
2. Clone or download this repository.
3. Open the repository folder in Godot by selecting `project.godot`.
4. Press **F5** to run the project.

The game opens with the registration/login flow. To use accounts, saved sessions and the leaderboard, start the API as described below.

### Start the API and account features

Requirements:
- .NET 10 SDK.
- A Firebase project with the **Email/Password** sign-in provider enabled.

No PostgreSQL server or hosting account is required. The API creates its SQLite database automatically on first startup.

1. Copy `backend/BananaDash.Api/.env.example` to `backend/BananaDash.Api/.env`.
2. Set `FIREBASE_API_KEY` to the Web API key from Firebase Console → Project settings → General.
3. Optional: add the administrator's verified email address to `ADMIN_EMAILS` if you need to demonstrate the admin endpoints.
4. Start the API:
   - Windows: run `backend/BananaDash.Api/run_backend.bat`.
   - macOS/Linux: run `backend/BananaDash.Api/run_backend.sh`.
5. Keep the API terminal open, then run the game in Godot.

The API listens on `http://127.0.0.1:5080`. The database file is created at `backend/BananaDash.Api/data/banana_dash.db` by default. Set `DB_PATH` in `.env` to use a different local file location.

Keep `.env` private. It is ignored by Git and must never be committed. The local SQLite database is also excluded from source control.

## Project structure

| Path | Responsibility |
| --- | --- |
| `scripts/main.gd` | Main game flow, screens, registration/login, puzzles, leaderboard and game-over handling |
| `scripts/game_view.gd` | Runner movement, jumping, phases, obstacles, collision detection and game rendering |
| `scripts/backend.gd` | HTTP requests, API calls and saved client session token |
| `scripts/banana_api.gd` | External banana-puzzle request and response handling |
| `scripts/ui.gd`, `scripts/sprites.gd` | Reusable interface styling and game sprites |
| `backend/BananaDash.Api/Program.cs` | API routes, Firebase account flow, sessions, scores and authorization |
| `backend/BananaDash.Api/Database.cs` | SQLite tables, indexes, player records, sessions and leaderboard data |
| `backend/BananaDash.Api/FirebaseAuthClient.cs` | Firebase Authentication REST requests |

## Important API endpoints

| Method | Endpoint | Purpose |
| --- | --- | --- |
| GET | `/health` | Check that the API is running |
| POST | `/api/auth/register` | Start account registration |
| POST | `/api/auth/resend-verification` | Resend Firebase email verification |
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

GitHub Actions builds the .NET API and runs a headless Godot project smoke test on pushes and pull requests to `main` or `develop`.

## Testing

See [docs/TESTING.md](docs/TESTING.md) for the automated API and gameplay test results, what the tests cover, and the final manual checks that must be completed with your real Firebase project.

## Assessment walkthrough

See [docs/ASSESSMENT_DEMO.md](docs/ASSESSMENT_DEMO.md) for a suggested 10-minute demonstration, the important files to show and the order to present them.

## References

See [CODE_REFERENCES.md](CODE_REFERENCES.md) for the main technical references and project attribution notes.
