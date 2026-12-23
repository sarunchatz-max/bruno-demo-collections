#!/usr/bin/env bash
# Check that every operationId in an OpenAPI spec has a matching Bruno request.
# Usage: check-bruno-coverage.sh <openapi.json> <bruno-service-dir> [baseline-file]
#
# Convention: the .bru FILE NAME (without .bru) equals the operationId, e.g. delete_account.bru.
# `meta { name: ... }` is only the display name in Bruno and can be anything readable.
# Baseline file: one operationId per line (legacy endpoints exempt from the check).
# BRUNO_REQUIRE_ASSERT: true = fail if request has no assert/tests block,
#                       warn (default) = print warning only, false = skip.
set -euo pipefail

SPEC="${1:?openapi.json path required}"
DIR="${2:?bruno service dir required}"
BASELINE="${3:-}"
REQUIRE_ASSERT="${BRUNO_REQUIRE_ASSERT:-warn}"
METHODS='^(get|put|post|delete|patch|head|options)$'

[ -f "$SPEC" ] || { echo "ERROR: spec not found: $SPEC"; exit 2; }
[ -d "$DIR" ]  || { echo "ERROR: Bruno folder not found: $DIR (create it in the bruno-collections repo)"; exit 1; }

fail=0

# 1) every operation must have an operationId
no_id=$(jq -r --arg m "$METHODS" '.paths | to_entries[] | .key as $p
  | .value | to_entries[] | select(.key|test($m)) | select(.value.operationId==null)
  | "\(.key|ascii_upcase) \($p)"' "$SPEC")
if [ -n "$no_id" ]; then
  echo "ERROR: operations without operationId:"; echo "$no_id" | sed 's/^/  - /'; fail=1
fi

expected=$(jq -r --arg m "$METHODS" '.paths[] | to_entries[] | select(.key|test($m))
  | .value.operationId // empty' "$SPEC" | sort -u)

# 2) map Bruno request file name (without .bru) -> file
declare -A FILE_OF
while IFS= read -r f; do
  n=$(basename "$f" .bru); FILE_OF["$n"]="$f"
done < <(find "$DIR" -name '*.bru' ! -name folder.bru ! -name collection.bru)

baseline=""
if [ -n "$BASELINE" ] && [ -f "$BASELINE" ]; then
  baseline=$(sed -e 's/#.*//' -e 's/[[:space:]]*$//' "$BASELINE" | grep -v '^$' | sort -u || true)
fi

missing=(); no_assert=()
while IFS= read -r op; do
  [ -z "$op" ] && continue
  if [ -n "${FILE_OF[$op]:-}" ]; then
    if [ "$REQUIRE_ASSERT" != "false" ] && ! grep -qE '^(assert|tests)[[:space:]]*\{' "${FILE_OF[$op]}"; then
      no_assert+=("$op (${FILE_OF[$op]})")
    fi
  elif ! grep -qxF "$op" <<<"$baseline"; then
    missing+=("$op")
  fi
done <<<"$expected"

if [ ${#missing[@]} -gt 0 ]; then
  echo "ERROR: ${#missing[@]} operation(s) have no Bruno request in $DIR:"
  printf '  - %s\n' "${missing[@]}"
  echo "  Add <operationId>.bru (the file name must equal the operationId), or (legacy only) list it in the baseline file."
  fail=1
fi

if [ ${#no_assert[@]} -gt 0 ]; then
  level="WARN"; [ "$REQUIRE_ASSERT" = "true" ] && { level="ERROR"; fail=1; }
  echo "$level: requests without assert/tests block:"; printf '  - %s\n' "${no_assert[@]}"
fi

# 3) informational: stale requests, baseline entries that can be removed
for n in "${!FILE_OF[@]}"; do
  grep -qxF "$n" <<<"$expected" || echo "WARN: Bruno request '$n' (${FILE_OF[$n]}) has a file name that matches no operationId in spec (stale or misnamed?)"
done
while IFS= read -r b; do
  [ -z "$b" ] && continue
  [ -n "${FILE_OF[$b]:-}" ] && echo "INFO: '$b' is now covered; remove it from the baseline"
done <<<"$baseline"

[ $fail -eq 0 ] && echo "OK: Bruno coverage check passed ($(grep -c . <<<"$expected") operations)"
exit $fail
