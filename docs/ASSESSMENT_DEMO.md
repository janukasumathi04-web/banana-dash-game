# Banana Zombie Dash — assessment demonstration guide

Use this as a quick guide while recording the 10-minute code and gameplay demonstration. Keep the game running locally in Godot and open the relevant source files in the editor or GitHub.

## Suggested 10-minute flow

| Time | Demonstration | Files and methods to show |
| --- | --- | --- |
| 0:00–1:00 | Demonstrate the game: movement, jumping, obstacles, zombie collision, banana puzzle and scoring. | `scripts/game_view.gd`: `start()`, `jump()`, `phase_for()`, `_step()`; `scripts/main.gd`: `_on_caught()`; `scripts/banana_api.gd`: `fetch()` |
| 1:00–2:30 | Explain version control and the development workflow. Show branches, commits, pull requests and the latest passing checks. | GitHub `main`, `develop`, feature branches, commit history, pull requests and Actions |
| 2:30–4:15 | Explain event-driven programming: input handling, game updates, collision detection and signals. | `scripts/game_view.gd`: `_unhandled_input(event)`, `jump()`, `_process(delta)`, `_step()`, `caught.emit()`; `scripts/main.gd`: `game.caught.connect(...)`, `_on_caught()` |
| 4:15–6:15 | Explain interoperability between Godot, the C# API, Firebase, SQLite and the external Banana API. | `scripts/backend.gd`, `scripts/banana_api.gd`, `backend/BananaDash.Api/Program.cs`, `Database.cs`, `FirebaseAuthClient.cs` |
| 6:15–9:15 | Explain virtual identity: registration, email verification, login, sessions, logout and server-side admin authorization. | `FirebaseAuthClient.cs`; `Program.cs`: `HandleRegister()`, `HandleVerifyEmail()`, `HandleLogin()`, `HandleMe()`, `HandleAdminUsers()`, `HandleAdminRuns()`; `Database.cs`: session and role methods; `scripts/backend.gd` |
| 9:15–9:50 | Explain automated API and gameplay tests, plus the real Firebase checks that must be done manually. | `tests/api_integration_smoke.py`, `tests/gameplay_smoke.gd`, `docs/TESTING.md`, GitHub Actions |
| 9:50–10:00 | Summarise the project and conclude. | Return to the running game or repository |

## Important concepts to explain

### Event-driven gameplay

The game view emits the `caught` signal when the player's collision rectangle intersects a zombie. The main controller listens for that signal and opens the puzzle flow. UI buttons use Godot signals such as `pressed.connect(...)` to trigger registration, login, navigation and game actions.

### API communication

The Godot client sends JSON requests with `HTTPRequest` from `scripts/backend.gd`. The C# API validates the request, communicates with Firebase when authentication is needed and reads or writes player data in SQLite.

### Sessions

After login, the API creates a random session token. The Godot client saves the token in its local `user://banana_dash_session.cfg` file. Protected requests send it using the `Authorization: Bearer` header. The API hashes the token before storing it in the database and checks that it has not expired.

### Authorization

The API identifies the player from the session and checks the player's role before returning admin data. The backend includes protected admin endpoints, but the Godot interface does not currently have a separate visual admin dashboard. Server-side role checks protect the admin endpoints; a hidden or visible UI control is not the security boundary.

## Before recording

- Run the project once in Godot and make sure the opening screen appears.
- Start the local API and verify that registration/login can reach it.
- The API creates its local SQLite database automatically when it starts.
- Confirm the Firebase Email/Password provider is enabled.
- Use a test account and do not show passwords, API keys, connection strings or other secrets on screen.
- Have the source files and GitHub Actions page open in advance.
- Keep the gameplay demonstration first, then switch to code and GitHub.
