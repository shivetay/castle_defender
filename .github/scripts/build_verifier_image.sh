#!/usr/bin/env bash
# Buduje obraz workera weryfikacji (server/verifier/Dockerfile) z podanymi tagami i robi smoke
# w tych samych warunkach co docker-compose.yml (system plików tylko do odczytu, zapis w tmpfs).
# Użycie: bash .github/scripts/build_verifier_image.sh <obraz:tag> [<obraz:tag> …]
# Workflow „Obraz weryfikatora” wypycha potem te tagi do GHCR; lokalnie wystarczy jeden tag.
set -euo pipefail

if [ "$#" -lt 1 ]; then
	echo "użycie: $0 <obraz:tag> [<obraz:tag> …]" >&2
	exit 2
fi

root="$(cd "$(dirname "$0")/../.." && pwd)"
tags=()
for t in "$@"; do
	tags+=(-t "$t")
done

labels=()
if [ -n "${GITHUB_REPOSITORY:-}" ]; then
	labels+=(--label "org.opencontainers.image.source=${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}")
	labels+=(--label "org.opencontainers.image.revision=${GITHUB_SHA}")
fi
labels+=(--label "org.opencontainers.image.description=Castle Defender: worker weryfikacji bitew PvP (Godot headless)")

docker build "${labels[@]}" "${tags[@]}" -f "$root/server/verifier/Dockerfile" "$root/server/verifier"

# Smoke jak w compose: read_only + tmpfs, HOME w tmpfs (Godot pisze tam logi).
docker run --rm --read-only \
	--tmpfs /tmp/verifier:uid=10001,gid=10001,mode=1777,size=256m \
	-e HOME=/tmp/verifier -e XDG_CACHE_HOME=/tmp/verifier/.cache -e TMPDIR=/tmp/verifier \
	"$1" smoke
