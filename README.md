# GitHub Actions release recovery lab

Run a .NET 10 release drill on a disposable GitHub-hosted runner. Build the candidate once, record its SHA-256, and exercise a failed release followed by a failed-job rerun of the same package.

The example uses minimal ASP.NET Core, Bash, and `curl`. A loopback gateway serves `/health` and `/version` from the active slot. The lab packages known-good and candidate from the same sample source with different release markers. Each release job reconstructs all three processes on a fresh runner. Promotion changes the gateway's active slot within that runner. The runner and its endpoints disappear when the job ends.

## Walkthrough

| Step | Candidate | Stable URL |
| --- | --- | --- |
| Start release | Awaiting verification | `known-good`, HTTP 200 |
| Feed a corrupt copy to the digest gate | SHA-256 mismatch, unpack blocked | `known-good`, HTTP 200 |
| Attempt 1 with the original archive | SHA-256 matched, injected HTTP 503 | `known-good`, HTTP 200 |
| Rerun the failed release job | Same artifact ID and SHA-256, HTTP 200 | `candidate`, HTTP 200 |

1. The package job publishes the known-good fixture and the candidate archive, hashes both, and uploads one GitHub Actions artifact. The successful job exposes both SHA-256 digests and the artifact ID.
2. The release job downloads that artifact by ID and starts the known-good and gateway processes. It checks the archive bytes before extracting the candidate. The negative check changes a temporary copy of the archive, leaving the original package available for both attempts.
3. The release job starts the original candidate in its own slot. Attempt 1 injects a readiness failure into the process at startup. A failed candidate probe leaves the active slot pointing to known-good and the job exits with code `69`.
4. Rerun only the failed release job. Attempt 2 starts the original archive with the injected fault cleared, observes candidate HTTP 200, atomically updates the active slot, and verifies stable health and version. A failed post-promotion stable check restores the known-good route.

## Run locally

Use Linux or WSL with the .NET 10 SDK, Bash, `curl`, GNU `tar`, and GNU coreutils. From the repository root run:

```bash
bash scripts/build.sh .lab-artifacts
read -r baseline_sha _ < .lab-artifacts/SHA256SUMS
read -r candidate_sha _ < <(tail -n 1 .lab-artifacts/SHA256SUMS)
bash tests/recovery.sh all .lab-artifacts "$baseline_sha" "$candidate_sha" .lab-artifacts/evidence
```

The command runs three checks and saves text evidence for each case. The stable gateway defaults to `http://127.0.0.1:19480`. Set `RECOVERY_STABLE_PORT`, `RECOVERY_BASELINE_PORT`, and `RECOVERY_CANDIDATE_PORT` before running the lab if ports `19480` through `19482` are occupied.

Use the [operator runbook](docs/operator-runbook.md) to run and recover the GitHub Actions drill. The [verification record](docs/verification.md) links to the hosted failure and recovery attempts.
