#!/usr/bin/env bash
#
# Guard against toolchain version drift.
#
# The supported Go and TinyGo versions live in .tool-versions. CI, setup.sh
# and every go.mod must agree with it.
#
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

tool_versions=".tool-versions"
if [ ! -f "$tool_versions" ]; then
  echo "::error file=$tool_versions::missing; it is the single source of truth for Go and TinyGo versions"
  exit 1
fi

go_version="$(awk '$1 == "golang" { print $2; exit }' "$tool_versions")"
tinygo_version="$(awk '$1 == "tinygo" { print $2; exit }' "$tool_versions")"

if [ -z "$go_version" ]; then
  echo "::error file=$tool_versions::no 'golang <version>' entry"
  exit 1
fi
if [ -z "$tinygo_version" ]; then
  echo "::error file=$tool_versions::no 'tinygo <version>' entry"
  exit 1
fi

status=0

while IFS= read -r mod; do
  declared="$(awk '$1 == "go" { print $2; exit }' "$mod")"
  if [ "$declared" != "$go_version" ]; then
    echo "::error file=$mod::go directive '$declared' does not match pinned Go $go_version from $tool_versions"
    status=1
  fi
done < <(find . -name go.mod -not -path './.git/*' | sort)

if ! grep -qF "Go $go_version" README.md; then
  echo "::error file=README.md::must state Go $go_version"
  status=1
fi
if ! grep -qF "TinyGo $tinygo_version" README.md; then
  echo "::error file=README.md::must state TinyGo $tinygo_version"
  status=1
fi

# setup.sh must read the TinyGo version rather than hardcode it.
if grep -nE 'TINYGO_VERSION="[0-9]+\.[0-9]+\.[0-9]+"' setup.sh >/dev/null; then
  echo "::error file=setup.sh::hardcoded TINYGO_VERSION; read it from $tool_versions"
  status=1
fi

# CI must consume the pinned values, never hardcode its own copy.
if grep -nE "go-version:[[:space:]]*'?[0-9]+\.[0-9]+" .github/workflows/ci.yml >/dev/null; then
  echo "::error file=.github/workflows/ci.yml::hardcoded go-version; use the value read from $tool_versions"
  status=1
fi

if [ "$status" -ne 0 ]; then
  echo "Toolchain version check failed."
  exit "$status"
fi

echo "Toolchain versions are consistent: Go $go_version, TinyGo $tinygo_version."
