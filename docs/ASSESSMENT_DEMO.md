# Banana Zombie Dash — assessment demonstration guide

Use this as a quick guide while recording the 10-minute code and gameplay demonstration. Keep the game running locally in Godot and open the relevant source files in the editor or GitHub.

## Suggested 10-minute flow

| Time | Demonstration | Files and methods to show |
| --- | --- | --- |
| 0:00–1:30 | Start the game and demonstrate jumping, obstacles, scoring and the three phases. | `scripts/game_view.gd`: `start()`, `jump()`, `phase_for()`, `_step()` |
| 1:30–2:45 | Show what happens when the player hits a zombie. Solve a puzzle, then show the wrong-answer or timeout result. | `scripts/game_view.gd`: collision check and `caught.emit()`; `scripts/main.gd`: `_on_caught()`, `_on_puzzle()`; `scripts/banana_api.gd`: `fetch()`, response handlers and `_finish()` |
| 2:45–4:15 | Explain registration, Firebase email verification and login. | `scripts/main.gd`: `_submit_registration()`, `_verify_email()`, `_submit_login()`; `scripts/backend.gd`: registration, verification and login request methods; `backend/BananaDash.Api/Program.cs`: `HandleRegister()`, `HandleVerifyEmail()`, `HandleLogin()` |
| 4:15–5:15 | Explain sessions and demonstrate that the game checks the saved login after reopening. | `scripts/backend.gd`: `save_session()`, `saved_token()`, `me()`, `clear_session()`; `Program.cs`: `HandleMe()`, `ReadBearerToken()`; `Database.cs`: `CreateSession()`, `GetPlayerBySession()`, `DeleteSession()` |
| 5:15–6:45 | Complete a run, explain score submission, then open the leaderboard. | `scripts/backend.gd`: `submit_score()`, `leaderboard()`; `scripts/main.gd`: `_load_leaderboard()`; `Program.cs`: `HandleScore()`, `HandleLeaderboard()`; `Database.cs`: `SubmitScore()`, `GetLeaderboard()` |
| 6:45–7:45 | Explain authorization and the admin-only routes. | `Program.cs`: `HandleAdminUsers()`, `HandleAdminRuns()`, `GetRequestPlayer()`; `Database.cs`: role assignment from the server-side `ADMIN_EMAILS` setting |
| 7:45–9:00 | Explain how the game client, API, Firebase and database work together. | `scripts/backend.gd`, `Program.cs`, `FirebaseAuthClient.cs`, `Database.cs` |
| 9:00–10:00 | Show your GitHub branches, commits, pull requests and the passing Actions checks. | GitHub `main`, `develop`, `feature/*` branches and the Actions tab |

## Important concepts to explain

### Event-driven gameplay

The game view emits the `caught` signal when the player's collision rectangle intersects a zombie. The main controller listens for that signal and opens the puzzle flow. UI buttons use Godot signals such as `pressed.connect(...)` to trigger registration, login, navigation and game actions.

### API communication

The Godot client sends JSON requests with `HTTPRequest` from `scripts/backend.gd`. The C# API validates the request, communicates with Firebase when authentication is needed and reads or writes player data in SQLite.

### Sessions

After login, the API creates a random session token. The Godot client saves the token in its local `user://banana_dash_session.cfg` file. Protected requests send it using the `Authorization: Bearer` header. The API hashes the token before storing it in the database and checks that it has not expired.

### Authorization

The API identifies the player from the session and checks the player's role before returning admin data. The admin interface alone does not grant permission; the server-side role check is what protects the admin endpoints.

## Before recording

- Run the project once in Godot and make sure the opening screen appears.
- Start the local API and verify that registration/login can reach it.
- The API creates its local SQLite database automatically when it starts.
- Confirm the Firebase Email/Password provider is enabled.
- Use a test account and do not show passwords, API keys, connection strings or other secrets on screen.
- Have the source files and GitHub Actions page open in advance.
- Keep the gameplay demonstration first, then switch to code and GitHub.
