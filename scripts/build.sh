#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
artifacts=${1:?expected output directory}
staging=$(mktemp -d)
trap 'rm -rf -- "$staging"' EXIT
mkdir -p -- "$artifacts"

for release in known-good candidate; do
  dotnet publish "$root/src/ReleaseLab/ReleaseLab.csproj" --configuration Release --output "$staging/$release"
  printf '%s\n' "$release" > "$staging/$release/release.txt"
  tar -czf "$artifacts/$release.tar.gz" -C "$staging/$release" .
done

(
  cd -- "$artifacts"
  sha256sum known-good.tar.gz candidate.tar.gz | tee SHA256SUMS
)
