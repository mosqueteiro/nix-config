#!/usr/bin/env bash
# Readiness gate before presenting/running `sudo nixos-rebuild switch`.
# Verifies: clean git tree (the commit checkpoint exists) and shows which
# toplevel a switch would apply, compared to the running system.
#
# Usage: ready-to-switch.sh     exit 1 = do NOT switch yet
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
cd "$REPO_ROOT"

# 1. clean tree — the commit checkpoint must exist before switching
if [ -n "$(git status --porcelain)" ]; then
  echo "FAIL  git tree is dirty — commit the cycle first (validated checkpoint):"
  git status --short | sed 's/^/        /'
  echo
  echo "NOT ready to switch."
  exit 1
fi
echo "PASS  git tree clean ($(git log --oneline -1 | cut -c1-60))"

# 2. toplevel evaluation: what a switch would apply
target=$(nix eval --file . nixosConfigurations.frameworkDesktop.config.system.build.toplevel --raw 2>/dev/null) || {
  echo "FAIL  toplevel evaluation failed"; exit 1
}
current=$(readlink /run/current-system 2>/dev/null || echo "unknown")
if [ "$target" = "$current" ]; then
  echo "PASS  toplevel == running system (provenance-only switch):"
else
  echo "INFO  toplevel differs from running system (real switch):"
fi
echo "        target:  $(basename "$target")"
echo "        current: $(basename "$current")"
echo
echo "Ready to switch."
