#!/usr/bin/env bash
# Testy logiki równolegle: kilka procesów Godota bierze z kolejki paczki plików tests/test_*.gd
# (run_tests.gd -- test_a test_b ...). Kolejka zamiast stałego podziału, bo kilka plików (bitwy,
# seedy mapy) trwa po kilkadziesiąt sekund i przy stałym podziale jeden proces zostawałby w tyle.
# Każda paczka ma własny katalog user:// (XDG_DATA_HOME na Linuksie), żeby testy zapisu nie
# wchodziły sobie w drogę. Na macOS i Windows tej izolacji nie ma; tam pomaga TEST_JOBS=1.
#   GODOT=godot TEST_JOBS=4 TEST_BATCH=6 bash .github/scripts/run_tests_parallel.sh
# TEST_SHARD=k/n (np. 2/3) bierze tylko k-tą z n części kolejki: CI dzieli testy na n maszyn.
# Podział jest wężykiem (1,2,3,3,2,1,...), więc najcięższe pliki z początku kolejki trafiają
# na różne maszyny, a każda dostaje podobną liczbę paczek.
# Kod wyjścia 1, gdy którakolwiek paczka ma nieudany test, nie dobiegła końca albo nic nie znalazła.
set -uo pipefail

GODOT="${GODOT:-godot}"
LOG_DIR="${LOG_DIR:-build/logs}"
JOBS="${TEST_JOBS:-$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 2)}"
BATCH="${TEST_BATCH:-6}"
# Limit jednej paczki; całość ogranicza jeszcze timeout w run_checks.sh.
BATCH_TIMEOUT="${TEST_BATCH_TIMEOUT:-600}"
SHARD="${TEST_SHARD:-1/1}"
shard_k="${SHARD%/*}"
shard_n="${SHARD#*/}"
if ! [[ "$shard_k" =~ ^[0-9]+$ && "$shard_n" =~ ^[0-9]+$ ]] || ((shard_k < 1 || shard_k > shard_n)); then
	echo "Zły TEST_SHARD=$SHARD (oczekiwane k/n, 1 ≤ k ≤ n)" >&2
	exit 1
fi
cd "$(dirname "$0")/../.."

out="$LOG_DIR/tests"
rm -rf "$out"
mkdir -p "$out"
# Ścieżka bezwzględna: Godot ignoruje względny XDG_DATA_HOME i wraca do wspólnego ~/.local/share.
out="$(cd "$out" && pwd)"

# Najcięższe pliki idą na początek kolejki, każdy we własnej paczce, żeby nie trafiły razem
# do jednego procesu ani na koniec jako ogon. Lista tylko porządkuje kolejkę: plik spoza niej
# i tak się uruchomi, a nieistniejący jest pomijany. Jedna linia kolejki to jedna paczka.
heavy=(test_age_balance test_world_seed test_castle_doctrine test_attack_waves test_bot_roster
	test_verify_job test_ruler_perks test_bot_verify test_pve test_replay)
queue=()
for name in "${heavy[@]}"; do
	[[ -f "tests/$name.gd" ]] && queue+=("$name")
done
count=${#queue[@]}
batch=()
for path in tests/test_*.gd; do
	name="$(basename "$path" .gd)"
	[[ "$name" == "test_case" ]] && continue
	[[ " ${heavy[*]} " == *" $name "* ]] && continue
	batch+=("$name")
	count=$((count + 1))
	if ((${#batch[@]} >= BATCH)); then
		queue+=("${batch[*]}")
		batch=()
	fi
done
((${#batch[@]} > 0)) && queue+=("${batch[*]}")
all=${#queue[@]}
if ((shard_n > 1)); then
	mine=()
	for i in "${!queue[@]}"; do
		round=$((i / shard_n))
		pos=$((i % shard_n))
		((round % 2 == 1)) && pos=$((shard_n - 1 - pos))
		((pos + 1 == shard_k)) && mine+=("${queue[$i]}")
	done
	queue=("${mine[@]}")
fi
echo "Plików testów: $count, paczek: $all, ta maszyna ($SHARD): ${#queue[@]} paczek, procesów: $JOBS"

export GODOT out BATCH_TIMEOUT
# shellcheck disable=SC2016
printf '%s\n' "${queue[@]}" | xargs -P "$JOBS" -L 1 bash -c '
	id="$1"
	data="$out/data/$id"
	mkdir -p "$data"
	start=$SECONDS
	XDG_DATA_HOME="$data" timeout "$BATCH_TIMEOUT" "$GODOT" --headless --path . \
		--script res://tests/run_tests.gd -- "$@" >"$out/$id.log" 2>&1
	echo $? >"$out/$id.rc"
	echo "$((SECONDS - start)) s  $*" >"$out/$id.time"
' _
rm -rf "$out/data"

passed=0
failed=0
status=0
for log in "$out"/*.log; do
	id="$(basename "$log" .log)"
	cat "$log"
	rc="$(cat "$out/$id.rc" 2>/dev/null || echo brak)"
	summary="$(grep -E "^Testy: [0-9]+ zaliczone, [0-9]+ nieudane" "$log" | tail -1)"
	if [[ -z "$summary" ]]; then
		echo "FAIL paczka od $id: proces nie dobiegł końca (kod $rc), log $log" >&2
		status=1
		continue
	fi
	read -r p f < <(sed -E "s/^Testy: ([0-9]+) zaliczone, ([0-9]+) nieudane.*/\1 \2/" <<<"$summary")
	passed=$((passed + p))
	failed=$((failed + f))
	if [[ "$rc" != "0" ]]; then
		status=1
	fi
done

echo "Najdłuższe paczki (do strojenia listy heavy):"
cat "$out"/*.time | sort -rn | head -8
echo "Razem: $passed zaliczone, $failed nieudane"
if ((failed > 0 || passed == 0)); then
	status=1
fi
exit $status
