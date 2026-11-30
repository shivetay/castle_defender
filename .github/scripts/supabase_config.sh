#!/usr/bin/env bash
# Zapisuje config/supabase.json ze zmiennych repozytorium SUPABASE_URL i SUPABASE_PUBLISHABLE_KEY
# oraz opcjonalnej GOOGLE_WEB_CLIENT_ID (#292, logowanie Google). Wszystkie są publiczne z założenia
# (trafiają do APK/AAB); klucza serwera ani sekretu klienta OAuth tu nie ma.
# Opcjonalna SUPABASE_ENV (staging | production, #514) trafia do pola "env": po nim gra pozna build stagingu.
set -euo pipefail

if [ -z "${SUPABASE_URL:-}" ] || [ -z "${SUPABASE_PUBLISHABLE_KEY:-}" ]; then
	echo "Brak zmiennych SUPABASE_URL/SUPABASE_PUBLISHABLE_KEY: gra działa offline"
	exit 0
fi
case "$SUPABASE_PUBLISHABLE_KEY" in
	sb_publishable_*) ;;
	*) echo "::error::SUPABASE_PUBLISHABLE_KEY musi zaczynać się od sb_publishable_"; exit 1 ;;
esac
case "$SUPABASE_URL" in
	https://*) ;;
	*) echo "::error::SUPABASE_URL musi zaczynać się od https://"; exit 1 ;;
esac
case "${GOOGLE_WEB_CLIENT_ID:-}" in
	"") echo "Brak GOOGLE_WEB_CLIENT_ID: gra bez logowania Google" ;;
	*.apps.googleusercontent.com) ;;
	*) echo "::error::GOOGLE_WEB_CLIENT_ID musi kończyć się na .apps.googleusercontent.com"; exit 1 ;;
esac
python3 -c 'import json, os; json.dump({"url": os.environ["SUPABASE_URL"], "publishable_key": os.environ["SUPABASE_PUBLISHABLE_KEY"], "google_web_client_id": os.environ.get("GOOGLE_WEB_CLIENT_ID", ""), "env": os.environ.get("SUPABASE_ENV", "")}, open("config/supabase.json", "w"))'
echo "Zapisano config/supabase.json"
