#!/usr/bin/env bash
# Tests, builds and uploads Hearthfront to Roblox as a new Saved version of the place.
#
# Usage:  scripts/upload.sh
#
# The Open Cloud API key never appears in this repo or in this script. The cloud
# workspace's network proxy adds it to requests for apis.roblox.com, which is why
# the header below says "proxy-injected".
#
# Uploading replaces the whole place. Anything changed by hand in Studio is
# overwritten, on purpose: the code in this repo is the single source of truth.
set -euo pipefail
cd "$(dirname "$0")/.."

if [ ! -f scripts/place.env ]; then
	echo "scripts/place.env is missing" >&2
	exit 1
fi
# shellcheck source=/dev/null
source scripts/place.env

if ! [[ "${UNIVERSE_ID:-}" =~ ^[0-9]+$ ]] || ! [[ "${PLACE_ID:-}" =~ ^[0-9]+$ ]]; then
	echo "UNIVERSE_ID and PLACE_ID in scripts/place.env must both be numbers" >&2
	exit 1
fi

echo "== Running tests"
lune run tests/run

echo "== Linting"
selene --allow-warnings src tests

echo "== Building place"
mkdir -p build
rojo build default.project.json -o build/Hearthfront.rbxlx

echo "== Uploading to place $PLACE_ID"
response=$(curl -sS --fail-with-body -X POST \
	"https://apis.roblox.com/universes/v1/$UNIVERSE_ID/places/$PLACE_ID/versions?versionType=Saved" \
	-H "x-api-key: proxy-injected" \
	-H "Content-Type: application/xml" \
	--data-binary @build/Hearthfront.rbxlx) || {
	echo "Upload failed: ${response:-no reply}" >&2
	exit 1
}

version=$(printf '%s' "$response" | sed -n 's/.*"versionNumber"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p')
if [ -z "$version" ]; then
	echo "Upload reply had no versionNumber: $response" >&2
	exit 1
fi
echo "Uploaded version $version"
