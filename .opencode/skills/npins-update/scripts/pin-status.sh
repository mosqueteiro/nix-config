#!/usr/bin/env bash
# Pin status: compare every npins pin against its upstream.
# Usage: pin-status.sh [--json]
# Exit 0 always (report tool); stale pins are visible in the output.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
SOURCES="$REPO_ROOT/npins/sources.json"
CHANNEL_BASE="https://channels.nixos.org"
pins_tmp=$(mktemp)
trap 'rm -f "$pins_tmp"' EXIT

status_line() { printf '%-28s %-9s %s\n' "$1" "$2" "$3"; }

echo "npins pin status ($(date -u +%Y-%m-%d))"
echo
status_line "PIN" "KIND" "STATUS"
status_line "---" "----" "------"

python3 - "$SOURCES" <<'PY' > "$pins_tmp" 2>/dev/null || { echo "ERROR: failed to parse $SOURCES — report would be empty, aborting" >&2; rm -f "$pins_tmp"; exit 1; }
import json, sys
src = json.load(open(sys.argv[1]))
pins = src.get("pins", src)
for name, p in pins.items():
    t = p.get("type")
    if t == "GitHub" or (t == "Git" and "repository" in p and p["repository"].get("type") == "GitHub"):
        repo = p["repository"]
        print(f"GITHUB\t{name}\t{repo['owner']}\t{repo['repo']}\t{p.get('branch','')}\t{p['revision']}")
    elif t == "Channel":
        url = p.get("url", "")
        snapshot = url.split("/")[-2] if url.endswith("nixexprs.tar.xz") else url.split("/")[-1]
        print(f"CHANNEL\t{name}\t{p.get('name','')}\t{snapshot}")
    else:
        print(f"UNKNOWN\t{name}\t{t}\t-")  # never silently drop a pin from the report
PY

while IFS=$'\t' read -r kind name a b branch rev; do
  case "$kind" in
    GITHUB)
      sleep 2  # stay under unauthenticated GitHub API rate limits
      owner="$a"; repo="$b"
      if [ "$branch" = "" ]; then branch="main"; fi
      head_sha=$(curl -sfL "https://api.github.com/repos/$owner/$repo/commits/$branch?per_page=1" \
        | python3 -c "import json,sys; c=json.load(sys.stdin); print(c['sha'], c['commit']['committer']['date'][:10])" 2>/dev/null || true)
      if [ -z "$head_sha" ]; then
        # one retry (a transient rate limit / network blip), then report
        sleep 10
        head_sha=$(curl -sfL "https://api.github.com/repos/$owner/$repo/commits/$branch?per_page=1" \
          | python3 -c "import json,sys; c=json.load(sys.stdin); print(c['sha'], c['commit']['committer']['date'][:10])" 2>/dev/null || true)
      fi
      if [ -z "$head_sha" ]; then
        status_line "$name" "git" "upstream unreachable"
        continue
      fi
      head="$(echo "$head_sha" | cut -d' ' -f1)"
      hdate="$(echo "$head_sha" | cut -d' ' -f2)"
      if [ "$head" = "$rev" ]; then
        status_line "$name" "git" "in sync (HEAD $hdate)"
      else
        behind=$(curl -sfL "https://api.github.com/repos/$owner/$repo/compare/$rev...$head?per_page=1" \
          | python3 -c "import json,sys; print(json.load(sys.stdin)['total_commits'])" 2>/dev/null || echo "?")
        status_line "$name" "git" "$behind commits behind (HEAD $hdate)"
      fi
      ;;
    CHANNEL)
      ch="$a"; oursnap="$b"
      latest=$(curl -sIL "$CHANNEL_BASE/$ch" 2>/dev/null | tr -d '\r' | grep -i "^location" | tail -1 | sed 's|/$||; s|.*/||')
      if [ -z "$latest" ]; then
        status_line "$name" "channel" "upstream unreachable"
      elif [ "$latest" = "$oursnap" ]; then
        status_line "$name" "channel" "at channel tip ($oursnap)"
      else
        status_line "$name" "channel" "stale: $oursnap -> $latest"
      fi
      ;;
  esac
done < "$pins_tmp"

echo
echo "Note: helper pins (nix-amd-ai-*) belong to their parent pin; den helpers:"
echo "flake-aspects / import-tree / with-inputs belong to den. See docs/UPGRADE.md."
