#!/usr/bin/env bash
# Build every local package in pkgs/ and assert the binary's reported
# version matches the derivation's declared version.
#
# Catches two failure classes seen 2026-12-10 (allium-tools):
#   - stale fetch artifacts / substituted FODs serving OLD source under a
#     NEW version (binary reports the old version despite the new name)
#   - version bumps that were never smoke-tested
#
# Usage: pkg-smoke.sh [package ...]     default: all pkgs/* dirs
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
PKGS_DIR="$REPO_ROOT/pkgs"

# Packages that cannot be built standalone (need host context, are very heavy,
# or their --version output doesn't carry the version). Skipped, not failed —
# revisit this list when a package's buildability changes.
skip=(mojo mojo-max)

# packages to check (default: every dir with a default.nix, minus skip list)
if [ $# -gt 0 ]; then
  packages=("$@")
else
  packages=()
  for d in "$PKGS_DIR"/*/; do
    name="$(basename "$d")"
    [ -f "$d/default.nix" ] || continue
    for s in "${skip[@]}"; do [ "$name" = "$s" ] && continue 2; done
    packages+=("$name")
  done
fi

build_expr() { # $1 = package dir name
  printf 'let pins = import %s; in (import pins.nixpkgs { overlays = [ (final: prev: { %s = final.callPackage %s/pkgs/%s { }; }) ]; }).%s' \
    "${REPO_ROOT}/npins" "$1" "${REPO_ROOT}" "$1" "$1"
}

declared_version() { # $1 = package dir
  grep -m1 -E '^\s*version\s*=' "$PKGS_DIR/$1/default.nix" | sed 's/[^"]*"\([^"]*\)".*/\1/'
}

fail=0
printf '%-14s %-12s %-12s %s\n' PACKAGE DERIVED BINARY-REPORTS RESULT
printf '%-14s %-12s %-12s %s\n' ------- ---------- --------------- ------

for s in "${skip[@]}"; do
  printf '%-14s %-12s %-12s %s\n' "$s" "-" "-" "SKIP (in skip list)"
done

for pkg in "${packages[@]}"; do
  declared=$(declared_version "$pkg")
  # an empty declared version would make the final grep match anything
  # (grep with an empty pattern matches every line) — fail loudly instead
  if [ -z "$declared" ]; then
    printf '%-14s %-12s %-12s %s\n' "$pkg" "MISSING" "-" "NO VERSION DECLARED"
    fail=1
    continue
  fi
  errlog=$(mktemp)
  out=$(nix-build -E "$(build_expr "$pkg")" 2>"$errlog") || {
    printf '%-14s %-12s %-12s %s\n' "$pkg" "$declared" "?" "BUILD FAILED (tail:)"
    tail -5 "$errlog" | sed 's/^/        /'
    rm -f "$errlog"
    fail=1
    continue
  }
  rm -f "$errlog"

  # find an executable to smoke-test (prefer mainProgram, fall back to bin/*)
  bin=""
  if [ -x "$out/bin" ]; then
    for f in "$out/bin"/*; do
      [ -x "$f" ] && bin="$f" && break
    done
  fi
  if [ -z "$bin" ]; then
    printf '%-14s %-12s %-12s %s\n' "$pkg" "$declared" "n/a" "NO BINARY (ok if lib)"
    continue
  fi

  reported=$("$bin" --version 2>/dev/null || "$bin" --help 2>/dev/null | head -1 || true)
  # -F: literal match (a version like "1.0" as a regex would match "1x0")
  if echo "$reported" | grep -qF -- "$declared"; then
    printf '%-14s %-12s %-12s %s\n' "$pkg" "$declared" "$(echo "$reported" | head -1 | cut -c1-40)" "PASS"
  else
    printf '%-14s %-12s %-12s %s\n' "$pkg" "$declared" "$(echo "$reported" | head -1 | cut -c1-40)" "VERSION MISMATCH (stale fetch?)"
    fail=1
  fi
done

exit $fail
