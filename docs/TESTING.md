# Banana Zombie Dash — test record

**Test suite:** [Project checks on GitHub Actions](https://github.com/janukasumathi04-web/banana-dash-game/actions/workflows/dotnet-build.yml)  
**Last confirmed baseline:** commit `654c91fb6064eacb1f3dfbbb2acf7dd384b2f568` — [main workflow passed](https://github.com/janukasumathi04-web/banana-dash-game/actions/runs/46482909532) and [develop sync passed](https://github.com/janukasumathi04-web/banana-dash-game/actions/runs/46482939997) on 30 November 2026.  
**Result:** All three workflow jobs passed on both branches.

## Automated test results

| Area | Check | Result |
| --- | --- | --- |
| API | Health endpoint reports the service is ready | PASS |
| Registration | Invalid username/email details are rejected | PASS |
| Registration | New player registration starts the email-verification flow | PASS |
| Verification | Unverified pending account is blocked from logging in | PASS |
| Verification | Verify endpoint keeps account pending until Firebase reports email verification | PASS |
| Verification | Verified test account is converted into a player record and session | PASS |
| Identity | New standard account receives the player role | PASS |
| Session | Valid bearer token resolves the correct player | PASS |
| Authentication | Incorrect password is rejected | PASS |
| Registration | Duplicate player registration is rejected | PASS |
| Score | Authenticated player can submit a score | PASS |
| Leaderboard | Submitted best score appears in the leaderboard with the correct rank | PASS |
| Authorization | Missing token is rejected by admin endpoints | PASS |
| Authorization | A standard player cannot access admin data | PASS |
| Authorization | Server-allowlisted admin can access the player list and run history | PASS |
| Persistence | Player session remains valid after restarting the API | PASS |
| Persistence | SQLite leaderboard data remains after restarting the API | PASS |
| Logout | Logout endpoint completes successfully | PASS |
| Session | Logged-out token is rejected by protected endpoints | PASS |
| Godot gameplay | Phase 1, 2 and 3 score thresholds are correct | PASS |
| Godot gameplay | Jump is accepted only while the player is grounded | PASS |
| Godot gameplay | Zombie collision stops the runner and emits the `caught` signal | PASS |
| Godot gameplay | Correct-puzzle recovery resumes the run, awards 50 points and grants temporary invulnerability | PASS |
| Build | .NET API Release build | PASS |
| Build | Godot project imports and launches headlessly | PASS |

## How the automated tests were run

The API integration test starts the actual ASP.NET Core API and uses a temporary SQLite database. Firebase Authentication is replaced with a local test double that simulates account creation, password sign-in, email-verification email delivery and account lookup. Sending the test email does not mark the account verified: the test first confirms that login is rejected and the verification endpoint remains pending, then explicitly simulates the user clicking the email link before completing verification. The test then sends HTTP requests to the actual API routes.

The Godot gameplay test runs the project headlessly and checks the runner's phase thresholds, jumping, collision signal and correct-answer recovery.

No real Firebase account, production API key or external database was used in these automated tests.

## Manual checks still required with the real Firebase project

The automated tests confirm the API's registration and verification flow against the test double. They do **not** confirm that a verification email is delivered by your real Firebase project or that an actual user can click the link in their inbox. Complete these checks on the computer used for the video demonstration:

1. Enable Firebase Authentication → Email/Password in your project and put its Web API key in the local `backend/BananaDash.Api/.env` file. Do not commit the file or show the key in the recording.
2. Start the API using `backend/BananaDash.Api/run_backend.bat`.
3. Run the Godot game, register a new test account and confirm that the real verification email arrives.
4. Click the verification link, return to the game and complete account verification.
5. Log in, close and reopen the game, and confirm that the session is restored.
6. Log out, then confirm that the old session no longer grants access.
7. Play a run, hit a zombie, solve a puzzle correctly and confirm that the run resumes.
8. Test a wrong answer and a timeout. Confirm that the run ends and the score is handled correctly.
9. Open the leaderboard and confirm the submitted best score and rank are displayed.
10. Test the Banana API fallback by temporarily blocking network access to that service, then confirm that the offline arithmetic puzzle appears.

Record the date and outcome of these real-project checks before submission. Do not describe the isolated Firebase test double as a real Firebase account test.
