#!/usr/bin/env bash
# Osłona workera stagingu (#514): uruchamia ją systemd (ExecStartPre) i właścicielka przed `docker compose up`.
# Odmawia, gdy .env wskazuje projekt prod, ma zły WORKER_ID albo za szerokie uprawnienia pliku.
# Nie wypisuje adresu ani hasła.
set -euo pipefail
cd "$(dirname "$0")"

PROD_REF="wabeqpqrllwolhsceycd"
STAGING_REF="rppidrelebcsswhkupml"
die() { echo "check_env: $*" >&2; exit 1; }

[[ -f .env ]] || die "brak .env (cp env.example .env && chmod 600 .env)"
perm=$(stat -c '%a' .env)
[[ "$perm" == "600" || "$perm" == "400" ]] || die ".env ma uprawnienia $perm, ustaw chmod 600"

value() { sed -n "s/^$1=//p" .env | tail -n1 | tr -d '"'"'"; }
url=$(value VERIFIER_DATABASE_URL)
worker=$(value WORKER_ID)
command=$(value VERIFIER_COMMAND)

[[ "$url" != *"$PROD_REF"* ]] || die "VERIFIER_DATABASE_URL wskazuje PROD ($PROD_REF): odmowa startu"
[[ "${worker:-vps-staging-1}" == vps-staging-* ]] || die "WORKER_ID musi zaczynać się od vps-staging-"
if [[ "${command:-smoke}" == worker* ]]; then
	[[ -n "$url" ]] || die "VERIFIER_COMMAND=worker bez VERIFIER_DATABASE_URL"
	[[ "$url" == *"$STAGING_REF"* ]] || die "VERIFIER_DATABASE_URL nie wskazuje stagingu ($STAGING_REF)"
	[[ "$url" == *"verifier.$STAGING_REF"* ]] || die "użytkownik w adresie musi być verifier.$STAGING_REF (nie postgres)"
fi
echo "check_env: OK (staging, tryb ${command:-smoke}, worker ${worker:-vps-staging-1})"
