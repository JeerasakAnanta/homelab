#!/usr/bin/env bash
# Validate every Compose file in the repo with `docker compose config -q`.
# Read-only: starts nothing, creates no networks, needs no real .env.
#
# Usage: scripts/validate-compose.sh [stack-dir ...]   (default: every stack)
set -u

cd "$(dirname "$0")/.."

if [ "$#" -gt 0 ]; then
  dirs=("$@")
else
  mapfile -t dirs < <(find . -mindepth 2 -maxdepth 2 \
    \( -name 'docker-compose.yaml' -o -name 'docker-compose.yml' \
       -o -name 'compose.yaml' -o -name 'compose.yml' \) \
    -not -path './.*' -printf '%h\n' | sort -u)
fi

pass=0; fail=0; failed=()
tmp_envs=()
cleanup() { [ "${#tmp_envs[@]}" -eq 0 ] || rm -f "${tmp_envs[@]}"; }
trap cleanup EXIT

for dir in "${dirs[@]}"; do
  dir="${dir#./}"
  # Check every compose file in the dir (covers a stack that has both extensions).
  for f in "$dir"/docker-compose.yaml "$dir"/docker-compose.yml \
           "$dir"/compose.yaml "$dir"/compose.yml; do
    [ -f "$f" ] || continue
    args=(-f "$f" --project-directory "$dir")
    # Fresh clone has no .env (gitignored). Some stacks reference it via
    # `env_file:`, so create a throwaway copy of .env.example (never touches a
    # real .env) and remove it on exit.
    if [ ! -f "$dir/.env" ] && [ -f "$dir/.env.example" ]; then
      cp "$dir/.env.example" "$dir/.env"; tmp_envs+=("$dir/.env")
    fi
    if out=$(docker compose "${args[@]}" config -q 2>&1); then
      echo "ok    $f"; pass=$((pass + 1))
    else
      echo "FAIL  $f"; echo "$out" | sed 's/^/        /'
      fail=$((fail + 1)); failed+=("$f")
    fi
  done
done

echo
echo "validated: $pass ok, $fail failed"
[ "$fail" -eq 0 ] || { printf 'failed: %s\n' "${failed[@]}"; exit 1; }
