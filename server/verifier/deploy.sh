#!/usr/bin/env bash
# Deploys a verification pack to the worker on the VPS (ADR 0191).
# Called over SSH by .github/workflows/deploy-verifier.yml. The key of each GitHub environment is
# restricted in /root/.ssh/authorized_keys to this script with a fixed target, so it opens no shell:
#
#   restrict,command="/root/castle_defender/server/verifier/deploy.sh production" ssh-ed25519 AAAA… github-production
#   restrict,command="/root/castle_defender/server/verifier/deploy.sh test" ssh-ed25519 AAAA… github-test
#
# Requests (SSH_ORIGINAL_COMMAND), also usable by hand as root:
#   deploy.sh production 0.24.0              # pack comes from the GitHub Release v0.24.0
#   deploy.sh test 0.24.0 <sha256> < pack    # pack comes on stdin (no tag yet before a release)
#
# The output goes to a public Actions log: never print .env, the database URL or worker logs.
set -euo pipefail

PROD_DIR="${PROD_DIR:-/root/castle_defender}"
TEST_DIR="${TEST_DIR:-/root/castle_defender_test}"
LOCK_DIR="${LOCK_DIR:-/run/lock}"
START_WAIT_S="${START_WAIT_S:-15}"
RELEASES="https://github.com/shivetay/castle_defender/releases/download"
TEST_DURATION="2h"
MAX_PACK_BYTES=$((64 * 1024 * 1024))

die() { echo "deploy: $*" >&2; exit 1; }

# "0.24.0" -> 2400, as version/code in tools/version.py.
sim_of() {
	[[ "$1" =~ ^(0|[1-9][0-9]{0,2})\.(0|[1-9][0-9]?)\.(0|[1-9][0-9]?)$ ]] || return 1
	echo $((BASH_REMATCH[1] * 10000 + BASH_REMATCH[2] * 100 + BASH_REMATCH[3]))
}

check_sha() {  # check_sha <file> <sha256>
	[[ "$2" =~ ^[0-9a-f]{64}$ ]] || die "zła suma SHA-256"
	[[ "$(sha256sum < "$1" | cut -d' ' -f1)" == "$2" ]] || die "suma SHA-256 packa się nie zgadza"
}

# Runs the new pack in a throwaway container before it replaces anything. No database URL inside.
verify_pack() {  # verify_pack <staging dir> <sim>   (uses compose)
	compose run --rm -T -v "$1:/staging:ro" -e PACKS_DIR=/staging -e SIM_VERSION="$2" \
		-e VERIFIER_DATABASE_URL= verifier verify-pack </dev/null >/dev/null 2>&1 \
		|| die "verify-pack nie przeszedł, worker bez zmian"
	echo "verify-pack OK: sim_version=$2"
}

install_pack() {  # install_pack <staging dir> <verifier dir> <sim>
	local name="verify_$3.pck" file
	# Old packs stay: attacks of older clients still use them. mv is atomic for the running worker.
	for file in "$name" "$name.sha256"; do
		install -m 644 "$1/$file" "$2/packs/.$file.new"
		mv -f "$2/packs/.$file.new" "$2/packs/$file"
	done
	if grep -q '^SIM_VERSION=' "$2/.env"; then
		sed -i "s/^SIM_VERSION=.*/SIM_VERSION=$3/" "$2/.env"
	else
		printf '\nSIM_VERSION=%s\n' "$3" >> "$2/.env"
	fi
}

# The worker must connect to the database and stay up (a failed login exits and restarts).
check_worker() {  # uses compose
	local id state
	sleep "$START_WAIT_S"
	id="$(compose ps -q verifier)"
	[[ -n "$id" ]] || die "worker nie wstał (logi na VPS: docker compose logs verifier)"
	state="$(docker inspect -f '{{.State.Running}} {{.RestartCount}}' "$id")"
	[[ "$state" == "true 0" ]] || die "worker nie działa stabilnie ($state), logi są na VPS"
	# grep -c reads to the end: with -q docker could die of SIGPIPE and fail the pipeline.
	docker logs "$id" 2>&1 | grep -c 'worker start' >/dev/null || die "worker nie połączył się z bazą, logi są na VPS"
	echo "Worker działa."
}

deploy_production() {  # deploy_production <version> <sim> <staging dir>
	local vdir="$PROD_DIR/server/verifier" name="verify_$2.pck" url="$RELEASES/v$1" file
	compose() { docker compose --project-directory "$vdir" -f "$vdir/docker-compose.yml" "$@"; }

	grep -qx 'VERIFIER_COMMAND=worker' "$vdir/.env" || die "VERIFIER_COMMAND w .env produkcji to nie worker"

	for file in "$name" "$name.sha256"; do
		curl -fsSL --proto '=https' --retry 3 --max-time 120 --max-filesize "$MAX_PACK_BYTES" \
			-o "$3/$file" "$url/$file" || die "brak $file w GitHub Release v$1"
	done
	check_sha "$3/$name" "$(head -c 64 "$3/$name.sha256")"

	[[ "$(git -C "$PROD_DIR" symbolic-ref --short -q HEAD)" == "main" ]] || die "checkout produkcji nie jest na main"
	git -C "$PROD_DIR" fetch -q origin main
	git -C "$PROD_DIR" merge -q --ff-only FETCH_HEAD
	echo "Kod: $(git -C "$PROD_DIR" log -1 --format='%h %s')"

	# The layer cache makes this a no-op unless the image files changed.
	compose build -q </dev/null
	verify_pack "$3" "$2"
	install_pack "$3" "$vdir" "$2"
	compose up -d --force-recreate </dev/null
	check_worker
}

deploy_test() {  # deploy_test <sim> <staging dir> <sha256>
	local vdir="$TEST_DIR/server/verifier" name="verify_$1.pck"
	compose() { docker compose --project-directory "$vdir" -f "$vdir/docker-compose.test.yml" "$@"; }

	[[ -f "$vdir/.env" ]] || die "brak środowiska testowego (test-env init)"
	head -c $((MAX_PACK_BYTES + 1)) > "$2/$name"
	[[ "$(wc -c < "$2/$name")" -le "$MAX_PACK_BYTES" ]] || die "pack jest za duży"
	check_sha "$2/$name" "$3"
	echo "$3  $name" > "$2/$name.sha256"

	verify_pack "$2" "$1"
	install_pack "$2" "$vdir" "$1"
	# Refuses a production database URL, updates the test checkout to main and sets the stop timer.
	"$PROD_DIR/server/verifier/test-env.sh" up "$TEST_DURATION" </dev/null
	check_worker
}

main() {
	local target="${1:-}" request sim staging
	[[ $# -gt 0 ]] && shift
	# Under a forced command the request of the SSH client is only data, read here as plain words.
	request="${SSH_ORIGINAL_COMMAND-$*}"
	[[ "$request" =~ ^([0-9.]{5,9})(\ ([0-9a-f]{64}))?$ ]] || die "złe żądanie (wersja X.Y.Z, dla testu także SHA-256)"
	local version="${BASH_REMATCH[1]}" sha="${BASH_REMATCH[3]:-}"
	sim="$(sim_of "$version")" || die "zła wersja (X.Y.Z)"

	exec 9>"$LOCK_DIR/castle-verifier-deploy.lock"
	flock -n 9 || die "inne wdrożenie trwa"

	staging="$(mktemp -d)"
	# shellcheck disable=SC2064
	trap "rm -rf '$staging'" EXIT
	chmod 755 "$staging"  # the container reads it as uid 10001

	case "$target" in
		production) deploy_production "$version" "$sim" "$staging" ;;
		test) [[ -n "$sha" ]] || die "test wymaga SHA-256 packa"; deploy_test "$sim" "$staging" "$sha" ;;
		*) die "cel: production albo test" ;;
	esac
	echo "Wdrożone: $target, wersja $version, sim_version=$sim"
}

# One line: `git merge` may replace this file while bash is still reading it.
main "$@"; exit
