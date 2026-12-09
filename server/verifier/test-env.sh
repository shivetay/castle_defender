#!/usr/bin/env bash
# Test verifier on the VPS (ADR 0124): start on demand, stop automatically.
#
#   test-env init                       # clone the test checkout, create .env (chmod 600)
#   test-env up [czas] [--branch B]     # czas: 30m, 2h (default 2h, max 8h); B default main
#   test-env down                       # stop and remove the test container, cancel the timer
#   test-env status                     # container, timer, checked-out commit
#   test-env logs [docker compose logs args]
#
# Install once (as root): ln -sf /root/castle_defender/server/verifier/test-env.sh /usr/local/bin/test-env
# Run it from the production checkout (main): `up --branch` switches the TEST checkout, never this file.
set -euo pipefail

TEST_DIR="${TEST_DIR:-/root/castle_defender_test}"
PROD_DIR="${PROD_DIR:-/root/castle_defender}"
# Production Supabase project (castle_defender). The test .env must never point at it.
PROD_REF="wabeqpqrllwolhsceycd"
STOP_UNIT="verifier-test-stop"
DEFAULT_DURATION="2h"
MAX_MINUTES=480

VDIR="$TEST_DIR/server/verifier"
SELF="$(readlink -f "${BASH_SOURCE[0]}")"

die() { echo "test-env: $*" >&2; exit 1; }

compose() { docker compose -f "$VDIR/docker-compose.test.yml" --project-directory "$VDIR" "$@"; }

# "30m" / "2h" / "90" (minutes) -> minutes, within 1..MAX_MINUTES.
to_minutes() {
	local d="$1" n
	case "$d" in
		*h) n="${d%h}"; [[ "$n" =~ ^[0-9]+$ ]] || return 1; echo $((n * 60)) ;;
		*m) n="${d%m}"; [[ "$n" =~ ^[0-9]+$ ]] || return 1; echo "$n" ;;
		*) [[ "$d" =~ ^[0-9]+$ ]] || return 1; echo "$d" ;;
	esac
}

check_env() {
	local env="$VDIR/.env" url perms
	[[ -f "$env" ]] || die "brak $env (test-env init, potem uzupełnij VERIFIER_DATABASE_URL)"
	perms="$(stat -c '%a' "$env")"
	[[ "$perms" == "600" ]] || die "$env ma prawa $perms, wymagane 600 (chmod 600)"
	url="$(grep -E '^VERIFIER_DATABASE_URL=' "$env" | tail -1 | cut -d= -f2-)"
	[[ -n "$url" ]] || die "VERIFIER_DATABASE_URL w $env jest pusty"
	# Never print the URL. Only the decision.
	if [[ "$url" == *"$PROD_REF"* ]]; then
		die "VERIFIER_DATABASE_URL wskazuje projekt produkcyjny ($PROD_REF); test używa tylko bazy testowej"
	fi
}

cancel_timer() {
	systemctl stop "$STOP_UNIT.timer" >/dev/null 2>&1 || true
	systemctl reset-failed "$STOP_UNIT.service" "$STOP_UNIT.timer" >/dev/null 2>&1 || true
}

cmd_init() {
	[[ "$TEST_DIR" != "$PROD_DIR" ]] || die "TEST_DIR nie może być katalogiem produkcji"
	if [[ ! -d "$TEST_DIR/.git" ]]; then
		git clone -q "$(git -C "$PROD_DIR" remote get-url origin)" "$TEST_DIR"
	fi
	if [[ ! -f "$VDIR/.env" ]]; then
		(umask 077 && sed -e 's/^WORKER_ID=.*/WORKER_ID=vps-test/' \
			-e 's/^VERIFIER_COMMAND=.*/VERIFIER_COMMAND=worker/' "$VDIR/env.example" > "$VDIR/.env")
		chmod 600 "$VDIR/.env"
	fi
	echo "Gotowe: $TEST_DIR"
	echo "Uzupełnij w $VDIR/.env: VERIFIER_DATABASE_URL (pooler projektu TESTOWEGO) i SIM_VERSION."
	echo "Packi verify_<n>.pck (+ .sha256) kopiuj do $VDIR/packs/."
}

cmd_up() {
	local duration="$DEFAULT_DURATION" branch="main" minutes
	while [[ $# -gt 0 ]]; do
		case "$1" in
			--branch) [[ $# -ge 2 ]] || die "--branch wymaga nazwy"; branch="$2"; shift 2 ;;
			-*) die "nieznana opcja $1" ;;
			*) duration="$1"; shift ;;
		esac
	done
	minutes="$(to_minutes "$duration")" || die "zły czas: $duration (np. 30m, 2h)"
	(( minutes >= 1 && minutes <= MAX_MINUTES )) || die "czas od 1 min do $((MAX_MINUTES / 60)) h"
	[[ "$branch" =~ ^[A-Za-z0-9._/-]{1,100}$ && "$branch" != -* ]] || die "zła nazwa gałęzi: $branch"
	[[ -d "$TEST_DIR/.git" ]] || die "brak $TEST_DIR (najpierw test-env init)"

	git -C "$TEST_DIR" fetch -q origin "$branch"
	git -C "$TEST_DIR" checkout -q --detach FETCH_HEAD
	check_env

	compose build -q
	compose up -d --force-recreate

	cancel_timer
	systemd-run --quiet --unit="$STOP_UNIT" --on-active="${minutes}m" \
		--timer-property=AccuracySec=1min "$SELF" down
	echo "Test działa: $(git -C "$TEST_DIR" log -1 --format='%h %s')"
	echo "Wyłączy się sam o $(date -d "+${minutes} min" '+%H:%M %Z') (test-env down wcześniej)."
}

cmd_down() {
	if [[ -f "$VDIR/docker-compose.test.yml" ]]; then
		compose down --remove-orphans
	fi
	cancel_timer
	echo "Test zatrzymany."
}

cmd_status() {
	[[ -d "$TEST_DIR/.git" ]] || { echo "Brak $TEST_DIR (test-env init)."; return 0; }
	echo "Kod: $(git -C "$TEST_DIR" log -1 --format='%h %s')"
	compose ps
	systemctl list-timers "$STOP_UNIT.timer" --no-pager 2>/dev/null | head -2 || true
}

main() {
	local cmd="${1:-}"
	[[ $# -gt 0 ]] && shift
	case "$cmd" in
		init) cmd_init ;;
		up) cmd_up "$@" ;;
		down) cmd_down ;;
		status) cmd_status ;;
		logs) compose logs "${@:---tail=50}" ;;
		*) sed -n '2,10p' "$SELF" | sed 's/^# \{0,1\}//'; exit 2 ;;
	esac
}

main "$@"
