#!/usr/bin/env bash
# Instaluje Supabase CLI (Linux x86_64) z oficjalnego wydania na GitHubie do $BIN_DIR (ADR 0124).
# Wersja i suma SHA-256 są przypięte: przy zmianie wersji weź sumę z checksums.txt z wydania
# https://github.com/supabase/cli/releases (wiersz supabase_<wersja>_linux_amd64.tar.gz).
# Bez akcji z Marketplace: workflow `deploy-supabase.yml` woła tylko ten skrypt.
set -euo pipefail

VERSION="3.2.0"
SHA256="fb88b175a817563505be02c60872060bcb8d5c869a1aa5656eaeb085d4a2f1e4"

BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"
TARBALL="supabase_${VERSION}_linux_amd64.tar.gz"
URL="https://github.com/supabase/cli/releases/download/v${VERSION}/${TARBALL}"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

curl -fsSL --retry 3 -o "$work/$TARBALL" "$URL"
echo "$SHA256  $work/$TARBALL" | sha256sum --check
tar -xzf "$work/$TARBALL" -C "$work" supabase
mkdir -p "$BIN_DIR"
install -m 0755 "$work/supabase" "$BIN_DIR/supabase"
"$BIN_DIR/supabase" --version
