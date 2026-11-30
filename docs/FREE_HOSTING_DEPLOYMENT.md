# Free hosting setup — Banana Zombie Dash

This setup keeps the game playable in a browser while keeping accounts, sessions and scores on a persistent database.

## Hosting layout

- **Cloudflare Pages:** static Godot Web build.
- **Render Free Web Service:** ASP.NET Core API container.
- **Supabase Free:** PostgreSQL database for users, sessions, runs and leaderboard data.
- **Firebase Authentication:** email/password identity and email verification remain with Firebase.

The Render container filesystem is not used for player data. The API stores data in Supabase PostgreSQL so a Render restart or free-instance sleep does not erase the database.

## 1. Create the Supabase database

1. Create a Supabase project and select a nearby region where available.
2. In the project dashboard, open **Connect** and choose **Session pooler**.
3. Copy its PostgreSQL connection URI. The username normally includes the project reference.
4. Keep the URI private. It contains the database password; do not add it to GitHub or the Godot client.

The API accepts the PostgreSQL URI through the server-only `DATABASE_URL` environment variable. Use the session-pooler endpoint and port shown by Supabase.

## 2. Deploy the API to Render

1. Connect the GitHub repository to Render.
2. Create a **Blueprint** from the repository root. Render reads `render.yaml`.
3. Set the following secrets/environment variables on the service:
   - `DATABASE_URL`: the Supabase session-pooler URI.
   - `FIREBASE_API_KEY`: Firebase Web API key.
   - `ADMIN_EMAILS`: optional comma-separated allowlist of administrator email addresses.
4. Deploy and wait for the `/health` check to pass.
5. Copy the service's public HTTPS URL.

The free web service can sleep when idle and the first request after sleep can take time to wake it. Do not store SQLite files or other persistent player data on its local filesystem.

## 3. Deploy the game to Cloudflare Pages

1. Connect this GitHub repository to Cloudflare Pages.
2. Use the branch containing the approved project version.
3. Set the build command to `bash deploy/export_web.sh`.
4. Set the build output directory to `web`.
5. Add the build environment variable `GAME_API_BASE_URL` with the Render API's public HTTPS URL.
6. Deploy. The build script downloads Godot 4.7.2 Standard and its Web export templates, writes a temporary API URL config, imports the project and exports the Web preset.
7. Copy the final `pages.dev` origin.

After the first Pages deployment, update Render's `ALLOWED_ORIGINS` to the exact Pages origin, without a trailing slash, and redeploy the API.

## 4. Firebase configuration

Keep the existing Firebase project and Email/Password provider. Add the public Pages URL to the Firebase Authentication authorised domains if Firebase requires it for the configured authentication flow. Set the Firebase Web API key only as the Render environment variable; never place private service credentials in the Godot project.

## 5. Verify the live game

- Open the Pages URL in a private/incognito browser window.
- Confirm the game loads and `/health` reports the API as healthy with PostgreSQL.
- Register a test account and complete the Firebase verification email.
- Log out and log back in; check session restoration.
- Complete a run and confirm the score appears on the leaderboard.
- Test the admin endpoints with an allowlisted admin account and confirm ordinary player accounts receive HTTP 403.

## Important data migration note

The hosted PostgreSQL database starts empty. Existing records in the local SQLite database are not copied automatically. Existing Firebase identities may need to register again to create their player rows in the new database. Do not delete the local database until you have separately exported and verified any data you need to keep.

## Free-tier limitations

Free hosting is suitable for a student demonstration, not a production service with uptime guarantees. Render's free API can sleep while idle; Supabase Free has quotas and may pause inactive projects. Check provider dashboards for the current limits before submitting or demonstrating the hosted game.
