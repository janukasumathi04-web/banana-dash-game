#!/usr/bin/env sh
set -eu
cd "$(dirname "$0")"
if [ ! -f .env ]; then cp .env.example .env; fi
set -a
. ./.env
set +a
if [ -z "${FIREBASE_API_KEY:-}" ] || [ "$FIREBASE_API_KEY" = "your_firebase_web_api_key" ]; then
  echo "ERROR: Set FIREBASE_API_KEY in backend/BananaDash.Api/.env. See README.md."
  exit 1
fi
case "${DATABASE_URL:-}" in
  ""|*YOUR_PROJECT_REF*|*URL_ENCODED_PASSWORD*|*YOUR_POOLER_HOST*)
    echo "ERROR: Set DATABASE_URL to the Supabase PostgreSQL session-pooler URI in .env."
    exit 1
    ;;
esac
exec dotnet run --urls "${ASPNETCORE_URLS:-http://0.0.0.0:5080}"
