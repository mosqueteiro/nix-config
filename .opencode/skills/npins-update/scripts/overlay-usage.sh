#!/usr/bin/env bash
# Map which scopes (nixos vs homeManager) consume each overlay-defined package.
# An audit aid for aspect-placement decisions (den's #694 user-aspects
# migration): "redundant on the host" says nothing about "needed by the user" —
# each scope's block must be checked for consumers in that scope.
#
# Usage: overlay-usage.sh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
MODULES="$REPO_ROOT/modules"

# Discover overlay-defined attribute names (X = final.callPackage ... / stable = import ...)
attrs=$(grep -rhoE '^\s+[a-zA-Z0-9_-]+ = (final\.callPackage|import)' "$MODULES" --include="*.nix" \
  | sed 's/=.*//; s/ //g' | sort -u)

[ -n "$attrs" ] || { echo "no overlay attributes found under $MODULES"; exit 0; }

for attr in $attrs; do
  echo "=== pkgs.$attr"
  found=0
  # find references and classify by the nearest preceding scope marker;
  # \b treats '-' as a word boundary, so pkgs.mojo would also match
  # pkgs.mojo-source — require a non-[-\w] terminator instead
  while IFS= read -r hit; do
    file="${hit%%:*}"; line="${hit#*:}"; line="${line%%:*}"
    # skip pure comment lines
    first=$(sed -n "${line}p" "$file" | sed 's/^[[:space:]]*//' | cut -c1)
    [ "$first" = "#" ] && continue
    # only marker-shaped lines set scope anchors (comments would misclassify)
    scope=$(awk -v target="$line" '
      /^\s*homeManager\s*=/ { hm=NR }
      /^\s*nixos\s*=/       { nx=NR }
      NR == target { if (hm > nx) print "homeManager"; else if (nx > hm) print "nixos"; else print "unknown"; exit }
    ' "$file")
    printf '  %-14s %s:%s\n' "[$scope]" "${file#$MODULES/}" "$line"
    found=1
  done < <(grep -rnE "pkgs\.${attr}([^a-zA-Z0-9_-]|\$)" "$MODULES" --include="*.nix" | grep -v "callPackage" || true)
  if [ $found -eq 0 ]; then
    echo "  (no consumers found)"
  fi
done
exit 0
