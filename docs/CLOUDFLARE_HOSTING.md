# Cloudflare-only hosting runbook

This project uses Cloudflare Pages for the Godot Web export, Pages Functions for the existing game API contract, and D1 for persistent player/session/score data.

## One-time account setup

1. Create the D1 database named banana-zombie-dash on the free tier.
2. Execute migrations/0001_initial.sql in the database's SQL console.
3. The root wrangler.toml binds that database as DB.
4. Create a Pages project from this GitHub repository. Use branch feature/cloudflare-hosting-only temporarily while testing.
5. Configure build command bash deploy/export_web.sh, output directory web, and build variable GAME_API_BASE_URL as the project's HTTPS pages.dev origin.
6. Add Firebase Web API key as FIREBASE_API_KEY secret for both Production and Preview.
7. Deploy and verify /api/health.

## Firebase

Use project banana-zombie-dash, with Email/Password sign-in enabled. The secret comes from Firebase Console > Project settings > General. The Worker uses Identity Toolkit REST methods accounts:signUp, accounts:signInWithPassword, accounts:lookup, and accounts:sendOobCode, matching the original ASP.NET Firebase client flow.

## Local vs hosted backends

Local runs still use the ASP.NET Core + SQLite backend at http://127.0.0.1:5080 when config/api_config.cfg does not exist. The Cloudflare Pages build generates that config temporarily with the Pages HTTPS origin, so the public browser build sends the exact same API paths to Pages Functions.

## Smoke test

1. Open the public Pages URL.
2. Call /api/health; expect status: ok, database: Cloudflare D1, and firebaseConfigured: true.
3. Register a test account and complete Firebase email verification.
4. Confirm login and session restoration.
5. Play one run, submit a score and refresh the leaderboard.
6. Log out; confirm the previous session token is rejected.

The D1 instance is empty at first deployment. Existing SQLite scores and account rows are not copied automatically.

## Production branch

The Cloudflare Pages project's production branch is `feature/cloudflare-hosting-only`. This branch deliberately keeps the original Godot sprites, gameplay scene and UI scripts unchanged; it contains only the hosting/API integration files listed above. Pushes to this branch trigger the production Pages build.
