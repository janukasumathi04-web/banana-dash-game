# Banana Zombie Dash

Banana Zombie Dash is a 2D endless-runner game built with Godot. The player avoids zombies, answers timed banana puzzles and tries to achieve a high score. A separate ASP.NET Core API manages player accounts, sessions and leaderboard data.

## Features

- Player registration and login.
- Firebase email/password authentication and email verification.
- Three gameplay difficulty phases, with an increasing challenge.
- Keyboard-controlled jumping and timed banana-puzzle challenges.
- External Banana API puzzle retrieval, with an offline arithmetic-puzzle fallback.
- Score submission, personal bests and a leaderboard.
- SQLite persistence for player profiles, sessions and game runs.

## Technology

- **Game client:** Godot 4.7 and GDScript.
- **Backend:** ASP.NET Core Web API on .NET 10.
- **Authentication:** Firebase Authentication REST API.
- **Database:** SQLite using Microsoft.Data.Sqlite.Core and SQLitePCLRaw.bundle_e_sqlite3 3.0.5.
- **External puzzle service:** Banana API.

## Requirements

Install the following before running the project:

1. Godot 4.7 (or a compatible Godot release that can open this project).
2. .NET 10 SDK.
3. A Firebase project with Email/Password sign-in enabled.

The game client is configured to call the backend at `http://127.0.0.1:5080` for local development.

## Configuration

The backend reads its Firebase Web API key from the `FIREBASE_API_KEY` environment variable.

1. Open `backend/BananaDash.Api/`.
2. Copy `.env.example` to a file named `.env`.
3. Replace `your_firebase_web_api_key` with the Web API key from your Firebase project's settings.
4. Keep `.env` local. It is ignored by Git and must not be committed.

The supplied launch scripts create `.env` from `.env.example` when the local file does not exist. They stop with an error until the Firebase key is configured.

Optional settings:

- `ASPNETCORE_URLS`: backend listening URL. The shell launcher uses this value; the Windows launcher starts the backend on port 5080.
- `DB_PATH`: absolute path for the SQLite database. When omitted, the database is created at `backend/BananaDash.Api/data/banana_dash.db`.

## Run the project

### Windows

1. Configure `backend/BananaDash.Api/.env` as described above.
2. Run `backend/BananaDash.Api/run_backend.bat`.
3. Open the repository's `project.godot` file in Godot.
4. Run the project.

### macOS / Linux

1. Configure `backend/BananaDash.Api/.env` as described above.
2. Open a terminal in `backend/BananaDash.Api/`.
3. Make the launcher executable if necessary: `chmod +x run_backend.sh`.
4. Run `./run_backend.sh`.
5. Open the repository's `project.godot` file in Godot and run the project.

The backend health endpoint is available at `http://127.0.0.1:5080/health` while the local backend is running.

## Main backend endpoints

| Method | Endpoint | Purpose |
| --- | --- | --- |
| GET | `/health` | Backend health and Firebase configuration status |
| POST | `/api/auth/register` | Start player registration |
| POST | `/api/auth/resend-verification` | Resend Firebase email verification |
| POST | `/api/auth/verify-email` | Confirm email verification |
| POST | `/api/auth/login` | Log in a player |
| POST | `/api/auth/logout` | End the current session |
| GET | `/api/me` | Retrieve the authenticated player's details |
| GET | `/api/leaderboard` | Retrieve leaderboard entries |
| POST | `/api/scores` | Submit a completed run's score |

The game client sends JSON requests to the API. Protected requests include the session token in the HTTP `Authorization: Bearer` header.

## Project structure

```text
banana-dash-game/
├── project.godot
├── main.tscn
├── scripts/
│   ├── main.gd
│   ├── game_view.gd
│   ├── puzzle_view.gd
│   ├── banana_api.gd
│   ├── backend.gd
│   ├── validation.gd
│   └── ui.gd
└── backend/
    └── BananaDash.Api/
        ├── BananaDash.Api.csproj
        ├── Program.cs
        ├── Database.cs
        ├── FirebaseAuthClient.cs
        ├── Security.cs
        ├── Models.cs
        ├── run_backend.bat
        └── run_backend.sh
```

The SQLite database is created locally when the backend starts. Build output, local databases and environment files are excluded from version control.

## Version control workflow

- `main` contains the stable project version.
- `develop` is the integration branch.
- Create a focused `feature/<name>` branch from `develop` for each new feature.
- Commit related changes with clear messages.
- Open a pull request into `develop`, review and test the change, then merge it.
- Merge the tested `develop` branch into `main` when preparing a stable version.

## Security and deployment notes

This configuration is intended for local development. The current game client uses local HTTP and the API currently permits cross-origin requests. Before public deployment, configure HTTPS, restrict CORS to the actual game client origin, and use an appropriately secured database and hosting environment.

Firebase handles account password authentication. The backend stores a hash of its generated session token in SQLite. The Godot client stores its session token in its local Godot user-data configuration; use a protected platform credential store for a production release.

Never commit Firebase configuration secrets, real user data, session tokens or a populated local database.\n\nThe backend selects its SQLite native bundle explicitly. It uses Microsoft.Data.Sqlite.Core with SQLitePCLRaw.bundle_e_sqlite3 3.0.5 rather than the default legacy bundle that brought in SQLitePCLRaw.lib.e_sqlite3 2.1.11. That older native package appears in the project's previous generated build output and is listed by the GitHub Advisory Database as affected by CVE-2025-6965. After restoring packages, verify the resolved dependency graph with `dotnet list package --vulnerable --include-transitive` and run a clean build.

## External service and package references

- Banana API documentation: https://marcconrad.com/uob/banana/doc.php
- Banana API endpoint used by the game: https://marcconrad.com/uob/banana/api.php?out=json&base64=no
- Microsoft.Data.Sqlite: https://learn.microsoft.com/dotnet/standard/data/sqlite/

The Banana API and Microsoft.Data.Sqlite are external services/dependencies and are acknowledged here. Their use is separate from the original game code.
