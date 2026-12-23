#!/usr/bin/env bash
# Hygiene checks for the central bruno-collections repo. Run from the repo root.
set -euo pipefail
fail=0
SKIP='^(environments|ci|node_modules|reports)$'

services=$(find . -mindepth 1 -maxdepth 1 -type d ! -name '.*' | sed 's|^\./||' | grep -Ev "$SKIP" | sort)

for d in $services; do
  # every service folder needs a CODEOWNERS entry
  if ! grep -qE "^/${d}/[[:space:]]+@" CODEOWNERS; then
    echo "ERROR: no CODEOWNERS entry for /$d/"; fail=1
  fi
  # file name = operationId, so it must be unique inside the service folder (also across sub-folders)
  # every request still needs a meta name (Bruno shows it in the sidebar); it may be any readable text
  names=""
  while IFS= read -r f; do
    n=$(awk '/^meta[[:space:]]*\{/{m=1;next} m&&/^\}/{exit}
             m&&/^[[:space:]]*name:/{sub(/^[[:space:]]*name:[[:space:]]*/,"");sub(/[[:space:]]+$/,"");print;exit}' "$f")
    [ -z "$n" ] && { echo "ERROR: $f has no meta name"; fail=1; }
    names+="$(basename "$f" .bru)"$'\n'
  done < <(find "$d" -name '*.bru' ! -name folder.bru ! -name collection.bru)
  dups=$(printf '%s' "$names" | sort | uniq -d)
  [ -n "$dups" ] && { echo "ERROR: duplicate request file names in $d:"; echo "$dups" | sed 's/^/  - /'; fail=1; }
done

# never commit tokens / secrets
if grep -rIEn --include='*.bru' --include='*.json' 'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.' . 2>/dev/null | grep -v node_modules; then
  echo "ERROR: looks like a JWT is committed (see lines above). Use environment secrets / CI variables."; fail=1
fi

[ $fail -eq 0 ] && echo "OK: collection validation passed"
exit $fail
