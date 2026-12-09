#!/usr/bin/env bash
set -euo pipefail

artifacts=${1:?expected artifact directory}
baseline_sha=${2:?expected known-good SHA-256}
candidate_sha=${3:?expected candidate SHA-256}
attempt=${4:?expected run attempt}
evidence=${5:?expected evidence file}

if [[ ! $baseline_sha =~ ^[a-f0-9]{64}$ || ! $candidate_sha =~ ^[a-f0-9]{64}$ || ! $attempt =~ ^[1-9][0-9]*$ ]]; then
  printf 'Expected two lowercase SHA-256 digests and a positive run attempt.\n' >&2
  exit 2
fi

work=$(mktemp -d)
pids=()
cleanup() {
  local status=$?
  if [[ $status == 1 ]]; then
    for log in "$work"/*.log; do
      [[ ! -f $log ]] || cat -- "$log" >&2
    done
  fi
  if ((${#pids[@]})); then
    kill "${pids[@]}" 2>/dev/null || true
    wait "${pids[@]}" 2>/dev/null || true
  fi
  rm -rf -- "$work"
}
trap cleanup EXIT

stable="http://127.0.0.1:${RECOVERY_STABLE_PORT:-19480}"
baseline="http://127.0.0.1:${RECOVERY_BASELINE_PORT:-19481}"
candidate="http://127.0.0.1:${RECOVERY_CANDIDATE_PORT:-19482}"
curl_args=(--noproxy '*' --silent --connect-timeout 1 --max-time 2)
: > "$evidence"

record() {
  printf '%s=%s\n' "$1" "$2" | tee -a "$evidence"
}

http_status() {
  curl "${curl_args[@]}" --output /dev/null --write-out '%{http_code}' "$1" || true
}

await_http() {
  local url=$1 status
  for (( probe=0; probe<25; probe++ )); do
    status=$(http_status "$url")
    if [[ $status =~ ^[1-5][0-9]{2}$ ]]; then
      printf '%s\n' "$status"
      return 0
    fi
    sleep 0.2
  done
  printf 'No HTTP response from %s\n' "$url" >&2
  return 1
}

verify_stable() {
  local phase=$1 expected_release=$2 status version
  status=$(http_status "$stable/health")
  version=$(curl "${curl_args[@]}" --fail "$stable/version") || version=unavailable
  record "stable.$phase.health" "$status"
  record "stable.$phase.version" "$version"
  [[ $status == 200 && $version == "$expected_release" ]]
}

start_slot() {
  local name=$1 url=$2 unhealthy=$3
  ASPNETCORE_URLS="$url" LAB_ACTIVE_SLOT_FILE= LAB_UNHEALTHY="$unhealthy" \
    dotnet "$work/$name/ReleaseLab.dll" > "$work/$name.log" 2>&1 &
  pids+=("$!")
}

record attempt "$attempt"
record stable.url "$stable"
read -r baseline_actual _ < <(sha256sum "$artifacts/known-good.tar.gz")
record baseline.digest.actual "$baseline_actual"
[[ $baseline_actual == "$baseline_sha" ]] || { printf 'Known-good archive digest mismatch.\n' >&2; exit 1; }
mkdir -- "$work/known-good"
tar -xzf "$artifacts/known-good.tar.gz" -C "$work/known-good"
printf 'known-good\n' > "$work/active"

start_slot known-good "$baseline" 0
[[ $(await_http "$baseline/health") == 200 ]]
ASPNETCORE_URLS="$stable" LAB_ACTIVE_SLOT_FILE="$work/active" \
  LAB_KNOWN_GOOD_URL="$baseline" LAB_CANDIDATE_URL="$candidate" \
  dotnet "$work/known-good/ReleaseLab.dll" > "$work/gateway.log" 2>&1 &
pids+=("$!")
[[ $(await_http "$stable/health") == 200 ]]
verify_stable before known-good

read -r candidate_actual _ < <(sha256sum "$artifacts/candidate.tar.gz")
record candidate.digest.expected "$candidate_sha"
record candidate.digest.actual "$candidate_actual"
if [[ $candidate_actual != "$candidate_sha" ]]; then
  record digest_gate rejected
  verify_stable after known-good
  record promotion blocked
  exit 65
fi
record digest_gate accepted

mkdir -- "$work/candidate"
tar -xzf "$artifacts/candidate.tar.gz" -C "$work/candidate"
unhealthy=0
if [[ $attempt == 1 ]]; then
  unhealthy=1
fi
record candidate.injected_failure "$unhealthy"
start_slot candidate "$candidate" "$unhealthy"
health=$(await_http "$candidate/health")
record candidate.health "$health"
if [[ $health != 200 ]]; then
  verify_stable after known-good
  record promotion blocked
  exit 69
fi
[[ $(curl "${curl_args[@]}" --fail "$candidate/version") == candidate ]]

printf 'candidate\n' > "$work/next"
mv -fT -- "$work/next" "$work/active"
if ! verify_stable after candidate; then
  printf 'known-good\n' > "$work/next"
  mv -fT -- "$work/next" "$work/active"
  verify_stable rollback known-good
  record promotion rolled_back
  exit 1
fi
record promotion succeeded
