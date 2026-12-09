#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
mode=${1:?expected all or digest}
artifacts=${2:?expected artifact directory}
baseline_sha=${3:?expected known-good SHA-256}
candidate_sha=${4:?expected candidate SHA-256}
evidence_dir=${5:?expected evidence directory}
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
mkdir -p -- "$evidence_dir"

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

assert_line() {
  grep -Fxq -- "$2" "$1" || fail "expected '$2' in $1"
}

release() {
  local path=$1 attempt=$2 evidence=$3 expected_status=$4 status=0
  bash "$root/scripts/release.sh" "$path" "$baseline_sha" "$candidate_sha" "$attempt" "$evidence" || status=$?
  [[ $status == "$expected_status" ]] || fail "attempt $attempt returned $status, expected $expected_status"
}

case "$mode" in
  all|digest) ;;
  *) fail "unknown test mode '$mode'" ;;
esac

mkdir -- "$scratch/corrupt"
cp -- "$artifacts/known-good.tar.gz" "$artifacts/candidate.tar.gz" "$scratch/corrupt/"
printf '\ncorrupt fixture\n' >> "$scratch/corrupt/candidate.tar.gz"
rejected="$evidence_dir/digest-rejected.txt"
release "$scratch/corrupt" 2 "$rejected" 65
assert_line "$rejected" "candidate.digest.expected=$candidate_sha"
read -r corrupted_sha _ < <(sha256sum "$scratch/corrupt/candidate.tar.gz")
assert_line "$rejected" "candidate.digest.actual=$corrupted_sha"
assert_line "$rejected" 'digest_gate=rejected'
assert_line "$rejected" 'stable.after.health=200'
assert_line "$rejected" 'stable.after.version=known-good'
assert_line "$rejected" 'promotion=blocked'
if grep -q '^candidate.health=' "$rejected"; then
  fail 'rejected archive reached the health probe'
fi
printf 'PASS: digest mismatch blocks staging and preserves known-good\n'

if [[ $mode == all ]]; then
  failed="$evidence_dir/attempt-1.txt"
  recovered="$evidence_dir/attempt-2.txt"
  release "$artifacts" 1 "$failed" 69
  assert_line "$failed" "candidate.digest.actual=$candidate_sha"
  assert_line "$failed" 'candidate.health=503'
  assert_line "$failed" 'stable.before.health=200'
  assert_line "$failed" 'stable.before.version=known-good'
  assert_line "$failed" 'stable.after.health=200'
  assert_line "$failed" 'stable.after.version=known-good'
  assert_line "$failed" 'promotion=blocked'
  printf 'PASS: candidate health failure preserves known-good\n'

  release "$artifacts" 2 "$recovered" 0
  assert_line "$recovered" "candidate.digest.actual=$candidate_sha"
  assert_line "$recovered" 'candidate.health=200'
  assert_line "$recovered" 'stable.before.version=known-good'
  assert_line "$recovered" 'stable.after.health=200'
  assert_line "$recovered" 'stable.after.version=candidate'
  assert_line "$recovered" 'promotion=succeeded'
  printf 'PASS: the identical candidate digest passes health and takes over the stable URL\n'
fi
